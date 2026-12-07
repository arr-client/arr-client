import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../text_fits.dart';
import '../queue/support.dart';
import 'support.dart';

const _flac = Quality(id: 6, name: 'FLAC');

ItemRef _album(int id) =>
    ItemRef(instanceId: 'any', kind: MediaKind.album, remoteId: id);

Finder _inSheet(String text) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

HistoryEvent _albumEvent({
  int id = 1,
  String? album = 'Artist Name - Album Title',
}) => HistoryEvent(
  id: id,
  eventType: HistoryEventType.grabbed,
  date: DateTime.utc(2026, 3, 1, 12),
  sourceTitle: 'Artist.Name-Album.Title-2020-FLAC',
  itemRef: _album(id),
  seriesTitle: album,
  quality: _flac,
);

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule(controlled: {'Cellar'}));

  group('history of albums', () {
    testWidgets('the row names artist and album above the release', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [_albumEvent(), _albumEvent(id: 2, album: null)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      expect(find.text('Album: Artist Name - Album Title'), findsOneWidget);
      expect(find.textContaining('Album:'), findsOneWidget);
      expect(find.textContaining('Series:'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('the sheet names artist and album, not a series', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      module.controlledOf('Cellar').pages = [
        [_albumEvent()],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await tester.tap(find.text('Artist.Name-Album.Title-2020-FLAC').first);
      await step(tester);

      expect(_inSheet('Album: Artist Name - Album Title'), findsOneWidget);
      expect(find.textContaining('Series:'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a long name fits 320 dp at 200% text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      useScreen(tester, const Size(320, 640));
      module.controlledOf('Cellar').pages = [
        [
          _albumEvent(
            album: 'Four Long Name Bands - Large Album With Long Title Parts',
          ),
        ],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openHistoryTab(tester);

      await tester.scrollUntilVisible(
        find.textContaining('Four Long Name Bands'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('Four Long Name Bands'));
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await app.stop(tester);
    });
  });

  group('blocklist of albums', () {
    testWidgets('the entry names its artist', (tester) async {
      useScreen(tester);
      module.of('Cellar').blocked = [
        [blocked(1, series: 'Artist Name', ref: _album(1))],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      expect(find.text('Artist: Artist Name'), findsOneWidget);
      expect(find.textContaining('Series:'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a long name fits 320 dp at 200% text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      useScreen(tester, const Size(320, 640));
      module.of('Cellar').blocked = [
        [
          blocked(
            1,
            series: 'Four Long Name Bands that must wrap',
            ref: _album(1),
          ),
        ],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      expect(tester.takeException(), isNull);
      expectTextFits(find.textContaining('Four Long Name Bands'));
      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await app.stop(tester);
    });
  });
}
