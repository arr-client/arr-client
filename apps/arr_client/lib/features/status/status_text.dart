library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'status_logic.dart';

String spanText(AppLocalizations strings, Span span) => switch (span.unit) {
  SpanUnit.seconds => strings.sysUnitSeconds(span.count),
  SpanUnit.minutes => strings.sysUnitMinutes(span.count),
  SpanUnit.hours => strings.sysUnitHours(span.count),
  SpanUnit.days => strings.sysUnitDays(span.count),
};

String whenText(BuildContext context, DateTime instant) {
  final strings = AppLocalizations.of(context);
  return strings.sysDateTime(
    formatDay(context, instant),
    formatTime(context, instant),
  );
}
