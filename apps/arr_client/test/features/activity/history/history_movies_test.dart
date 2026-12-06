import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../queue/support.dart';
import 'support.dart';

const _hd = Quality(id: 7, name: 'Bluray-1080p');

ItemRef _movie(int id) =>
    ItemRef(instanceId: 'any', kind: MediaKind.movie, remoteId: id);

Finder _inSheet(String text) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

Future<void> _openFilters(WidgetTester tester) async {
  await tester.ensureVisible(find.textContaining('Filters:'));
  await step(tester);
  await tester.tap(find.textContaining('Filters:'));
  await step(tester);
}

HistoryEvent _movieEvent({
  int id = 1,
  HistoryEventType type = HistoryEventType.grabbed,
  Map<String, String> details = const {},
  String? movie = 'A Trip to the Moon',
}) => HistoryEvent(
  id: id,
  eventType: type,
  date: DateTime.utc(2026, 3, 1, 12),
  sourceTitle: 'A.Trip.to.the.Moon.1902.1080p',
  itemRef: _movie(id),
  seriesTitle: movie,
  quality: _hd,
  languages: const ['French'],
  customFormats: const ['x265'],
  customFormatScore: 10,
  details: details,
);

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule(controlled: {'Cellar'}));

  group('history of movies', () {
    testWidgets('the sheet names the movie, not a series', (tester) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [
          _movieEvent(
            details: const {
              'indexer': 'An indexer',
              'downloadClientName': 'A client',
              'releaseGroup': 'GRP',
            },
          ),
        ],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await tester.tap(find.text('A.Trip.to.the.Moon.1902.1080p').first);
      await step(tester);

      for (final text in [
        'Grabbed',
        'Movie: A Trip to the Moon',
        'Release: A.Trip.to.the.Moon.1902.1080p',
        'Quality: Bluray-1080p',
        'Languages: French',
        'Custom formats: x265',
        'Custom format score: 10',
        'Indexer: An indexer',
        'Download client: A client',
        'Release group: GRP',
      ]) {
        expect(_inSheet(text), findsOneWidget, reason: text);
      }
      expect(find.textContaining('Series:'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('the row names the movie above the release', (tester) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [_movieEvent(), _movieEvent(id: 2, movie: null)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      expect(find.text('Movie: A Trip to the Moon'), findsOneWidget);
      expect(find.textContaining('Movie:'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('the sheet shows why a movie file was deleted', (tester) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [
          _movieEvent(
            type: HistoryEventType.deleted,
            details: const {'reason': 'Manual'},
          ),
        ],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await tester.tap(find.text('A.Trip.to.the.Moon.1902.1080p').first);
      await step(tester);

      expect(_inSheet('File deleted'), findsOneWidget);
      expect(_inSheet('Reason: Manual'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('the sheet leaves out the movie when the server named none', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [_movieEvent(movie: null)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await tester.tap(find.text('A.Trip.to.the.Moon.1902.1080p').first);
      await step(tester);

      expect(find.textContaining('Movie:'), findsNothing);
      expect(find.textContaining('Series:'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('the filter sheet has quality and languages, no series', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final fake = module.controlledOf('Cellar')
        ..choiceList = const HistoryChoices(
          qualities: [(id: 7, name: 'Bluray-1080p')],
          languages: [(id: 2, name: 'French')],
        )
        ..pages = [
          [_movieEvent()],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await _openFilters(tester);

      expect(_inSheet('Quality'), findsOneWidget);
      expect(_inSheet('Languages'), findsOneWidget);
      expect(_inSheet('Series'), findsNothing);
      await tester.tap(_inSheet('French'));
      await step(tester);
      expect(fake.filters.last.languages, {2});
      await app.stop(tester);
    });
  });

  group('blocklist of movies', () {
    testWidgets('names the movie, not a series', (tester) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').blocked = [
        [
          blocked(
            1,
            protocol: DownloadProtocol.torrent,
            indexer: 'An indexer',
            series: 'A Trip to the Moon',
            ref: _movie(1),
          ),
        ],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      expect(find.text('Movie: A Trip to the Moon'), findsOneWidget);
      expect(find.textContaining('Series:'), findsNothing);
      expect(find.text('Protocol: Torrent'), findsOneWidget);
      expect(find.text('Indexer: An indexer'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('the filter sheet offers the protocols and no series', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final fake = module.controlledOf('Cellar')
        ..blocked = [
          [
            blocked(
              2,
              day: 2,
              protocol: DownloadProtocol.usenet,
              ref: _movie(2),
            ),
            blocked(1, protocol: DownloadProtocol.torrent, ref: _movie(1)),
          ],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      await _openFilters(tester);
      await tester.tap(_inSheet('Usenet'));
      await step(tester);

      expect(_inSheet('Series'), findsNothing);
      expect(fake.blocklistFilters.last.protocols, {DownloadProtocol.usenet});
      await app.stop(tester);
    });
  });

  group('accessibility', () {
    for (final trueBlack in [false, true]) {
      testWidgets('the movie sheet is usable at 200% text on 320 dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        useScreen(tester, const Size(320, 568));
        module.controlledOf('Cellar')
          ..choiceList = const HistoryChoices(
            qualities: [(id: 7, name: 'Bluray-1080p')],
            languages: [(id: 2, name: 'French')],
          )
          ..pages = [
            [
              _movieEvent(
                movie: 'A movie with a long name',
                details: const {'indexer': 'An indexer with a long name'},
              ),
            ],
          ];
        final (app, _) = await startWith(tester, module, ['Cellar']);
        if (trueBlack) {
          await app.services.preferences.setThemeMode(AppThemeMode.dark);
          await app.services.preferences.setTrueBlack(true);
        }
        await openHistoryTab(tester);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);

        await tester.scrollUntilVisible(
          find.textContaining('A.Trip'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(RefreshIndicator),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await step(tester);
        await tester.tap(find.textContaining('A.Trip').first);
        await step(tester);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          scrollable: find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        semantics.dispose();
        await app.stop(tester);
      });

      testWidgets('the movie blocklist is usable at 200% text on 320 dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        useScreen(tester, const Size(320, 568));
        module.controlledOf('Cellar').blocked = [
          [
            blocked(
              1,
              protocol: DownloadProtocol.usenet,
              indexer: 'An indexer with a long name',
              series: 'A movie with a long name',
              ref: _movie(1),
            ),
          ],
        ];
        final (app, _) = await startWith(tester, module, ['Cellar']);
        if (trueBlack) {
          await app.services.preferences.setThemeMode(AppThemeMode.dark);
          await app.services.preferences.setTrueBlack(true);
        }
        await openBlocklist(tester);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);

        await _openFilters(tester);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          scrollable: find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        semantics.dispose();
        await app.stop(tester);
      });
    }
  });
}
