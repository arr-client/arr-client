import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';
import 'prowlarr_source.dart';
import 'search_controller.dart';

Future<void> showHistoryIndexers(
  BuildContext context, {
  required ProwlarrSource source,
  required Set<int> chosen,
  required ValueChanged<Set<int>> onChanged,
}) async {
  var latest = chosen;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _Sheet(
      source: source,
      initial: chosen,
      onChanged: (ids) => latest = ids,
    ),
  );
  if (!context.mounted || setEquals(latest, chosen)) return;
  onChanged(latest);
}

class _Sheet extends ConsumerStatefulWidget {
  const _Sheet({
    required this.source,
    required this.initial,
    required this.onChanged,
  });

  final ProwlarrSource source;
  final Set<int> initial;
  final ValueChanged<Set<int>> onChanged;

  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  late var _chosen = widget.initial;

  void _change(Set<int> chosen) {
    setState(() => _chosen = chosen);
    widget.onChanged(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final strings = ProwlarrLocalizations.of(context);
    final theme = Theme.of(context);
    final indexers = ref.watch(indexersProvider(widget.source));
    final loading = LinearProgressIndicator(
      semanticsLabel: UiLocalizations.of(context).loading,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: margin),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        strings.historyIndexersTitle,
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(strings.historyIndexersNone),
                    const SizedBox(height: 8),
                    switch (indexers) {
                      ViewLoading() => loading,
                      ViewError(:final failure) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            liveRegion: true,
                            child: Text(failureMessage(context, failure)),
                          ),
                          TextButton(
                            onPressed: () => unawaited(
                              ref
                                  .read(
                                    indexersProvider(widget.source).notifier,
                                  )
                                  .refresh(),
                            ),
                            child: Text(UiLocalizations.of(context).retry),
                          ),
                        ],
                      ),
                      ViewData(:final value) => Wrap(
                        spacing: 8,
                        children: [
                          for (final indexer in value)
                            WrappingChip.filter(
                              label: serverText(indexer.name) ?? '',
                              selected: _chosen.contains(indexer.id),
                              onSelected: (on) => _change(
                                on
                                    ? {..._chosen, indexer.id}
                                    : _chosen.difference({indexer.id}),
                              ),
                            ),
                        ],
                      ),
                    },
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                margin,
                8,
                margin,
                16 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowAlignment: OverflowBarAlignment.end,
                children: [
                  TextButton(
                    onPressed: _chosen.isEmpty ? null : () => _change({}),
                    child: Text(strings.historyFiltersClear),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(strings.filtersDone),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
