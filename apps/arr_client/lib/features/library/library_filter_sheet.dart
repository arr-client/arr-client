import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'filter_choices.dart';
import 'library_controller.dart';
import 'library_facets.dart';
import 'library_query.dart';
import 'library_source.dart';
import 'library_state.dart';
import 'saved_filters_data.dart';
import 'state_appearance.dart';

Future<void> showLibraryFilters(BuildContext context, MediaKind kind) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _FilterSheet(kind),
    );

int activeFilterCount(LibraryState state) {
  final filters = state.view?.filters;
  if (filters == null) return 0;
  final shown = {for (final source in state.shown) source.id};
  bool applies(InstanceOptionId id) => shown.contains(id.instanceId);
  return [
    filters.states.isNotEmpty,
    filters.monitored != null,
    filters.qualityProfiles.any(applies),
    filters.tags.any(applies),
    filters.quick != null,
    for (final field in filters.facets.keys)
      shownFacetValues(state, field).isNotEmpty,
  ].where((on) => on).length;
}

class _FilterSheet extends ConsumerWidget {
  const _FilterSheet(this.kind);

  final MediaKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(libraryProvider(kind));
    final view = state.view;
    if (view == null) return const SizedBox.shrink();
    final controller = ref.read(libraryProvider(kind).notifier);
    final filters = view.filters;
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final saved = ref.watch(savedFiltersProvider(kind));
    final savedController = ref.read(savedFiltersProvider(kind).notifier);

    void apply({
      Set<ItemState>? states,
      bool? Function()? monitored,
      Set<InstanceOptionId>? qualityProfiles,
      Set<InstanceOptionId>? tags,
    }) => controller.setFilters(
      LibraryFilters(
        text: filters.text,
        states: states ?? filters.states,
        monitored: monitored == null ? filters.monitored : monitored(),
        qualityProfiles: qualityProfiles ?? filters.qualityProfiles,
        tags: tags ?? filters.tags,
        quick: filters.quick,
        facets: filters.facets,
      ),
    );

    Set<T> toggled<T>(Set<T> set, T value, bool on) =>
        on ? {...set, value} : set.difference({value});

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleSmall),
      ),
    );

    List<Widget> savedSection() {
      final current = SavedFilter(name: '', filters: filters);
      if (saved.isEmpty && !current.hasCriteria) return const [];
      return [
        heading(strings.librarySavedFilters),
        for (final item in saved.items)
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: WrappingChip.filter(
                    label: item.name,
                    tooltip: strings.libraryApplySavedFilter(item.name),
                    selected: item.isOn(filters),
                    onSelected: (_) =>
                        controller.setFilters(item.toggledOn(filters)),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                tooltip: strings.libraryDeleteSavedFilter(item.name),
                onPressed: () => savedController.remove(item.name),
              ),
            ],
          ),
        if (current.hasCriteria)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.bookmark_add_outlined),
              label: Text(strings.librarySaveFilters),
              onPressed: () async {
                final name = await showDialog<String>(
                  context: context,
                  builder: (context) => const _SaveFiltersDialog(),
                );
                if (name != null) {
                  await savedController.save(name, current.named(name).filters);
                }
              },
            ),
          ),
      ];
    }

    List<Widget> options({
      required String title,
      required ServerOptionKind optionKind,
      required Set<InstanceOptionId> chosen,
      required String Function(String id) unknown,
      required ValueChanged<Set<InstanceOptionId>> onChanged,
    }) {
      List<(InstanceOptionId, String)> choices(LibrarySource source) {
        final known = [
          for (final option in source.options ?? const <ServerOption>[])
            if (option.kind == optionKind)
              (InstanceOptionId(source.id, option.id), option.label),
        ];
        final ids = {for (final (id, _) in known) id};
        return [
          ...known,
          for (final id in chosen)
            if (id.instanceId == source.id && !ids.contains(id))
              (id, unknown('${id.optionId}')),
        ];
      }

      final groups = [
        for (final source in state.shown)
          if (choices(source) case final found when found.isNotEmpty)
            (source, found),
      ];
      if (groups.isEmpty) return const [];
      return [
        heading(title),
        for (final (source, found) in groups) ...[
          if (state.shown.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(source.name, style: theme.textTheme.labelMedium),
            ),
          FilterChoices(
            key: ValueKey('option:${optionKind.name}:${source.id}'),
            title: title,
            choices: [
              for (final (id, label) in found)
                (
                  id: id,
                  name: label,
                  label: label,
                  icon: null,
                  selected: chosen.contains(id),
                  onSelected: (on) => onChanged(toggled(chosen, id, on)),
                ),
            ],
          ),
        ],
      ];
    }

    List<Widget> facetSection(String field) {
      final shownIds = {for (final source in state.shown) source.id};
      final present = facetCounts(state.all, field);
      final chosen = filters.facets[field] ?? const <String>{};
      final selected = shownFacetValues(state, field);
      if (present.isEmpty && selected.isEmpty) return const [];
      final counts = facetCounts(
        filterEntries(state.all, filters.withoutFacet(field), shownIds),
        field,
      );
      final values = sortedFacetValues(strings, field, {
        ...present.keys,
        ...selected,
      }, sources: state.sources);
      FilterChoice choice(String value) {
        final name = facetValueLabel(
          strings,
          field,
          value,
          sources: state.sources,
        );
        return (
          id: value,
          name: name,
          label: present.containsKey(value)
              ? strings.libraryFacetOption(name, counts[value] ?? 0)
              : strings.libraryFacetUnavailable(name),
          icon: facetValueIcon(field, value),
          selected: selected.contains(value),
          onSelected: (on) => controller.setFilters(
            filters.withFacet(
              field,
              toggledFacet(
                field,
                chosen,
                value,
                on: on,
                known: knownFacetValues(state, field),
              ),
            ),
          ),
        );
      }

      final servers = instanceFacets.contains(field)
          ? state.shown
          : const <LibrarySource>[];
      final serverIds = {for (final source in servers) source.id};
      final groups = [
        for (final source in servers)
          (
            source,
            [
              for (final value in values)
                if (facetInstance(field, value) == source.id) value,
            ],
          ),
        (
          null,
          [
            for (final value in values)
              if (!serverIds.contains(facetInstance(field, value))) value,
          ],
        ),
      ];
      return [
        heading(facetTitle(strings, field)),
        for (final (source, found) in groups)
          if (found.isNotEmpty) ...[
            if (source != null && state.shown.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(source.name, style: theme.textTheme.labelMedium),
              ),
            FilterChoices(
              key: ValueKey(
                source == null ? 'facet:$field' : 'facet:$field:${source.id}',
              ),
              title: facetTitle(strings, field),
              choices: [for (final value in found) choice(value)],
            ),
          ],
      ];
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                margin,
                0,
                margin,
                16 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      strings.libraryFilters,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  ...savedSection(),
                  heading(strings.libraryFilterState),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final itemState in ItemState.values)
                        if (filterOffers(kind, itemState) ||
                            filters.states.contains(itemState))
                          WrappingChip.filter(
                            label: itemState.label(strings),
                            selected: filters.states.contains(itemState),
                            onSelected: (on) => apply(
                              states: toggled(filters.states, itemState, on),
                            ),
                          ),
                    ],
                  ),
                  heading(strings.libraryFilterMonitoring),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (value, label) in [
                        (null, strings.libraryFilterAnyMonitoring),
                        (true, strings.libraryFilterMonitored),
                        (false, strings.libraryFilterUnmonitored),
                      ])
                        WrappingChip.choice(
                          label: label,
                          selected: filters.monitored == value,
                          onSelected: (_) => apply(monitored: () => value),
                        ),
                    ],
                  ),
                  for (final field
                      in state.ordering?.facetFields ?? const <String>[])
                    ...facetSection(field),
                  ...options(
                    title: strings.libraryFilterQuality,
                    optionKind: ServerOptionKind.qualityProfile,
                    chosen: filters.qualityProfiles,
                    unknown: strings.libraryFilterUnknownProfile,
                    onChanged: (ids) => apply(qualityProfiles: ids),
                  ),
                  ...options(
                    title: strings.libraryFilterTags,
                    optionKind: ServerOptionKind.tag,
                    chosen: filters.tags,
                    unknown: strings.libraryFilterUnknownTag,
                    onChanged: (ids) => apply(tags: ids),
                  ),
                  for (final source in state.shown)
                    if (source.optionsFailed && source.options == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(strings.libraryOptionsFailed(source.name)),
                      ),
                  const SizedBox(height: 24),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 8,
                    overflowAlignment: OverflowBarAlignment.end,
                    children: [
                      TextButton(
                        onPressed: filters == const LibraryFilters()
                            ? null
                            : controller.clearFilters,
                        child: Text(strings.libraryClearFilters),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          strings.libraryShowResults(state.visible.length),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SaveFiltersDialog extends StatefulWidget {
  const _SaveFiltersDialog();

  @override
  State<_SaveFiltersDialog> createState() => _SaveFiltersDialogState();
}

class _SaveFiltersDialogState extends State<_SaveFiltersDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(strings.librarySaveFiltersTitle),
      content: TextField(
        controller: _name,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: strings.librarySaveFiltersName),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(UiLocalizations.of(context).cancel),
        ),
        FilledButton(
          onPressed: _name.text.trim().isEmpty ? null : _submit,
          child: Text(strings.save),
        ),
      ],
    );
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }
}

@visibleForTesting
bool filterOffers(MediaKind kind, ItemState state) => switch (state) {
  ItemState.partial => kind != MediaKind.movie && kind != MediaKind.book,
  ItemState.needsAttention => const {
    MediaKind.series,
    MediaKind.episode,
    MediaKind.author,
    MediaKind.book,
  }.contains(kind),
  _ => true,
};
