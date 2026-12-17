library;

import 'dart:math';

import 'package:core/core.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'wanted_controller.dart';
import 'wanted_monitor.dart';

typedef WantedTotal = ({int count, bool saved});

WantedTotal? wantedTotalOf(WantedList list) {
  final read = list.read;
  if (read == null) return null;
  final loaded = read.items.length;
  final count = switch (read.total) {
    final total? => max(total, loaded),
    null => read.hasMore ? null : loaded,
  };
  if (count == null) return null;
  return (count: count, saved: list.failure != null || list.loading);
}

WantedTotal? wantedTotalOfAll(Iterable<WantedList> lists) {
  var count = 0;
  var saved = false;
  var any = false;
  for (final list in lists) {
    final total = wantedTotalOf(list);
    if (total == null) return null;
    any = true;
    count += total.count;
    saved = saved || total.saved;
  }
  return any ? (count: count, saved: saved) : null;
}

String wantedTotalLine(
  AppLocalizations strings,
  WantedKind kind,
  WantedTotal total,
  Iterable<LibraryItem> items,
) {
  final noun = wantedNoun(strings, items, total.count);
  final line = switch (kind) {
    WantedKind.missing => strings.wantedTotalMissing(total.count, noun),
    WantedKind.cutoffUnmet => strings.wantedTotalCutoff(total.count, noun),
  };
  return total.saved ? strings.wantedTotalSaved(line) : line;
}
