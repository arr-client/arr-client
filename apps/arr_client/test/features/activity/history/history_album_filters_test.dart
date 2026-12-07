import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../text_fits.dart';
import '../queue/support.dart';
import 'support.dart';

const _lidarrKinds = [
  HistoryEventType.grabbed,
  HistoryEventType.imported,
  HistoryEventType.failed,
  HistoryEventType.deleted,
  HistoryEventType.renamed,
  HistoryEventType.retagged,
  HistoryEventType.ignored,
];

const _flac = Quality(id: 6, name: 'FLAC');
const _mp3 = Quality(id: 4, name: 'MP3-320');

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

Future<void> _openFilters(WidgetTester tester) async {
  await tester.ensureVisible(find.textContaining('Filters:'));
  await step(tester);
  await tester.tap(find.textContaining('Filters:'));
  await step(tester);
}

Finder _inSheet(String text) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule(controlled: {'Cellar', 'Pantry'}));

  group('history filters of a music service', () {
    testWidgets('name every kind of event Lidarr writes', (tester) async {
      useScreen(tester, const Size(400, 1200));
      module.controlledOf('Cellar')
        ..kinds = _lidarrKinds
        ..pages = [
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
        'File retagged',
        'Download ignored',
      ]) {
        expect(_chip(label), findsOneWidget, reason: label);
      }
      await app.stop(tester);
    });

    testWidgets('leave retagged out where the service never writes it', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1200));
      module.controlledOf('Cellar').pages = [
        [grab(1)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      expect(_chip('Grabbed'), findsOneWidget);
      expect(_chip('File retagged'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('offer the kinds of every service in a profile', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1200));
      module.controlledOf('Cellar')
        ..kinds = _lidarrKinds
        ..pages = [
          [grab(1)],
        ];
      module.controlledOf('Pantry').pages = [
        [grab(2)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar', 'Pantry']);
      await openHistoryTab(tester);

      expect(_chip('File retagged'), findsOneWidget);
      expect(_chip('Grabbed'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('list the retagged events and ask for them', (tester) async {
      useScreen(tester, const Size(400, 1200));
      final fake = module.controlledOf('Cellar')
        ..kinds = _lidarrKinds
        ..pages = [
          [grab(3, day: 3), grab(2, day: 2, type: HistoryEventType.retagged)],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);
      expect(find.text('Release 3'), findsOneWidget);

      await tester.ensureVisible(_chip('File retagged'));
      await tester.tap(_chip('File retagged'));
      await step(tester);

      expect(fake.filters.last.eventType, HistoryEventType.retagged);
      expect(find.text('Release 2'), findsOneWidget);
      expect(find.text('Release 3'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('the sheet lists the qualities and no languages', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1200));
      final fake = module.controlledOf('Cellar')
        ..kinds = _lidarrKinds
        ..choiceList = const HistoryChoices(
          qualities: [(id: 4, name: 'MP3-320'), (id: 6, name: 'FLAC')],
        )
        ..pages = [
          [grab(2, day: 2, quality: _flac), grab(1, day: 1, quality: _mp3)],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await _openFilters(tester);

      expect(_inSheet('Quality'), findsOneWidget);
      expect(_inSheet('FLAC'), findsOneWidget);
      expect(_inSheet('MP3-320'), findsOneWidget);
      expect(_inSheet('Languages'), findsNothing);
      expect(_inSheet('Series'), findsNothing);

      await tester.tap(_inSheet('FLAC'));
      await step(tester);

      expect(fake.filters.last.qualities, {6});
      await app.stop(tester);
    });
  });

  group('blocklist filters of a music service', () {
    testWidgets('filter by protocol', (tester) async {
      useScreen(tester, const Size(400, 1200));
      final fake = module.controlledOf('Cellar')
        ..blocked = [
          [
            blocked(2, day: 2, protocol: DownloadProtocol.usenet),
            blocked(1, day: 1, protocol: DownloadProtocol.torrent),
          ],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      await _openFilters(tester);
      await tester.tap(_inSheet('Torrent'));
      await step(tester);

      expect(fake.blocklistFilters.last.protocols, {DownloadProtocol.torrent});
      await app.stop(tester);
    });
  });

  group('accessibility', () {
    for (final trueBlack in [false, true]) {
      testWidgets('the seven kinds fit 320 dp at 200% text'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        useScreen(tester, const Size(320, 568));
        module.controlledOf('Cellar')
          ..kinds = _lidarrKinds
          ..choiceList = const HistoryChoices(
            qualities: [(id: 6, name: 'FLAC'), (id: 4, name: 'MP3-320')],
          )
          ..pages = [
            [
              grab(
                1,
                title: 'Artist.Name-Album.Title.With.A.Long.Name-2020-FLAC',
                type: HistoryEventType.retagged,
                quality: _flac,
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
        expectTextFits(find.text('File retagged'));
        expectTextFits(find.text('Download ignored'));
        for (final chip in tester.widgetList<ChoiceChip>(
          find.byType(ChoiceChip),
        )) {
          final box = tester.getSize(find.byWidget(chip));
          expect(box.height, greaterThanOrEqualTo(48));
        }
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
