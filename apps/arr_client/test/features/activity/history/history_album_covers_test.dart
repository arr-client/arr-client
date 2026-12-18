import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/artwork/row_thumbnail.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/support.dart';
import '../../../text_fits.dart';
import '../../home/support.dart' show ArtworkSpy;
import '../queue/support.dart';
import 'support.dart';

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.other,
    remoteUrl: Uri.parse('https://images.invalid/$name-disc.jpg'),
  ),
  MediaImage(
    type: MediaImageType.cover,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Uri _url(String name) => Uri.parse('https://images.invalid/$name.jpg');

const _long = 'A Very Long Artist Name - An Album With A Very Long Title';

Future<(TestApp, ArtworkSpy)> _start(
  WidgetTester tester,
  ActivityModule module,
  void Function(FakeActivity server, String id) seed, {
  bool artwork = true,
  double textScale = 1,
  bool trueBlack = false,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final spy = ArtworkSpy();
  final app = await TestApp.start(tester, modules: [module]);
  final id = await app.add(module, 'Cellar');
  seed(module.of('Cellar'), id);
  if (!artwork) {
    await app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  if (trueBlack) await app.services.preferences.setTrueBlack(true);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        spy.override,
      ],
      child: app.widget,
    ),
  );
  await tester.pumpAndSettle();
  return (app, spy);
}

Future<void> _stop(WidgetTester tester, TestApp app) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pump(const Duration(seconds: 11));
  await app.stop(tester);
}

HistoryEvent _event(
  String instance,
  int id, {
  String? name,
  List<MediaImage> images = const [],
  HistoryEventType type = HistoryEventType.grabbed,
}) => HistoryEvent(
  id: id,
  eventType: type,
  date: DateTime.utc(2026, 3, 1, 12),
  sourceTitle: 'Release $id',
  itemRef: ItemRef(instanceId: instance, kind: MediaKind.album, remoteId: id),
  seriesTitle: name,
  images: images,
);

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule());

  group('album history', () {
    testWidgets('an album event shows the cover beside the event word', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.pages = [
          [
            _event(
              id,
              1,
              name: 'Band - Record',
              images: _art('record'),
              type: HistoryEventType.failed,
            ),
            _event(id, 2, name: 'Band - Other'),
          ],
        ],
      );
      await openHistoryTab(tester);

      expect(find.byType(CoverThumbnail), findsOneWidget);
      expect(find.byType(PosterThumbnail), findsNothing);
      expect(find.text('Download failed'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsWidgets);
      expect(find.text('Album: Band - Record'), findsOneWidget);
      expect(spy.served, contains(_url('record')));
      expect(spy.served, isNot(contains(_url('record-disc'))));
      await _stop(tester, app);
    });

    testWidgets('with artwork off a placeholder shows and no image is asked '
        'for', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.pages = [
          [_event(id, 1, name: 'Band - Record', images: _art('record'))],
        ],
        artwork: false,
      );
      await openHistoryTab(tester);

      expect(find.byType(CoverThumbnail), findsOneWidget);
      expect(spy.served, isEmpty);
      expect(find.byType(Image), findsNothing);
      expect(find.text('Grabbed'), findsOneWidget);
      await _stop(tester, app);
    });

    testWidgets('an album event without images keeps its event icon', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.pages = [
          [_event(id, 1, name: 'Band - Record', type: HistoryEventType.failed)],
        ],
      );
      await openHistoryTab(tester);

      expect(find.byType(CoverThumbnail), findsNothing);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
      expect(find.text('Download failed'), findsOneWidget);
      expect(spy.asked, isEmpty);
      await _stop(tester, app);
    });

    testWidgets('builds only the rows in view of 200', (tester) async {
      useScreen(tester, const Size(400, 800));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.pages = [
          [
            for (var n = 200; n >= 1; n--)
              _event(id, n, name: 'Band - Record $n', images: _art('r$n')),
          ],
        ],
      );
      await openHistoryTab(tester);

      final built = find.byType(CoverThumbnail, skipOffstage: false);
      expect(built, findsWidgets);
      expect(tester.widgetList(built).length, lessThan(40));
      expect(spy.asked.length, lessThan(40));
      expect(spy.served.length, lessThan(40));
      await _stop(tester, app);
    });

    for (final theme in ['light', 'dark', 'true black']) {
      for (var step4 = 4; step4 <= 12; step4++) {
        final scale = step4 / 4;
        testWidgets('fits 320 dp at ${(scale * 100).round()}% text in $theme', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          if (theme != 'light') {
            tester.platformDispatcher.platformBrightnessTestValue =
                Brightness.dark;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
          }
          useScreen(tester, const Size(320, 640));
          final (app, _) = await _start(
            tester,
            module,
            (server, id) => server.pages = [
              [
                _event(
                  id,
                  1,
                  name: _long,
                  images: _art('record'),
                  type: HistoryEventType.failed,
                ),
              ],
            ],
            textScale: scale,
            trueBlack: theme == 'true black',
          );
          await go(tester, 'Activity');
          final tab = find.widgetWithText(Tab, 'History');
          await tester.ensureVisible(tab);
          await step(tester);
          await tester.tap(tab);
          await step(tester);

          await tester.scrollUntilVisible(
            find.textContaining('A Very Long'),
            100,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(tester.takeException(), isNull);
          expectTextFits(find.textContaining('A Very Long'));
          expectTextFits(find.text('Download failed'));
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await _stop(tester, app);
        });
      }
    }
  });
}
