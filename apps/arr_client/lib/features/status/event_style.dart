library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'status_row.dart';

typedef EventStyle = ({RowColors colors, IconData icon, String word});

EventStyle eventStyle(
  BuildContext context,
  AppLocalizations strings,
  ServerLogLevel level,
) {
  final tones = ServiceStatusColors.of(context);
  final (tone, icon, word) = switch (level) {
    ServerLogLevel.fatal => (
      tones.problem,
      Icons.dangerous_outlined,
      strings.sysLevelFatal,
    ),
    ServerLogLevel.error => (
      tones.problem,
      Icons.error_outline,
      strings.sysLevelError,
    ),
    ServerLogLevel.warn => (
      tones.warning,
      Icons.warning_amber_outlined,
      strings.sysLevelWarn,
    ),
    ServerLogLevel.info => (
      tones.neutral,
      Icons.info_outline,
      strings.sysLevelInfo,
    ),
    ServerLogLevel.debug => (
      tones.neutral,
      Icons.bug_report_outlined,
      strings.sysLevelDebug,
    ),
    ServerLogLevel.trace => (
      tones.neutral,
      Icons.short_text,
      strings.sysLevelTrace,
    ),
    ServerLogLevel.unknown => (
      tones.neutral,
      Icons.help_outline,
      strings.sysLevelUnknown,
    ),
  };
  return (colors: serviceColors(tone), icon: icon, word: word);
}
