import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import '../routes.dart';
import 'discover_controller.dart';
import 'labels.dart';
import 'seerr_source.dart';
import 'title_parts.dart';

/// Browsing and searching one instance's titles: spec story 9.
///
/// It must be below a Riverpod `ProviderScope`.
class DiscoverScreen extends ConsumerStatefulWidget {
  /// Creates the screen of [source], for the instance called [name].
  const DiscoverScreen({
    required this.source,
    required this.name,
    required this.offersQuota,
    super.key,
  });

  /// Where it reads from.
  final SeerrSource source;

  /// The instance's name.
  final String name;

  /// Whether the user may request anything, and so has a quota to see.
  final bool offersQuota;

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  final _term = TextEditingController();

  @override
  void dispose() {
    _term.dispose();
    super.dispose();
  }

  DiscoverController get _controller =>
      ref.read(discoverProvider(widget.source).notifier);

  void _search() {
    unawaited(
      _controller.show((
        category: ref.read(discoverProvider(widget.source)).query.category,
        term: _term.text.trim(),
      )),
    );
  }

  void _submit() {
    FocusManager.instance.primaryFocus?.unfocus();
    _search();
  }

  void _browse(DiscoveryCategory category) {
    FocusManager.instance.primaryFocus?.unfocus();
    _term.clear();
    unawaited(_controller.show((category: category, term: '')));
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(discoverProvider(widget.source));
    Future<void> refresh() => _controller.refresh();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: [
          // Pulling down does this too, which a screen reader cannot.
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: () => unawaited(refresh()),
          ),
          if (widget.offersQuota)
            IconButton(
              icon: const Icon(Icons.data_usage),
              tooltip: strings.quotaTitle,
              onPressed: () => unawaited(
                context.push<void>(
                  ModuleRoute(
                    instanceId: widget.source.instanceId,
                    path: quotaPattern,
                  ).location,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final margin = screenMargin(constraints.maxWidth);
            final header = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
                  child: TextField(
                    controller: _term,
                    onSubmitted: (_) => _submit(),
                    // Emptied, the lists come back.
                    onChanged: (term) {
                      if (term.isEmpty) _search();
                    },
                    textInputAction: TextInputAction.search,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    decoration: InputDecoration(
                      labelText: strings.searchLabel,
                      isDense: true,
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.search),
                        tooltip: strings.searchSubmit,
                        onPressed: _submit,
                      ),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(
                    horizontal: margin,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      for (final category in DiscoveryCategory.values)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            label: Text(categoryLabel(strings, category)),
                            selected:
                                state.query.term.isEmpty &&
                                state.query.category == category,
                            onSelected: (_) => _browse(category),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // With little height, as in landscape with the keyboard up,
                // the header scrolls and leaves room for the list.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight / 2,
                  ),
                  child: SingleChildScrollView(
                    // The list is the screen's primary scroll view.
                    primary: false,
                    child: header,
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: refresh,
                    child: _content(context, state),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, DiscoverState state) {
    final strings = SeerrLocalizations.of(context);
    final items = state.items;
    final fetchedAt = state.fetchedAt;
    final failure = state.failure;
    return StateScaffold<DiscoverState>(
      state: items != null && fetchedAt != null
          ? ViewData(
              state,
              staleness: state.loading || failure != null
                  ? Staleness(fetchedAt: fetchedAt, failure: failure)
                  : null,
            )
          : failure != null && !state.loading
          ? ViewError(failure)
          : const ViewLoading(),
      onRetry: () => unawaited(_controller.refresh()),
      // A page can hold no title and still have others after it.
      isEmpty: (state) => state.items!.isEmpty && !state.hasMore,
      emptyMessage: state.query.term.isEmpty
          ? strings.browseEmpty
          : strings.searchNone,
      builder: (context, state, {required isStale}) => LayoutBuilder(
        // Kept over a visit to a title; another list starts at the top.
        key: PageStorageKey(state.listing),
        builder: (context, constraints) {
          final titles = state.items!;
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: screenMargin(constraints.maxWidth),
              vertical: 8,
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: titles.length + (state.hasMore ? 1 : 0),
            itemBuilder: (context, index) => index == titles.length
                ? _more(context, state)
                : _TitleRow(
                    source: widget.source,
                    title: titles[index],
                    read: state.reads[_refOf(titles[index])],
                  ),
          );
        },
      ),
    );
  }

  Widget _more(BuildContext context, DiscoverState state) {
    final strings = SeerrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          if (state.moreFailure case final failure?)
            Semantics(
              liveRegion: true,
              child: Text(failureMessage(context, failure)),
            ),
          if (state.loadingMore)
            CircularProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            )
          else
            TextButton(
              onPressed: state.loading
                  ? null
                  : () => unawaited(_controller.more()),
              child: Text(strings.loadMore),
            ),
        ],
      ),
    );
  }
}

DiscoveryRef _refOf(DiscoveryTitle title) =>
    DiscoveryRef(mediaType: title.mediaType, tmdbId: title.tmdbId);

/// A title in a list. A list says nothing of requests, so a row that is shown
/// has its title read.
class _TitleRow extends ConsumerStatefulWidget {
  const _TitleRow({
    required this.source,
    required this.title,
    required this.read,
  });

  final SeerrSource source;

  /// As listed.
  final DiscoveryTitle title;

  /// What has been read of it since.
  final TitleRead? read;

  @override
  ConsumerState<_TitleRow> createState() => _TitleRowState();
}

class _TitleRowState extends ConsumerState<_TitleRow> {
  static const _posterWidth = 56.0;
  static const _gap = 12.0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_TitleRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _start();
  }

  // Not while the tree is being built.
  void _start() => scheduleMicrotask(() {
    // Only a title the server has a record of can have been requested.
    if (mounted && widget.title.mediaId != null) {
      _controller.readOnce(_refOf(widget.title));
    }
  });

  DiscoverController get _controller =>
      ref.read(discoverProvider(widget.source).notifier);

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final source = widget.source;
    final read = widget.read;
    final title = read?.title ?? widget.title;
    final reading = read?.reading ?? false;
    final sending = read?.sending ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // What is read and what is tapped are one thing.
        MergeSemantics(
          child: InkWell(
            onTap: () => unawaited(
              context.push<void>(source.discovery.detailRoute(title).location),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TitlePoster(
                    title: title,
                    artwork: source.artwork,
                    width: _posterWidth,
                  ),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title.title, style: theme.textTheme.titleMedium),
                        Text(
                          titleFacts(strings, title),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        IconLine(
                          availabilityIcon(title.availability),
                          availabilityLabel(strings, title.availability),
                        ),
                        if (requestStatusLabel(strings, title.requestStatus)
                            case final status?)
                          IconLine(Icons.assignment_outlined, status),
                        if (title.availability4k != Availability.unknown)
                          IconLine(
                            availabilityIcon(title.availability4k),
                            strings.in4k(
                              availabilityLabel(strings, title.availability4k),
                            ),
                          ),
                        if (requestStatusLabel(strings, title.requestStatus4k)
                            case final status?)
                          IconLine(
                            Icons.assignment_outlined,
                            strings.in4k(status),
                          ),
                        if (reading || sending)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: LinearProgressIndicator(
                              semanticsLabel: sending
                                  ? strings.sending
                                  : strings.requestStatusReading,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Outside what opens the title, as it does something else.
        if (read?.failure case final failure?)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: _posterWidth + _gap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.requestStatusUnread(failureMessage(context, failure)),
                ),
                TextButton(
                  onPressed: () =>
                      unawaited(_controller.read(_refOf(widget.title))),
                  child: Text(UiLocalizations.of(context).retry),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
