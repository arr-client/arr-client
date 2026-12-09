import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'grabs.dart';
import 'prowlarr_source.dart';
import 'result_facts.dart';
import 'search_controller.dart';
import 'search_filter_sheet.dart';

typedef ResultOrder = ({ReleaseSort sort, bool ascending});

class SearchTab extends ConsumerWidget {
  const SearchTab({
    required this.source,
    required this.term,
    required this.filters,
    required this.order,
    required this.onGrab,
    super.key,
  });

  final ProwlarrSource source;

  final TextEditingController term;

  final ValueNotifier<SearchFilters> filters;

  final ValueNotifier<ResultOrder> order;

  final void Function(Release release) onGrab;

  void _search(WidgetRef ref) {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(
      ref.read(searchProvider(source).notifier).search((
        term: term.text.trim(),
        filters: filters.value,
      )),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ProwlarrLocalizations.of(context);
    final search = ref.watch(searchProvider(source));
    final indexers = search.full.isEmpty
        ? null
        : ref.watch(indexersProvider(source));
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(margin, 8, margin, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: term,
                      onSubmitted: (_) => _search(ref),
                      textInputAction: TextInputAction.search,
                      autocorrect: false,
                      onTapOutside: (_) =>
                          FocusManager.instance.primaryFocus?.unfocus(),
                      decoration: InputDecoration(
                        labelText: strings.searchTerm,
                        isDense: true,
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.search),
                          tooltip: strings.searchSubmit,
                          onPressed: () => _search(ref),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  ValueListenableBuilder(
                    valueListenable: order,
                    builder: (context, value, _) => ReleaseSortButton(
                      choices: const [
                        ReleaseSort.server,
                        ReleaseSort.title,
                        ReleaseSort.indexer,
                        ReleaseSort.size,
                        ReleaseSort.age,
                        ReleaseSort.seeders,
                      ],
                      sort: value.sort,
                      ascending: value.ascending,
                      onChanged: (sort, ascending) =>
                          order.value = (sort: sort, ascending: ascending),
                    ),
                  ),
                  ValueListenableBuilder(
                    valueListenable: filters,
                    builder: (context, value, _) => IconButton(
                      tooltip: value.count == 0
                          ? strings.filters
                          : strings.filtersOn(value.count),
                      onPressed: () => unawaited(
                        showSearchFilters(
                          context,
                          source: source,
                          filters: filters,
                        ),
                      ),
                      icon: CountBadge(
                        count: value.count,
                        child: const Icon(Icons.filter_list),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ValueListenableBuilder(
              valueListenable: filters,
              builder: (context, value, _) {
                final query = search.query;
                if (query == null || query.filters == value) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: EdgeInsets.fromLTRB(margin, 0, margin, 8),
                  child: _FiltersChanged(
                    searching: search.searching,
                    onSearch: () => _search(ref),
                  ),
                );
              },
            ),
            Expanded(child: _content(context, ref, search, indexers)),
          ],
        );
      },
    );
  }

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    SearchState search,
    ViewState<List<Indexer>>? indexers,
  ) {
    final strings = ProwlarrLocalizations.of(context);
    void retry() =>
        unawaited(ref.read(searchProvider(source).notifier).retry());
    if (search.query == null) {
      return StateMessage(
        icon: Icons.manage_search,
        message: strings.searchStart,
      );
    }
    final results = search.results;
    final fetchedAt = search.fetchedAt;
    final failure = search.failure;
    if (results == null && search.searching) {
      return ProgressMessage(message: strings.searching);
    }
    if (results == null && failure is Validation) {
      return StateMessage(
        icon: Icons.error_outline,
        message: strings.searchRefused,
        announce: true,
        action: FilledButton(
          onPressed: retry,
          child: Text(UiLocalizations.of(context).retry),
        ),
      );
    }
    return StateScaffold<List<Release>>(
      state: results != null && fetchedAt != null
          ? ViewData(
              results,
              staleness: search.searching || failure != null
                  ? Staleness(fetchedAt: fetchedAt, failure: failure)
                  : null,
            )
          : ViewError(failure ?? const MalformedResponse()),
      onRetry: retry,
      isEmpty: (results) => results.isEmpty,
      emptyMessage: strings.searchNone,
      builder: (context, results, {required isStale}) => _Results(
        key: PageStorageKey(search.listing),
        source: source,
        results: results,
        order: order,
        onGrab: isStale ? null : onGrab,
        footer: _CutOff(
          results: results,
          full: search.full,
          indexers: indexers,
          searching: search.searching,
          onMore: () =>
              unawaited(ref.read(searchProvider(source).notifier).nextPage()),
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({
    required this.source,
    required this.results,
    required this.order,
    required this.onGrab,
    required this.footer,
    super.key,
  });

  final ProwlarrSource source;
  final Widget footer;
  final List<Release> results;
  final ValueNotifier<ResultOrder> order;

  final void Function(Release release)? onGrab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ProwlarrLocalizations.of(context);
    final marks = ref.watch(grabsProvider);
    return ValueListenableBuilder(
      valueListenable: order,
      builder: (context, value, _) {
        final shown = sortReleases(
          results,
          value.sort,
          ascending: value.ascending,
        );
        return LayoutBuilder(
          builder: (context, constraints) => ListView.separated(
            padding: EdgeInsets.symmetric(
              horizontal: screenMargin(constraints.maxWidth),
              vertical: 8,
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: shown.length + 2,
            separatorBuilder: (context, index) =>
                index == 0 ? const SizedBox.shrink() : const Divider(height: 1),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Text(strings.searchCount(shown.length));
              }
              if (index == shown.length + 1) return footer;
              final release = shown[index - 1];
              return ReleaseRow(
                key: ObjectKey(release),
                release: release,
                mark: marks[grabKey(source.instanceId, release)],
                unknownNote: strings.grabUnknown,
                showScore: false,
                extraFacts: resultFacts(context, release),
                onGrab: switch (onGrab) {
                  final grab? => () => grab(release),
                  null => null,
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _CutOff extends StatelessWidget {
  const _CutOff({
    required this.results,
    required this.full,
    required this.indexers,
    required this.searching,
    required this.onMore,
  });

  final List<Release> results;

  final Set<int> full;

  final ViewState<List<Indexer>>? indexers;

  final bool searching;

  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    if (full.isEmpty) return const SizedBox.shrink();
    final strings = ProwlarrLocalizations.of(context);
    final names = {
      for (final release in results)
        if (full.contains(release.indexerId)) release.indexer,
    }.join(', ');
    final known = switch (indexers) {
      ViewData(:final value) => value,
      _ => null,
    };
    final pageable = {
      for (final indexer in known ?? const <Indexer>[])
        if (indexer.supportsPagination && full.contains(indexer.id))
          indexer.name,
    }.join(', ');
    final ask = switch ((known, pageable.isEmpty)) {
      (null, _) when indexers is ViewLoading => const SizedBox.shrink(),
      (null, _) => Text(strings.searchCutOffUnknown),
      (_, true) => Text(strings.searchCutOffNoPages(searchPageSize)),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.searchMoreNote(pageable)),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton(
              onPressed: searching ? null : onMore,
              child: Text(strings.searchMore(searchPageSize)),
            ),
          ),
        ],
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.searchCutOff(names, searchPageSize)),
          const SizedBox(height: 8),
          ask,
        ],
      ),
    );
  }
}

class _FiltersChanged extends StatelessWidget {
  const _FiltersChanged({required this.searching, required this.onSearch});

  final bool searching;

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.4,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    size: MediaQuery.textScalerOf(context).scale(20),
                    color: colors.onSecondaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      strings.searchFiltersChanged,
                      style: TextStyle(color: colors.onSecondaryContainer),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  onPressed: searching ? null : onSearch,
                  child: Text(strings.searchAgain),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
