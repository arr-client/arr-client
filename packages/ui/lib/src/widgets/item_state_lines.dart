import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import '../theme/item_state_colors.dart';

extension ItemStateLook on ItemState {
  String stateLabel(UiLocalizations strings) => switch (this) {
    ItemState.downloading => strings.stateDownloading,
    ItemState.needsAttention => strings.stateNeedsAttention,
    ItemState.downloaded => strings.stateDownloaded,
    ItemState.partial => strings.statePartial,
    ItemState.unmonitored => strings.stateUnmonitored,
    ItemState.unreleased => strings.stateUnreleased,
    ItemState.missing => strings.stateMissing,
  };

  String stateHint(UiLocalizations strings) => switch (this) {
    ItemState.downloading => strings.stateHintDownloading,
    ItemState.needsAttention => strings.stateHintNeedsAttention,
    ItemState.downloaded => strings.stateHintDownloaded,
    ItemState.partial => strings.stateHintPartial,
    ItemState.unmonitored => strings.stateHintUnmonitored,
    ItemState.unreleased => strings.stateHintUnreleased,
    ItemState.missing => strings.stateHintMissing,
  };

  IconData get stateIcon => switch (this) {
    ItemState.downloading => Icons.downloading,
    ItemState.needsAttention => Icons.warning_amber,
    ItemState.downloaded => Icons.check_circle,
    ItemState.partial => Icons.incomplete_circle,
    ItemState.unmonitored => Icons.bookmark_border,
    ItemState.unreleased => Icons.schedule,
    ItemState.missing => Icons.error_outline,
  };

  StateTone tone(BuildContext context) =>
      ItemStateColors.ofContext(context).of(this);
}

class ItemStateLine extends StatelessWidget {
  const ItemStateLine(this.state, {this.caughtUp = false, super.key});

  final ItemState state;

  final bool caughtUp;

  @override
  Widget build(BuildContext context) => StateChip(
    tone: state.tone(context),
    icon: state.stateIcon,
    text: caughtUp
        ? UiLocalizations.of(context).caughtUp
        : state.stateLabel(UiLocalizations.of(context)),
  );
}

class StateChip extends StatelessWidget {
  const StateChip({
    required this.tone,
    required this.icon,
    required this.text,
    super.key,
  });

  final StateTone tone;

  final IconData icon;

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.container,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: tone.onContainer),
          child: _IconLine(icon: icon, color: tone.accent, text: text),
        ),
      ),
    );
  }
}

class MonitoredLine extends StatelessWidget {
  const MonitoredLine({required this.monitored, super.key});

  final bool monitored;

  @override
  Widget build(BuildContext context) {
    final strings = UiLocalizations.of(context);
    return _IconLine(
      icon: monitored ? Icons.bookmark : Icons.bookmark_border,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      text: monitored ? strings.monitored : strings.notMonitored,
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(
        icon,
        size: MediaQuery.textScalerOf(context).scale(16),
        color: color,
      ),
      const SizedBox(width: 4),
      Flexible(child: Text(text)),
    ],
  );
}
