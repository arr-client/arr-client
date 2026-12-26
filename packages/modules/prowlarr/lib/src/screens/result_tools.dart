library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'grabs.dart';
import 'result_filter.dart';
import 'result_kind.dart';
import 'swarm.dart';

final class ResultTools {
  final filter = ValueNotifier(const ResultFilter());

  final words = TextEditingController();

  final selection = ValueNotifier<Set<ReleaseKey>?>(null);

  final bandsOpen = ValueNotifier(false);

  final toolsOpen = ValueNotifier(false);

  void clearFilter() {
    words.clear();
    filter.value = const ResultFilter();
  }

  void dispose() {
    filter.dispose();
    words.dispose();
    selection.dispose();
    bandsOpen.dispose();
    toolsOpen.dispose();
  }
}

class ResultHeader extends StatelessWidget {
  const ResultHeader({
    required this.tools,
    required this.shown,
    required this.total,
    required this.chosen,
    required this.onSelectAll,
    required this.deadHidden,
    required this.hasTorrents,
    required this.kinds,
    required this.hiddenChosen,
    super.key,
  });

  final ResultTools tools;

  final Map<ResultKind, int> kinds;

  final int hiddenChosen;

  final int deadHidden;

  final bool hasTorrents;

  final int shown;

  final int total;

  final int chosen;

  final VoidCallback? onSelectAll;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final filter = tools.filter.value;
    final selecting = tools.selection.value != null;
    void protocol(DownloadProtocol? chosen) =>
        tools.filter.value = filter.withProtocol(chosen);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          filter.active
              ? strings.searchCountOf(shown, total)
              : strings.searchCount(total),
        ),
        if (filter.hideDead)
          Semantics(
            liveRegion: true,
            child: Text(strings.resultDeadHidden(deadHidden)),
          ),
        ValueListenableBuilder<bool>(
          valueListenable: tools.toolsOpen,
          builder: (context, open, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: MergeSemantics(
                  child: Semantics(
                    expanded: open,
                    child: TextButton.icon(
                      onPressed: () => tools.toolsOpen.value = !open,
                      icon: Icon(open ? Icons.expand_less : Icons.expand_more),
                      label: Text(strings.resultToolsToggle),
                    ),
                  ),
                ),
              ),
              if (open) ...[
                TextField(
                  controller: tools.words,
                  onChanged: (text) =>
                      tools.filter.value = tools.filter.value.withWords(text),
                  autocorrect: false,
                  textInputAction: TextInputAction.done,
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  decoration: InputDecoration(
                    labelText: strings.resultFilterWords,
                    helperText: strings.resultFilterNote,
                    helperMaxLines: 4,
                    isDense: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: filter.words.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: strings.resultFilterWordsClear,
                            onPressed: () {
                              tools.words.clear();
                              tools.filter.value = filter.withWords('');
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    WrappingChip.choice(
                      label: strings.resultProtocolAll,
                      selected: filter.protocol == null,
                      onSelected: (_) => protocol(null),
                    ),
                    WrappingChip.choice(
                      label: ui.releaseTorrent,
                      selected: filter.protocol == DownloadProtocol.torrent,
                      onSelected: (_) => protocol(DownloadProtocol.torrent),
                    ),
                    WrappingChip.choice(
                      label: ui.releaseUsenet,
                      selected: filter.protocol == DownloadProtocol.usenet,
                      onSelected: (_) => protocol(DownloadProtocol.usenet),
                    ),
                    WrappingChip.choice(
                      label: strings.resultHideDead,
                      selected: filter.hideDead,
                      onSelected: (on) =>
                          tools.filter.value = filter.withHideDead(hide: on),
                    ),
                  ],
                ),
                if (kinds.length > 1 || filter.kind != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    container: true,
                    label: strings.resultKindGroup,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        WrappingChip.choice(
                          key: const ValueKey('result-kind-all'),
                          label: strings.resultKindAll,
                          selected: filter.kind == null,
                          onSelected: (_) =>
                              tools.filter.value = filter.withKind(null),
                        ),
                        for (final kind in ResultKind.values)
                          if (kinds.containsKey(kind) || filter.kind == kind)
                            WrappingChip.choice(
                              key: ValueKey('result-kind-${kind.name}'),
                              label: strings.resultKindChip(
                                kind.word(strings),
                                kinds[kind] ?? 0,
                              ),
                              semanticsLabel: strings.resultKindSpoken(
                                kind.word(strings),
                                kinds[kind] ?? 0,
                              ),
                              avatar: ExcludeSemantics(child: Icon(kind.icon)),
                              selected: filter.kind == kind,
                              onSelected: (_) =>
                                  tools.filter.value = filter.withKind(kind),
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(strings.resultKindNote),
                ],
                if (hasTorrents)
                  ValueListenableBuilder<bool>(
                    valueListenable: tools.bandsOpen,
                    builder: (context, open, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: MergeSemantics(
                            child: Semantics(
                              expanded: open,
                              child: TextButton.icon(
                                onPressed: () => tools.bandsOpen.value = !open,
                                icon: Icon(
                                  open ? Icons.expand_less : Icons.expand_more,
                                ),
                                label: Text(strings.swarmBandsToggle),
                              ),
                            ),
                          ),
                        ),
                        if (open)
                          Text(
                            strings.swarmBands(
                              deadSeeders,
                              deadSeeders + 1,
                              fewSeedersMax,
                              wellSeededMin,
                            ),
                          ),
                      ],
                    ),
                  ),
                if (!selecting)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: onSelectAll == null
                          ? null
                          : () => tools.selection.value = const {},
                      icon: const Icon(Icons.checklist),
                      label: Text(strings.selectStart),
                    ),
                  ),
              ],
            ],
          ),
        ),
        if (total > 0 && shown == 0) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(switch (filter.kind) {
              final kind? => strings.resultFilterNoneKind(kind.word(strings)),
              null => strings.resultFilterNone,
            }),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: tools.clearFilter,
              child: Text(strings.resultFilterShowAll),
            ),
          ),
        ],
        if (selecting) ...[
          const SizedBox(height: 4),
          _SelectBar(tools: tools, chosen: chosen, onSelectAll: onSelectAll),
          if (hiddenChosen > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(strings.selectHidden(hiddenChosen)),
              ),
            ),
        ],
      ],
    );
  }
}

class _SelectBar extends StatelessWidget {
  const _SelectBar({
    required this.tools,
    required this.chosen,
    required this.onSelectAll,
  });

  final ResultTools tools;

  final int chosen;

  final VoidCallback? onSelectAll;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.selectLimit(batchLimit),
              style: TextStyle(color: colors.onSecondaryContainer),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: onSelectAll,
                  child: Text(strings.selectAll),
                ),
                TextButton(
                  onPressed: chosen == 0
                      ? null
                      : () => tools.selection.value = const {},
                  child: Text(strings.selectNone),
                ),
                TextButton(
                  onPressed: () => tools.selection.value = null,
                  child: Text(strings.selectDone),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SelectionFooter extends StatelessWidget {
  const SelectionFooter({
    required this.chosen,
    required this.onGrabMany,
    super.key,
  });

  final int chosen;

  final VoidCallback? onGrabMany;

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.secondaryContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: screenMargin(MediaQuery.sizeOf(context).width),
            vertical: 8,
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  strings.selectCount(chosen),
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: colors.onSecondaryContainer),
                ),
              ),
              FilledButton(
                onPressed: chosen == 0 ? null : onGrabMany,
                child: Text(strings.selectGrab(chosen)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
