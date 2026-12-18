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
  final total = read.total;
  if (total == null) return null;
  return (
    count: max(total, loaded),
    saved:
        list.failure != null ||
        list.unconfirmed ||
        (list.loading && !list.loadingMore),
  );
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
  WantedList list,
) {
  final items = list.read?.items ?? const <LibraryItem>[];
  final noun = items.isEmpty
      ? wantedNounOf(strings, list.kind, total.count)
      : wantedNoun(strings, items, total.count);
  final line = switch (kind) {
    WantedKind.missing => strings.wantedTotalMissing(total.count, noun),
    WantedKind.cutoffUnmet => strings.wantedTotalCutoff(total.count, noun),
  };
  return total.saved ? strings.wantedTotalSaved(line) : line;
}
