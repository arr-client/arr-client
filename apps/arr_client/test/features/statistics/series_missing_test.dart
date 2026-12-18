library;

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/statistics/series_missing_card.dart';
import 'package:arr_client/features/statistics/statistics_logic.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'support.dart';

Series _gap(
  int id, {
  String title = 'Show',
  int wanted = 10,
  int files = 0,
  bool monitored = true,
  List<MediaImage> images = const [],
  String instance = 'x',
}) => show(
  id,
  title: title,
  monitored: monitored,
  images: images,
  instance: instance,
  seasons: [
    Season(
      number: 1,
      monitored: monitored,
      episodeCount: wanted,
      episodeFileCount: files,
      totalEpisodeCount: wanted,
    ),
  ],
);

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

void _seed(StatsHarness harness, List<Series> library) {
  final server = harness.server.library;
  server.route = (ref) =>
      ModuleRoute(instanceId: harness.id, path: 'series/${ref.remoteId}');
  server.items = library;
}

List<Series> _shelf() => [
  _gap(1, title: 'Alpha', wanted: 20, files: 5, images: _art('alpha')),
  _gap(2, title: 'Beta', wanted: 12, files: 12),
  _gap(3, title: 'Gamma', wanted: 8, files: 7, images: _art('gamma')),
  _gap(4, title: 'Delta', monitored: false, wanted: 30, files: 10),
];

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target, warnIfMissed: false);
  await tester.pumpAndSettle();
}

Future<void> _stop(WidgetTester tester, StatsHarness harness) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump(const Duration(seconds: 11));
  await harness.stop(tester);
}

Finder _card = find.text('Most missing', skipOffstage: false);

void main() {
  group('the ranking', () {
    test('lists nothing when no monitored series misses an episode', () {
      final stats = LibraryStats.of([
        _gap(1, files: 10),
        _gap(2, monitored: false),
        _gap(3, wanted: 0),
      ]);

      expect(stats.mostMissing, isEmpty);
      expect(stats.missingRanked, isEmpty);
      expect(stats.otherMissingSeries, 0);
      expect(stats.unmonitoredMissing, 10);
    });

    test('puts the biggest gap first and breaks ties by title', () {
      final stats = LibraryStats.of([
        _gap(1, title: 'B', files: 5),
        _gap(2, title: 'A', files: 5),
        _gap(3, title: 'C', files: 0),
        _gap(4, title: 'D', files: 9),
      ]);

      expect(stats.mostMissing.map((gap) => gap.title), [
        'C 3',
        'A 2',
        'B 1',
        'D 4',
      ]);
      expect(stats.mostMissing.map((gap) => gap.missing), [10, 5, 5, 1]);
      expect(stats.mostMissing.map((gap) => gap.wanted), [10, 10, 10, 10]);
    });

    test('leaves unmonitored series out and counts what they miss', () {
      final stats = LibraryStats.of([
        _gap(1, files: 4),
        _gap(2, monitored: false, wanted: 7),
        _gap(3, monitored: false, wanted: 3, files: 1),
      ]);

      expect(stats.mostMissing.map((gap) => gap.ref.remoteId), [1]);
      expect(stats.unmonitoredMissing, 9);
    });

    test('more files than wanted episodes is not a gap', () {
      final stats = LibraryStats.of([_gap(1, wanted: 3, files: 5)]);

      expect(stats.missingRanked, isEmpty);
    });

    test('keeps ten rows and counts the other series', () {
      final stats = LibraryStats.of([
        for (var id = 1; id <= 13; id++) _gap(id, wanted: id, files: 0),
      ]);

      expect(stats.mostMissing, hasLength(10));
      expect(stats.mostMissing.first.title, 'Show 13');
      expect(stats.mostMissing.last.title, 'Show 4');
      expect(stats.otherMissingSeries, 3);
    });

    test('keeps the same series of two instances apart', () {
      final stats = LibraryStats.of([
        _gap(1, instance: 'one', files: 2),
        _gap(1, instance: 'two', files: 4),
      ]);

      expect(
        stats.mostMissing.map((gap) => (gap.ref.instanceId, gap.missing)),
        [('one', 8), ('two', 6)],
      );
    });

    test('the series gaps and the total use one rule', () {
      final library = [
        _gap(1, files: 3),
        _gap(2, wanted: 6, files: 6),
        _gap(3, monitored: false, wanted: 4, files: 1),
        _gap(4, wanted: 5),
      ];
      final stats = LibraryStats.of(library);

      final sum = stats.missingRanked.fold(0, (sum, gap) => sum + gap.missing);
      expect(sum + stats.unmonitoredMissing, stats.missing);
      expect(library.map(missingEpisodesOf), [7, 0, 3, 5]);
    });
  });

  group('how old the figures are', () {
    ServiceAnswer<LibraryItem> answer({DateTime? at, bool failed = false}) =>
        ServiceAnswer(
          instanceId: 'x',
          name: 'Shows',
          loading: false,
          value: const [],
          fetchedAt: at,
          failure: failed ? const Unreachable() : null,
        );

    test('a library read today is not called saved', () {
      expect(savedLibraryAge(answer(at: noon), noon), isNull);
      expect(
        savedLibraryAge(
          answer(at: noon.subtract(const Duration(hours: 23))),
          noon,
        ),
        isNull,
      );
    });

    test('a library older than a day says its age', () {
      expect(
        savedLibraryAge(
          answer(at: noon.subtract(const Duration(days: 1))),
          noon,
        ),
        const Duration(days: 1),
      );
    });

    test('a library that could not be refreshed says its age at once', () {
      expect(
        savedLibraryAge(
          answer(at: noon.subtract(const Duration(minutes: 5)), failed: true),
          noon,
        ),
        const Duration(minutes: 5),
      );
    });

    test('no library read has no age', () {
      expect(savedLibraryAge(null, noon), isNull);
      expect(savedLibraryAge(answer(), noon), isNull);
    });
  });

  group('the Most missing card', () {
    testWidgets('lists the series by missing episodes and opens one', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final harness = await StatsHarness.start(tester);
      _seed(harness, _shelf());
      await harness.pump(tester);

      expect(find.text('Most missing'), findsOneWidget);
      expect(find.text('15 episodes missing'), findsOneWidget);
      expect(find.text('1 episode missing'), findsOneWidget);
      expect(find.text('75% of its episodes'), findsOneWidget);
      expect(find.byIcon(ItemState.missing.stateIcon), findsWidgets);
      expect(find.text('Beta 2'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Alpha 1')).dy,
        lessThan(tester.getTopLeft(find.text('Gamma 3')).dy),
      );
      expect(
        find.bySemanticsLabel('Alpha 1, 15 episodes missing, opens the series'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Gamma 3, 1 episode missing, opens the series'),
        findsOneWidget,
      );
      expect(find.textContaining('Delta 4'), findsNothing);
      expect(
        find.text(
          'Only monitored series are listed. '
          '20 missing episodes belong to an unmonitored series.',
        ),
        findsNothing,
      );
      expect(
        find.text(
          'Only monitored series are listed. '
          '20 missing episodes belong to unmonitored series.',
        ),
        findsOneWidget,
      );

      await _tap(tester, find.text('Gamma 3'));
      expect(find.text('series page 3'), findsOneWidget);
      semantics.dispose();
      await _stop(tester, harness);
    });

    testWidgets('says how many other series miss episodes', (tester) async {
      final harness = await StatsHarness.start(
        tester,
        size: const Size(400, 8000),
      );
      _seed(harness, [
        for (var id = 1; id <= 12; id++) _gap(id, wanted: id + 5),
      ]);
      await harness.pump(tester);

      expect(find.text('Show 12'), findsOneWidget);
      expect(find.text('Show 3'), findsOneWidget);
      expect(find.text('Show 2'), findsNothing);
      expect(
        find.textContaining('2 other series are missing episodes.'),
        findsOneWidget,
      );
      await _stop(tester, harness);
    });

    testWidgets('has a table with the missing episodes and the share', (
      tester,
    ) async {
      final harness = await StatsHarness.start(tester);
      _seed(harness, _shelf());
      await harness.pump(tester);

      final toggle = find.text('Show as table').at(5);
      await _tap(tester, toggle);

      expect(find.text('Missing episodes'), findsOneWidget);
      expect(find.text('Alpha 1'), findsWidgets);
      expect(find.text('15'), findsWidgets);
      expect(find.text('75%'), findsWidgets);
      await _stop(tester, harness);
    });

    testWidgets('is left out when nothing is missing, the totals say so', (
      tester,
    ) async {
      final harness = await StatsHarness.start(tester);
      _seed(harness, [
        _gap(1, files: 10),
        _gap(2, monitored: false, wanted: 5),
      ]);
      await harness.pump(tester);

      expect(find.text('Most missing'), findsNothing);
      expect(find.text('Episodes by state'), findsOneWidget);
      expect(find.text('Missing'), findsWidgets);
      await _stop(tester, harness);
    });

    testWidgets('shows no card and no empty promise without a library read', (
      tester,
    ) async {
      final harness = await StatsHarness.start(tester);
      harness.server.library.failure = const Unreachable();
      await harness.pump(tester);

      expect(find.text('Most missing'), findsNothing);
      expect(find.text('Nothing is missing.'), findsNothing);
      expect(find.textContaining('caught up'), findsNothing);
      await _stop(tester, harness);
    });

    testWidgets('says the figures are saved when the refresh failed', (
      tester,
    ) async {
      final harness = await StatsHarness.start(tester);
      _seed(harness, _shelf());
      await harness.pump(tester);
      expect(find.textContaining('Saved data from'), findsNothing);

      harness.now = noon.add(const Duration(days: 2));
      harness.server.library.failure = const Unreachable();
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();

      expect(find.text('Most missing'), findsOneWidget);
      expect(
        find.text(
          'Saved data from 2 days ago, so this ranking may be out of date.',
        ),
        findsOneWidget,
      );
      expect(find.text('15 episodes missing'), findsOneWidget);
      await _stop(tester, harness);
    });

    testWidgets('asks the artwork loader for the poster of each row', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final harness = await StatsHarness.start(tester);
      _seed(harness, _shelf());
      await harness.pump(tester, overrides: [spy.override]);

      expect(
        spy.served,
        contains(Uri.parse('https://images.invalid/alpha.jpg')),
      );
      expect(
        spy.served,
        contains(Uri.parse('https://images.invalid/gamma.jpg')),
      );
      await _stop(tester, harness);
    });

    testWidgets('with artwork off shows placeholders and asks for no image', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final harness = await StatsHarness.start(tester);
      await harness.app.services.preferences.setLoadThirdPartyArtwork(false);
      _seed(harness, _shelf());
      await harness.pump(tester, overrides: [spy.override]);

      expect(find.text('Most missing'), findsOneWidget);
      expect(spy.served, isEmpty);
      expect(find.byType(Image), findsNothing);
      expect(
        find.descendant(
          of: find.widgetWithText(InkWell, 'Alpha 1'),
          matching: find.byType(ArtworkPlaceholder),
        ),
        findsOneWidget,
      );
      await _stop(tester, harness);
    });

    testWidgets('builds ten rows only for a library of four hundred', (
      tester,
    ) async {
      final harness = await StatsHarness.start(
        tester,
        size: const Size(400, 800),
      );
      _seed(harness, [
        for (var id = 1; id <= 400; id++) _gap(id, wanted: id + 5),
      ]);
      await harness.pump(tester);

      expect(
        find.byType(SeriesMissingRow, skipOffstage: false),
        findsNWidgets(10),
      );
      expect(_card, findsOneWidget);
      await _stop(tester, harness);
    });

    for (final theme in ['light', 'dark', 'true black']) {
      final trueBlack = theme == 'true black';
      testWidgets('is accessible at 320 dp and text from 100% to 300%, in '
          '$theme', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await StatsHarness.start(
          tester,
          size: const Size(320, 640),
        );
        _seed(harness, [
          ..._shelf(),
          _gap(
            5,
            title: 'Long Named Series About Many Things',
            wanted: 40,
            files: 3,
            images: _art('long'),
          ),
        ]);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
          if (theme != 'light') {
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.dark;
          }
          await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

          expect(tester.takeException(), isNull, reason: '$scale');
          expect(find.text('Most missing'), findsOneWidget);
          if (theme != 'light') {
            final page = tester.element(find.byType(Scaffold).first);
            expect(
              Theme.of(page).brightness,
              Brightness.dark,
              reason: '$scale',
            );
            expect(
              Theme.of(page).colorScheme.surface == const Color(0xFF000000),
              trueBlack,
            );
          }
          expectTextFits(
            find.textContaining('Long Named Series', skipOffstage: false),
          );
          expectTextFits(
            find.textContaining('episodes missing', skipOffstage: false),
          );
          await expectAccessibleThroughout(tester, pages: 200);
        }
        semantics.dispose();
        await _stop(tester, harness);
      });
    }
  });
}
