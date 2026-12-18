library;

import 'dart:async';

import 'package:core/core.dart' show ClientConnection;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/qbittorrent_localizations.dart';
import '../models/server_state.dart';

class SpeedStrip extends StatefulWidget {
  const SpeedStrip({
    required this.server,
    required this.fetchedAt,
    required this.stale,
    super.key,
  });

  final ServerState server;

  final DateTime fetchedAt;

  final bool stale;

  @override
  State<SpeedStrip> createState() => _SpeedStripState();
}

class _SpeedStripState extends State<SpeedStrip> {
  late final Timer _ageTimer;

  @override
  void initState() {
    super.initState();
    _ageTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (widget.stale) setState(() {});
    });
  }

  @override
  void dispose() {
    _ageTimer.cancel();
    super.dispose();
  }

  String _age(QbittorrentLocalizations strings) {
    final age = DateTime.now().difference(widget.fetchedAt);
    if (age.inDays > 0) return strings.torrentsStripAgeDays(age.inDays);
    if (age.inHours > 0) return strings.torrentsStripAgeHours(age.inHours);
    if (age.inMinutes > 0) {
      return strings.torrentsStripAgeMinutes(age.inMinutes);
    }
    return strings.torrentsStripAgeUnderAMinute;
  }

  @override
  Widget build(BuildContext context) {
    final strings = QbittorrentLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = ItemStateColors.ofContext(context);
    final server = widget.server;
    final stale = widget.stale;
    final connection = server.connection;
    final word = switch (connection) {
      ClientConnection.connected => strings.torrentsStripConnected,
      ClientConnection.firewalled => strings.torrentsStripFirewalled,
      ClientConnection.disconnected => strings.torrentsStripDisconnected,
      ClientConnection.unknown => strings.torrentsStripUnknown,
    };
    final icon = switch (connection) {
      ClientConnection.connected => Icons.link,
      ClientConnection.firewalled => Icons.shield_outlined,
      ClientConnection.disconnected => Icons.link_off,
      ClientConnection.unknown => Icons.help_outline,
    };
    final tone = stale
        ? colors.unmonitored
        : switch (connection) {
            ClientConnection.connected => colors.downloaded,
            ClientConnection.firewalled => colors.needsAttention,
            ClientConnection.disconnected => colors.missing,
            ClientConnection.unknown => colors.unmonitored,
          };
    final meaning = stale
        ? null
        : switch (connection) {
            ClientConnection.firewalled =>
              strings.torrentsStripFirewalledMeaning,
            ClientConnection.disconnected =>
              strings.torrentsStripDisconnectedMeaning,
            _ => null,
          };
    String limit(int? value) => value == null
        ? strings.torrentsStripNoLimit
        : strings.torrentsStripLimit(formatSpeed(context, value));
    final down = formatSpeed(context, server.downSpeed);
    final up = formatSpeed(context, server.upSpeed);
    final age = stale ? _age(strings) : null;
    final label = age == null
        ? strings.torrentsStripLabel(word, down, up)
        : strings.torrentsStripLabelStale(word, down, up, age);
    Widget item(IconData icon, Color? color, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 6),
        Flexible(child: Text(text)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label: label,
            excludeSemantics: true,
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                item(
                  Icons.arrow_downward,
                  stale
                      ? theme.colorScheme.onSurfaceVariant
                      : colors.downloading.accent,
                  strings.torrentsStripDown(down, limit(server.downLimit)),
                ),
                item(
                  Icons.arrow_upward,
                  stale
                      ? theme.colorScheme.onSurfaceVariant
                      : colors.downloaded.accent,
                  strings.torrentsStripUp(up, limit(server.upLimit)),
                ),
                DecoratedBox(
                  key: const ValueKey('torrents-connection'),
                  decoration: BoxDecoration(
                    color: tone.container,
                    border: Border.all(color: tone.accent),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: tone.accent, size: 20),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            word,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: tone.onContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (age != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ExcludeSemantics(
                child: item(
                  Icons.history,
                  theme.colorScheme.onSurfaceVariant,
                  age,
                ),
              ),
            ),
          if (meaning != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(meaning, key: const ValueKey('torrents-meaning')),
            ),
        ],
      ),
    );
  }
}
