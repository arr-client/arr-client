import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'grabs.dart';
import 'prowlarr_source.dart';
import 'result_facts.dart';
import 'result_filter.dart';
import 'result_kind.dart';
import 'result_tools.dart';
import 'search_controller.dart';
import 'search_filter_sheet.dart';
import 'setup_controller.dart';
import 'swarm.dart';

typedef ResultOrder = ({ReleaseSort sort, bool ascending});

class SearchTab extends ConsumerWidget {
  const SearchTab({
    required this.source,
    required this.term,
    required this.filters,
    required this.order,
    required this.onGrab,
    required this.onGrabMany,
    required this.tools,
    super.key,
  });

  final ProwlarrSource source;

  final ResultTools tools;

  final TextEditingController term;

  final ValueNotifier<SearchFilters> filters;

  final ValueNotifier<ResultOrder> order;

  final void Function(Release release) onGrab;

  final void Function(List<Release> releases) onGrabMany;

  void _search(WidgetRef ref) {
    FocusManager.instance.primaryFocus?.unfocus();
    tools.selection.value = null;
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
      emptyBuilder: (context, results, {required isStale}) {
        if (isStale) {
          return EmptyState(
            icon: Icons.search_off,
            message: strings.searchNoneStale,
          );
        }
        final filtered = (search.query?.filters.count ?? 0) > 0;
        return EmptyState(
          icon: Icons.search_off,
          message: strings.searchNone,
          note: strings.searchNoneWhy,
          actions: [
            EmptyAction(
              icon: filtered ? Icons.filter_alt_off_outlined : Icons.search,
              label: filtered
                  ? strings.searchWithoutFilters
                  : strings.searchAgain,
              onPressed: () {
                if (filtered) filters.value = const SearchFilters();
                _search(ref);
              },
            ),
          ],
        );
      },
      builder: (context, results, {required isStale}) => _Results(
        key: PageStorageKey(search.listing),
        source: source,
        results: results,
        order: order,
        tools: tools,
        onGrab: isStale ? null : onGrab,
        onGrabMany: isStale ? null : onGrabMany,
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
    required this.tools,
    required this.onGrab,
    required this.onGrabMany,
    required this.footer,
    super.key,
  });

  final ProwlarrSource source;
  final Widget footer;
  final List<Release> results;
  final ValueNotifier<ResultOrder> order;
  final ResultTools tools;

  final void Function(Release release)? onGrab;

  final void Function(List<Release> releases)? onGrabMany;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ProwlarrLocalizations.of(context);
    final marks = ref.watch(grabsProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([order, tools.filter, tools.selection]),
      builder: (context, _) {
        final value = order.value;
        final shown = tools.filter.value.apply(
          sortReleases(results, value.sort, ascending: value.ascending),
        );
        final selecting = tools.selection.value;
        final clients = selecting == null
            ? null
            : ref.watch(downloadClientsProvider(source));
        String? blocked(Release release) {
          final mark = marks[grabKey(source.instanceId, release)];
          if (mark == GrabMark.unknown) return strings.selectUnknownNote;
          if (release.protocol == DownloadProtocol.unknown) {
            return strings.selectNoProtocol;
          }
          if (clients case ViewData(:final value)
              when clientsFor(value, release.protocol).isEmpty) {
            return strings.selectNoClient;
          }
          return null;
        }

        bool free(Release release) {
          final mark = marks[grabKey(source.instanceId, release)];
          return mark != GrabMark.sending &&
              mark != GrabMark.accepted &&
              blocked(release) == null;
        }

        final chosen = [
          for (final release in shown)
            if (selecting != null &&
                selecting.contains(release.key) &&
                free(release))
              release,
        ];
        final shownKeys = {for (final release in shown) release.key};
        final hiddenKeys = {
          if (selecting != null)
            for (final release in results)
              if (selecting.contains(release.key) &&
                  !shownKeys.contains(release.key) &&
                  free(release))
                release.key,
        };
        final hiddenChosen = hiddenKeys.length;
        void select(Release release, {required bool on}) {
          final keys = {...?selecting};
          if (on) {
            keys.add(release.key);
          } else {
            keys.remove(release.key);
          }
          tools.selection.value = keys;
        }

        final list = LayoutBuilder(
          builder: (context, constraints) => ListView.separated(
            padding: EdgeInsets.symmetric(
              horizontal: screenMargin(constraints.maxWidth),
              vertical: 8,
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: shown.length + 2,
            separatorBuilder: (context, index) => index == 0
                ? const SizedBox(height: 8)
                : const Divider(height: 1),
            itemBuilder: (context, index) {
              if (index == 0) {
                return ResultHeader(
                  tools: tools,
                  shown: shown.length,
                  total: results.length,
                  chosen: chosen.length,
                  kinds: kindCounts(results),
                  hiddenChosen: hiddenChosen,
                  deadHidden: tools.filter.value.deadHidden(results),
                  hasTorrents: results.any(
                    (release) => swarmOf(release) != null,
                  ),
                  onSelectAll: onGrabMany == null
                      ? null
                      : () => tools.selection.value = {
                          ...hiddenKeys,
                          for (final release
                              in shown
                                  .where(free)
                                  .take(
                                    (batchLimit - hiddenChosen).clamp(
                                      0,
                                      batchLimit,
                                    ),
                                  ))
                            release.key,
                        },
                );
              }
              if (index == shown.length + 1) return footer;
              final release = shown[index - 1];
              final note = selecting == null ? null : blocked(release);
              final isChosen = selecting?.contains(release.key) ?? false;
              final full =
                  chosen.length + hiddenChosen >= batchLimit && !isChosen;
              final swarm = swarmOf(release);
              return SwarmRow(
                swarm: swarm,
                child: ReleaseRow(
                  key: ObjectKey(release),
                  badge: ResultBadges(kind: kindOf(release), swarm: swarm),
                  release: release,
                  mark: marks[grabKey(source.instanceId, release)],
                  unknownNote: strings.grabUnknown,
                  showScore: false,
                  extraFacts: resultFacts(context, release),
                  selection: selecting == null
                      ? null
                      : ReleaseSelection(
                          selected: isChosen && note == null,
                          note:
                              note ??
                              (full ? strings.selectLimit(batchLimit) : null),
                          onChanged: note != null || full || onGrabMany == null
                              ? null
                              : (on) => select(release, on: on),
                        ),
                  onGrab: switch (onGrab) {
                    final grab? => () => grab(release),
                    null => null,
                  },
                ),
              );
            },
          ),
        );
        if (selecting == null) return list;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: list),
            SelectionFooter(
              chosen: chosen.length,
              onGrabMany:
                  onGrabMany == null ||
                      chosen.isEmpty ||
                      chosen.length > batchLimit
                  ? null
                  : () => onGrabMany!(chosen),
            ),
          ],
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
