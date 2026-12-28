import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../text_fits.dart';
import '../queue/support.dart';
import 'support.dart';

const _hd = Quality(id: 7, name: 'Bluray-1080p');
const _web = Quality(id: 3, name: 'WEBDL-1080p');

ItemRef _series(String instanceId, int id) =>
    ItemRef(instanceId: instanceId, kind: MediaKind.series, remoteId: id);

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

Future<void> _openFilters(WidgetTester tester) async {
  await tester.ensureVisible(find.textContaining('Filters:'));
  await step(tester);
  await tester.tap(find.textContaining('Filters:'));
  await step(tester);
}

Future<void> _tapInSheet(WidgetTester tester, String label) async {
  final target = find.descendant(
    of: find.byType(BottomSheet),
    matching: find.text(label),
  );
  await tester.ensureVisible(target);
  await step(tester);
  await tester.tap(target);
  await step(tester);
}

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule(controlled: {'Cellar'}));

  group('history filters', () {
    testWidgets('a service without them shows none', (tester) async {
      useScreen(tester, const Size(400, 1200));
      module.of('Attic').pages = [
        [grab(1)],
      ];
      final (app, _) = await startWith(tester, module, ['Attic']);
      await openHistoryTab(tester);

      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.textContaining('Filters:'), findsNothing);
      expect(find.text('Release 1'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('names every kind of event with its word and starts on All', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1200));
      module.controlledOf('Cellar').pages = [
        [grab(1)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      for (final label in [
        'All',
        'Grabbed',
        'Imported',
        'Download failed',
        'File deleted',
        'File renamed',
        'Download ignored',
      ]) {
        expect(_chip(label), findsOneWidget, reason: label);
      }
      expect(tester.widget<ChoiceChip>(_chip('All')).selected, isTrue);
      expect(find.text('Filters: none in use'), findsOneWidget);
      expect(module.controlledOf('Cellar').filters, isEmpty);
      expect(module.controlledOf('Cellar').reads, [1]);
      await app.stop(tester);
    });

    testWidgets('one kind of event is asked of the server and listed', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1200));
      final fake = module.controlledOf('Cellar')
        ..pages = [
          [
            grab(3, day: 3),
            grab(2, day: 2, type: HistoryEventType.failed),
            grab(1, day: 1, type: HistoryEventType.imported),
          ],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);
      expect(find.text('Release 3'), findsOneWidget);
      expect(find.text('Release 2'), findsOneWidget);

      await tester.tap(_chip('Download failed'));
      await step(tester);

      expect(fake.filters.last.eventType, HistoryEventType.failed);
      expect(find.text('Release 2'), findsOneWidget);
      expect(find.text('Release 3'), findsNothing);
      expect(find.text('Release 1'), findsNothing);
      expect(
        tester.widget<ChoiceChip>(_chip('Download failed')).selected,
        true,
      );
      expect(find.text('Clear filters'), findsOneWidget);

      await tester.tap(_chip('All'));
      await step(tester);

      expect(find.text('Release 3'), findsOneWidget);
      expect(find.text('Release 1'), findsOneWidget);
      expect(find.text('Clear filters'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a change of filter starts again from the first page', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1200));
      final fake = module.controlledOf('Cellar')
        ..pages = [
          [grab(4, day: 4)],
          [grab(3, day: 3)],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);
      await tester.tap(find.text('Show older events'));
      await step(tester);
      expect(fake.reads, [1, 2]);

      await tester.tap(_chip('Grabbed'));
      await step(tester);

      expect(fake.filteredReads, [1]);
      expect(find.text('Release 3'), findsNothing);
      expect(find.text('Release 4'), findsOneWidget);

      await tester.tap(find.text('Show older events'));
      await step(tester);

      expect(fake.filteredReads, [1, 2]);
      expect(find.text('Release 3'), findsOneWidget);

      await tester.tap(_chip('Imported'));
      await step(tester);

      expect(fake.filteredReads, [1, 2, 1]);
      expect(find.text('Release 3'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('says when nothing fits and offers to clear', (tester) async {
      useScreen(tester, const Size(400, 1200));
      module.controlledOf('Cellar').pages = [
        [grab(1)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await tester.tap(_chip('Download ignored'));
      await step(tester);

      expect(find.text('No event fits the filters.'), findsOneWidget);
      expect(find.text('Nothing has happened yet.'), findsNothing);

      await tester.tap(find.text('Clear filters'));
      await step(tester);

      expect(find.text('Release 1'), findsOneWidget);
      expect(find.text('No event fits the filters.'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('the sheet lists quality, language and series, and filters', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final fake = module.controlledOf('Cellar')
        ..choiceList = HistoryChoices(
          series: [
            (ref: _series('x', 1), name: 'Alpha Show'),
            (ref: _series('x', 2), name: 'Beta Show'),
          ],
          qualities: const [
            (id: 3, name: 'WEBDL-1080p'),
            (id: 7, name: 'Bluray-1080p'),
          ],
          languages: const [(id: 1, name: 'English'), (id: 2, name: 'French')],
        )
        ..pages = [
          [grab(2, day: 2, quality: _hd), grab(1, day: 1, quality: _web)],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await _openFilters(tester);

      expect(find.text('Filter the history'), findsOneWidget);
      for (final text in [
        'Quality',
        'Languages',
        'Series',
        'WEBDL-1080p',
        'Bluray-1080p',
        'English',
        'French',
        'Alpha Show',
        'Beta Show',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }

      await _tapInSheet(tester, 'Bluray-1080p');
      expect(fake.filters.last.qualities, {7});
      await _tapInSheet(tester, 'French');
      expect(fake.filters.last.languages, {2});
      await _tapInSheet(tester, 'Beta Show');
      expect(fake.filters.last.series, {_series('x', 2)});
      expect(find.text('Filters: 3 in use'), findsOneWidget);

      await _tapInSheet(tester, 'Show results');

      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Filters: 3 in use'), findsOneWidget);
      expect(find.text('Release 2'), findsOneWidget);
      expect(find.text('Release 1'), findsNothing);

      await tester.tap(find.text('Clear filters'));
      await step(tester);

      expect(find.text('Filters: none in use'), findsOneWidget);
      expect(find.text('Release 1'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('says when the choices could not be read, and reads again', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1200));
      final fake = module.controlledOf('Cellar')
        ..choiceFailure = true
        ..pages = [
          [grab(1)],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await _openFilters(tester);

      expect(find.textContaining('The server did not answer.'), findsOneWidget);
      fake
        ..choiceFailure = false
        ..choiceList = const HistoryChoices(
          languages: [(id: 1, name: 'English')],
        );
      await _tapInSheet(tester, 'Retry');

      expect(find.text('English'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('another kind of service is left out while a filter is on', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [grab(1, title: 'From Sonarr', day: 3)],
      ];
      module.of('Attic').pages = [
        [grab(1, title: 'From elsewhere', day: 2)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar', 'Attic']);
      await openHistoryTab(tester);
      expect(find.text('From elsewhere'), findsOneWidget);

      await tester.tap(_chip('Grabbed'));
      await step(tester);

      expect(find.text('From Sonarr'), findsOneWidget);
      expect(find.text('From elsewhere'), findsNothing);
      await _openFilters(tester);
      expect(find.textContaining('Filters apply to Sonarr only'), findsOne);
      await app.stop(tester);
    });
  });

  group('history details', () {
    testWidgets('open from a row and show what the server recorded', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [
          grab(
            1,
            title: 'The.Show.S01E01.1080p',
            quality: _hd,
            seriesTitle: 'The Show',
            languages: const ['English', 'French'],
            customFormats: const ['x265', 'HDR'],
            score: 120,
            details: const {
              'indexer': 'NZB Index',
              'downloadClientName': 'SAB',
              'releaseGroup': 'GRP',
              'message': 'It stalled',
              'importedPath': '/tv/The Show/S01E01.mkv',
              'droppedPath': '/downloads/The.Show.mkv',
            },
          ),
        ],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await tester.tap(find.text('The.Show.S01E01.1080p').first);
      await step(tester);

      final sheet = find.byType(BottomSheet);
      expect(sheet, findsOneWidget);
      for (final text in [
        'Grabbed',
        'Series: The Show',
        'Release: The.Show.S01E01.1080p',
        'Quality: Bluray-1080p',
        'Languages: English, French',
        'Custom formats: x265, HDR',
        'Custom format score: 120',
        'Indexer: NZB Index',
        'Download client: SAB',
        'Release group: GRP',
        'Message: It stalled',
        'Imported to: /tv/The Show/S01E01.mkv',
        'Source file: /downloads/The.Show.mkv',
      ]) {
        expect(
          find.descendant(of: sheet, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      final dateLine = tester.widget<Text>(
        find.descendant(of: sheet, matching: find.textContaining('Date:')),
      );
      expect(dateLine.data, startsWith('Date: '));
      expect(dateLine.data, contains('2026'));
      expect(dateLine.data, contains(RegExp('(February|March) [0-9]+, 2026')));

      await tester.tap(find.text('Close'));
      await step(tester);

      expect(find.byType(BottomSheet), findsNothing);
      await app.stop(tester);
    });

    testWidgets('leave out what the server did not say', (tester) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [grab(1, title: 'Plain', type: HistoryEventType.failed)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await tester.tap(find.text('Plain'));
      await step(tester);

      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('Download failed')),
        findsOneWidget,
      );
      for (final label in [
        'Series:',
        'Quality:',
        'Languages:',
        'Custom formats:',
        'Custom format score:',
        'Indexer:',
        'Service:',
      ]) {
        expect(
          find.descendant(of: sheet, matching: find.textContaining(label)),
          findsNothing,
          reason: label,
        );
      }
      await app.stop(tester);
    });

    testWidgets('name the service when there are several', (tester) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [grab(1, title: 'One')],
      ];
      module.of('Attic').pages = [
        [grab(1, title: 'Two', day: 2)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar', 'Attic']);
      await openHistoryTab(tester);

      await tester.tap(find.text('One'));
      await step(tester);

      expect(find.text('Service: Cellar'), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('blocklist filters', () {
    ItemRef ref(int id) => _series('any', id);

    testWidgets('filter by protocol, and say when nothing fits', (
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
              indexer: 'NZB',
            ),
            blocked(1, protocol: DownloadProtocol.torrent, series: 'The Show'),
          ],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      expect(find.text('Protocol: Usenet'), findsOneWidget);
      expect(find.text('Protocol: Torrent'), findsOneWidget);
      expect(find.text('Indexer: NZB'), findsOneWidget);
      expect(find.text('Series: The Show'), findsOneWidget);
      expect(fake.blocklistFilters, isEmpty);

      await _openFilters(tester);
      expect(find.text('Filter the blocklist'), findsOneWidget);
      await _tapInSheet(tester, 'Torrent');

      expect(fake.blocklistFilters.last.protocols, {DownloadProtocol.torrent});
      await _tapInSheet(tester, 'Show results');
      expect(find.text('Release 1'), findsOneWidget);
      expect(find.text('Release 2'), findsNothing);
      expect(find.text('Filters: 1 in use'), findsOneWidget);

      await _openFilters(tester);
      await _tapInSheet(tester, 'Torrent');
      await _tapInSheet(tester, 'Usenet');
      await _tapInSheet(tester, 'Show results');
      expect(find.text('Release 2'), findsOneWidget);

      await tester.tap(find.text('Clear filters'));
      await step(tester);
      expect(find.text('Release 1'), findsOneWidget);
      expect(find.text('Release 2'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('filter by series from the choices', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final fake = module.controlledOf('Cellar')
        ..choiceList = HistoryChoices(
          series: [
            (ref: ref(1), name: 'Alpha Show'),
            (ref: ref(2), name: 'Beta Show'),
          ],
        )
        ..blocked = [
          [blocked(2, day: 2, ref: ref(2)), blocked(1, ref: ref(1))],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      await _openFilters(tester);
      await _tapInSheet(tester, 'Beta Show');
      await _tapInSheet(tester, 'Show results');

      expect(fake.blocklistFilters.last.series, {ref(2)});
      expect(find.text('Release 2'), findsOneWidget);
      expect(find.text('Release 1'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a filter change starts again from the first page', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final fake = module.controlledOf('Cellar')
        ..blocked = [
          [blocked(3, day: 3, protocol: DownloadProtocol.torrent)],
          [blocked(2, day: 2, protocol: DownloadProtocol.torrent)],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      await tester.tap(find.text('Show older entries'));
      await step(tester);
      expect(fake.blocklistReads, [1, 2]);

      await _openFilters(tester);
      await _tapInSheet(tester, 'Torrent');
      await _tapInSheet(tester, 'Show results');

      expect(fake.blocklistFilteredReads.last, 1);
      expect(find.text('Release 2'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('select all of the filtered list and remove it', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final fake = module.controlledOf('Cellar')
        ..blocked = [
          [
            blocked(3, day: 3, protocol: DownloadProtocol.torrent),
            blocked(2, day: 2, protocol: DownloadProtocol.usenet),
            blocked(1, protocol: DownloadProtocol.torrent),
          ],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      await _openFilters(tester);
      await _tapInSheet(tester, 'Torrent');
      await _tapInSheet(tester, 'Show results');
      await tester.tap(find.text('Select'));
      await step(tester);
      await tester.tap(find.text('Select all'));
      await step(tester);

      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.text('Remove selected'));
      await step(tester);
      expect(find.text('Remove 2 entries from the blocklist?'), findsOneWidget);
      expect(find.text('The server may grab these releases again.'), findsOne);
      await confirm(tester, 'Remove 2 entries');
      await tester.pump(const Duration(minutes: 1));

      expect(fake.writes, ['unblock [3, 1]']);
      await app.stop(tester);
    });

    testWidgets('say when nothing fits', (tester) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').blocked = [
        [blocked(1, protocol: DownloadProtocol.usenet)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      await _openFilters(tester);
      await _tapInSheet(tester, 'Torrent');
      await _tapInSheet(tester, 'Show results');

      expect(find.text('No blocklist entry fits the filters.'), findsOne);
      expect(find.text('The blocklist is empty.'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a service without them shows none', (tester) async {
      useScreen(tester, const Size(400, 1600));
      module.of('Attic').blocked = [
        [blocked(1)],
      ];
      final (app, _) = await startWith(tester, module, ['Attic']);
      await openBlocklist(tester);

      expect(find.textContaining('Filters:'), findsNothing);
      await app.stop(tester);
    });
  });

  group('accessibility', () {
    for (final trueBlack in [false, true]) {
      testWidgets('every chip label is whole at 200% text on 320 dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        useScreen(tester, const Size(320, 568));
        const quality = 'Bluray-2160p Remux Proper from a long profile';
        const language = 'Portuguese as spoken in Brazil';
        module.controlledOf('Cellar')
          ..choiceList = const HistoryChoices(
            qualities: [(id: 7, name: quality)],
            languages: [(id: 1, name: language)],
          )
          ..pages = [
            [grab(1)],
          ];
        final (app, _) = await startWith(tester, module, ['Cellar']);
        if (trueBlack) {
          await app.services.preferences.setThemeMode(AppThemeMode.dark);
          await app.services.preferences.setTrueBlack(true);
        }
        await openHistoryTab(tester);
        const kinds = [
          'All',
          'Grabbed',
          'Imported',
          'Download failed',
          'File deleted',
          'File renamed',
          'Download ignored',
        ];
        expectChipLabelsFit(kinds);

        await tester.ensureVisible(_chip('Download ignored'));
        await step(tester);
        await tester.tap(_chip('Download ignored'));
        await step(tester);
        expect(
          tester.widget<ChoiceChip>(_chip('Download ignored')).selected,
          isTrue,
        );
        expect(
          tester.getSemantics(find.text('Download ignored')),
          isSemantics(isSelected: true),
        );
        expectChipLabelsFit(kinds);
        for (final label in kinds) {
          expect(tester.getSize(_chip(label)).height, greaterThanOrEqualTo(48));
        }
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);

        await _openFilters(tester);
        await _tapInSheet(tester, quality);
        expectChipLabelsFit([quality, language]);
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

      testWidgets('history is usable at 200% text on 320 dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        useScreen(tester, const Size(320, 568));
        module.controlledOf('Cellar')
          ..choiceList = HistoryChoices(
            series: [(ref: _series('x', 1), name: 'A show with a long name')],
            qualities: const [(id: 7, name: 'Bluray-1080p')],
            languages: const [(id: 1, name: 'English')],
          )
          ..pages = [
            [
              grab(
                1,
                title: 'A.Very.Long.Release.Name.Without.Any.Space' * 2,
                quality: _hd,
                seriesTitle: 'A show with a long name',
                languages: const ['English'],
                customFormats: const ['x265'],
                score: 5,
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

        await _openFilters(tester);
        expect(tester.takeException(), isNull);
        final scrollable = find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first;
        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          scrollable: scrollable,
        );
        await _tapInSheet(tester, 'Show results');

        await tester.ensureVisible(find.textContaining('A.Very.Long').first);
        await step(tester);
        await tester.tap(find.textContaining('A.Very.Long').first);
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

      testWidgets('blocklist is usable at 200% text on 320 dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        useScreen(tester, const Size(320, 568));
        module.controlledOf('Cellar')
          ..choiceList = HistoryChoices(
            series: [(ref: _series('x', 1), name: 'A show with a long name')],
          )
          ..blocked = [
            [
              blocked(
                1,
                protocol: DownloadProtocol.torrent,
                indexer: 'An indexer with a long name',
                series: 'A show with a long name',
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
        expectChipLabelsFit(['Torrent', 'Usenet']);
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

    testWidgets('the protocol chip labels are whole at 300% text on 320 dp', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      useScreen(tester, const Size(320, 640));
      module.controlledOf('Cellar').blocked = [
        [blocked(1, protocol: DownloadProtocol.torrent)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      await _openFilters(tester);

      expectChipLabelsFit(['Torrent', 'Usenet']);
      await app.stop(tester);
    });

    testWidgets('every control keeps 48 dp and the button reads as one '
        'sentence', (tester) async {
      final semantics = tester.ensureSemantics();
      useScreen(tester, const Size(400, 1200));
      module.controlledOf('Cellar').pages = [
        [grab(1)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      for (final chip in find.byType(ChoiceChip).evaluate()) {
        final size = tester.getSize(find.byWidget(chip.widget));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      final button = tester.getSize(
        find.ancestor(
          of: find.text('Filters: none in use'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(button.height, greaterThanOrEqualTo(48));
      expect(button.width, greaterThanOrEqualTo(48));
      expect(find.bySemanticsLabel('Filters: none in use'), findsOneWidget);
      expect(find.bySemanticsLabel('Filter history by event'), findsOneWidget);
      semantics.dispose();
      await app.stop(tester);
    });
  });
}
