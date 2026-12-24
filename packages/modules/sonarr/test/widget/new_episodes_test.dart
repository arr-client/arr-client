import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sonarr/src/screens/episode_row.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _series = ModuleRoute(instanceId: instanceId, path: 'sonarr/series/1');
const _season1 = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/1',
);

SeenMark _seen(int files) => SeenMark(
  seenAt: DateTime.now().toUtc().subtract(const Duration(days: 3)),
  fileCount: files,
);

class _Case {
  _Case({int? seenFiles, Duration added = const Duration(days: 90)})
    : seen = MemorySeen() {
    if (seenFiles != null) seen.marks[1] = _seen(seenFiles);
    screens = Screens(seen: seen);
    final record = screens.server.series.singleWhere((s) => s['id'] == 1);
    final statistics = record['statistics']! as Map<String, Object?>;
    statistics['episodeCount'] = 3;
    statistics['episodeFileCount'] = 3;
    record['added'] = DateTime.now().toUtc().subtract(added).toIso8601String();
    screens.server.queue.clear();
  }

  final MemorySeen seen;
  late final Screens screens;

  Future<void> open(
    WidgetTester tester,
    ModuleRoute route, {
    double textScale = 1,
  }) => screens.open(tester, route, textScale: textScale);
}

Future<void> _lookAtFor(WidgetTester tester, Duration time) async {
  await tester.pump(time);
  await tester.pump();
}

void main() {
  group('a series screen', () {
    testWidgets('says how many episodes arrived since it was last seen', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final scenario = _Case(seenFiles: 1);

      await scenario.open(tester, _series);

      expect(find.text('New 2'), findsOneWidget);
      expect(find.byIcon(Icons.fiber_new), findsOneWidget);
      expect(find.bySemanticsLabel('2 new episodes'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);
      expect(find.text('Downloaded'), findsNothing);
      expect(find.text('Caught up'), findsNothing);
      semantics.dispose();
    });

    testWidgets('says one new episode in the singular', (tester) async {
      final semantics = tester.ensureSemantics();
      final scenario = _Case(seenFiles: 2);

      await scenario.open(tester, _series);

      expect(find.text('New 1'), findsOneWidget);
      expect(find.bySemanticsLabel('1 new episode'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('is caught up when every file was seen', (tester) async {
      final scenario = _Case(seenFiles: 3);

      await scenario.open(tester, _series);

      expect(find.text('Caught up'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsWidgets);
      expect(find.text('Downloaded'), findsNothing);
      expect(find.textContaining('New'), findsNothing);
    });

    testWidgets('is not caught up while an aired episode is missing', (
      tester,
    ) async {
      final scenario = _Case(seenFiles: 3);
      final record = scenario.screens.server.series.singleWhere(
        (s) => s['id'] == 1,
      );
      (record['statistics']! as Map<String, Object?>)['episodeCount'] = 5;

      await scenario.open(tester, _series);

      expect(find.text('Caught up'), findsNothing);
      expect(find.textContaining('New'), findsNothing);
    });

    testWidgets('is new until opened when added this week', (tester) async {
      final scenario = _Case(added: const Duration(days: 1));

      await scenario.open(tester, _series);

      expect(find.text('New 3'), findsOneWidget);
    });

    testWidgets('is not new when added long ago and never opened', (
      tester,
    ) async {
      final scenario = _Case();

      await scenario.open(tester, _series);

      expect(find.textContaining('New'), findsNothing);
      expect(find.text('Caught up'), findsOneWidget);
    });

    testWidgets('shows nothing new without a place to keep what was seen', (
      tester,
    ) async {
      final screens = Screens();
      final record = screens.server.series.singleWhere((s) => s['id'] == 1);
      record['added'] = DateTime.now().toUtc().toIso8601String();

      await screens.open(tester, _series);

      expect(find.textContaining('New'), findsNothing);
      expect(find.text('Caught up'), findsNothing);
    });

    testWidgets('keeps the marker while open and clears it after two seconds', (
      tester,
    ) async {
      final scenario = _Case(seenFiles: 1);
      final before = DateTime.now().toUtc();

      await scenario.open(tester, _series);
      await _lookAtFor(tester, const Duration(seconds: 1));

      expect(scenario.seen.marks[1]!.fileCount, 1);

      await _lookAtFor(tester, const Duration(seconds: 2));

      final mark = scenario.seen.marks[1]!;
      expect(mark.fileCount, 3);
      expect(mark.seenAt.isBefore(before), isFalse);
      expect(find.text('New 2'), findsOneWidget);

      await scenario.screens.back(tester);
      await scenario.open(tester, _series);

      expect(find.text('New 2'), findsNothing);
      expect(find.text('Caught up'), findsOneWidget);
    });

    testWidgets('does not clear when left before two seconds', (tester) async {
      final scenario = _Case(seenFiles: 1);

      await scenario.open(tester, _series);
      await _lookAtFor(tester, const Duration(milliseconds: 300));
      await scenario.screens.back(tester);
      await _lookAtFor(tester, const Duration(seconds: 5));

      expect(scenario.seen.marks[1]!.fileCount, 1);
    });

    testWidgets('never marks from saved data the server did not confirm', (
      tester,
    ) async {
      final scenario = _Case(seenFiles: 1);
      await ok(scenario.screens.harness.library.item(seriesRef(1)));
      scenario.screens.server.goOffline();

      await scenario.open(tester, _series);
      await _lookAtFor(tester, const Duration(seconds: 5));

      expect(find.textContaining('Saved data'), findsWidgets);
      expect(scenario.seen.marks[1]!.fileCount, 1);
    });

    testWidgets('marks a series added this week once it was looked at', (
      tester,
    ) async {
      final scenario = _Case(added: const Duration(days: 1));

      await scenario.open(tester, _series);
      await _lookAtFor(tester, const Duration(seconds: 2));

      expect(scenario.seen.marks[1]!.fileCount, 3);
    });
  });

  group('a season screen', () {
    testWidgets('marks the episodes that arrived last, and only those', (
      tester,
    ) async {
      final scenario = _Case(seenFiles: 2);
      useScreenSize(tester, 412, 4000);

      await scenario.open(tester, _season1);

      expect(find.text('New'), findsOneWidget);
      final marked = find.ancestor(
        of: find.text('New'),
        matching: find.byType(EpisodeRow),
      );
      expect(
        find.descendant(of: marked, matching: find.textContaining('5. ')),
        findsOneWidget,
      );
    });

    testWidgets('marks no episode of a series that was seen', (tester) async {
      final scenario = _Case(seenFiles: 3);
      useScreenSize(tester, 412, 4000);

      await scenario.open(tester, _season1);

      expect(find.text('New'), findsNothing);
    });

    testWidgets('marks every file of a series added this week', (tester) async {
      final scenario = _Case(added: const Duration(days: 1));
      useScreenSize(tester, 412, 4000);

      await scenario.open(tester, _season1);

      expect(find.text('New'), findsNWidgets(3));
    });
  });

  for (final (mode, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final (width, scale) in [
      (narrowWidth, largestTextScale),
      (412.0, 1.0),
    ]) {
      group('at $scale x text on $width dp, $mode', () {
        for (final (name, route, seenFiles) in [
          ('a series with new episodes', _series, 1),
          ('a series that is caught up', _series, 3),
          ('a season with a new episode', _season1, 2),
        ]) {
          testWidgets('$name is accessible', (tester) async {
            final semantics = tester.ensureSemantics();
            final scenario = _Case(seenFiles: seenFiles);
            scenario.screens.theme = theme;
            useScreenSize(tester, width);

            await scenario.open(tester, route, textScale: scale);
            await expectAccessibleThroughout(
              tester,
              bothThemes: false,
              pages: 80,
            );

            semantics.dispose();
          });
        }
      });
    }
  }
}
