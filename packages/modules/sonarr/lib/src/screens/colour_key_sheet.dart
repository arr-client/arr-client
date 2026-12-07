library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';

const _target = 48.0;

Future<void> showColourKey(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => const _ColourKeySheet(),
);

const _order = [
  ItemState.missing,
  ItemState.downloading,
  ItemState.downloaded,
  ItemState.partial,
  ItemState.needsAttention,
  ItemState.unmonitored,
  ItemState.unreleased,
];

String _hint(SonarrLocalizations strings, ItemState state) => switch (state) {
  ItemState.missing => strings.colourKeyMissing,
  ItemState.downloading => strings.colourKeyDownloading,
  ItemState.downloaded => strings.colourKeyDownloaded,
  ItemState.partial => strings.colourKeyPartial,
  ItemState.needsAttention => strings.colourKeyNeedsAttention,
  ItemState.unmonitored => strings.colourKeyUnmonitored,
  ItemState.unreleased => strings.colourKeyUnreleased,
};

class _ColourKeySheet extends StatelessWidget {
  const _ColourKeySheet();

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        margin,
        0,
        margin,
        16 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              header: true,
              child: Text(strings.colourKey, style: theme.textTheme.titleLarge),
            ),
          ),
          for (final state in _order)
            Semantics(
              container: true,
              label: '${state.stateLabel(ui)}. ${_hint(strings, state)}',
              child: ExcludeSemantics(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _target),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StateChip(
                          tone: state.tone(context),
                          icon: state.stateIcon,
                          text: state.stateLabel(ui),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            _hint(strings, state),
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(_target, _target),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(strings.closeSheet),
            ),
          ),
        ],
      ),
    );
  }
}
