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

ItemRef _ref(String instance, MediaKind kind, int id) =>
    ItemRef(instanceId: instance, kind: kind, remoteId: id);

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Uri _url(String name) => Uri.parse('https://images.invalid/$name.jpg');

const _long = 'A Film With A Very Long Title That Has To Wrap Around (1999)';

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

Finder _poster(String title) => find.descendant(
  of: find.widgetWithText(ListTile, title),
  matching: find.byType(PosterThumbnail),
);

HistoryEvent _event(
  String instance,
  int id, {
  String? name,
  List<MediaImage> images = const [],
  HistoryEventType type = HistoryEventType.grabbed,
  MediaKind kind = MediaKind.movie,
}) => HistoryEvent(
  id: id,
  eventType: type,
  date: DateTime.utc(2026, 3, 1, 12),
  sourceTitle: 'Release $id',
  itemRef: _ref(instance, kind, id),
  seriesTitle: name,
  images: images,
);

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule());

  group('history', () {
    testWidgets('a movie event shows the poster beside the event word', (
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
              name: 'Dune',
              images: _art('dune'),
              type: HistoryEventType.failed,
            ),
            _event(id, 2, name: 'Other'),
          ],
        ],
      );
      await openHistoryTab(tester);

      expect(find.byType(PosterThumbnail), findsOneWidget);
      expect(
        tester
            .widget<PosterThumbnail>(find.byType(PosterThumbnail))
            .images
            .map((image) => image.remoteUrl),
        [_url('dune')],
      );
      expect(find.text('Download failed'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsWidgets);
      expect(find.text('Movie: Dune'), findsOneWidget);
      expect(spy.served, contains(_url('dune')));
      await _stop(tester, app);
    });

    testWidgets('with artwork off a placeholder shows and no image is asked '
        'for', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.pages = [
          [_event(id, 1, name: 'Dune', images: _art('dune'))],
        ],
        artwork: false,
      );
      await openHistoryTab(tester);

      expect(find.byType(PosterThumbnail), findsOneWidget);
      expect(spy.served, isEmpty);
      expect(find.byType(Image), findsNothing);
      expect(find.text('Grabbed'), findsOneWidget);
      await _stop(tester, app);
    });

    testWidgets('a movie event without images keeps its event icon', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.pages = [
          [_event(id, 1, name: 'Dune', type: HistoryEventType.failed)],
        ],
      );
      await openHistoryTab(tester);

      expect(find.byType(PosterThumbnail), findsNothing);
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
              _event(id, n, name: 'Film $n', images: _art('film$n')),
          ],
        ],
      );
      await openHistoryTab(tester);

      final built = find.byType(PosterThumbnail, skipOffstage: false);
      expect(built, findsWidgets);
      expect(tester.widgetList(built).length, lessThan(40));
      expect(spy.asked.length, lessThan(40));
      expect(spy.served.length, lessThan(40));
      await _stop(tester, app);
    });

    for (final theme in ['light', 'dark', 'true black']) {
      for (final scale in [1.0, 2.0, 3.0]) {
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
                  images: _art('film'),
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
            find.textContaining('A Film With'),
            100,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(tester.takeException(), isNull);
          expectTextFits(find.textContaining('A Film With'));
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await _stop(tester, app);
        });
      }
    }

    testWidgets('a series event without an episode keeps its icon', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.pages = [
          [_event(id, 1, images: _art('show'), kind: MediaKind.series)],
        ],
      );
      await openHistoryTab(tester);

      expect(find.byType(PosterThumbnail), findsNothing);
      expect(spy.asked, isEmpty);
      await _stop(tester, app);
    });
  });

  group('blocklist', () {
    testWidgets('a movie and a series row show their own poster, a record '
        'without images a placeholder', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.blocked = [
          [
            blocked(
              3,
              title: 'Film.Release',
              series: 'Dune',
              ref: _ref(id, MediaKind.movie, 3),
              images: _art('dune'),
            ),
            blocked(
              2,
              title: 'Show.Release',
              series: 'Show',
              ref: _ref(id, MediaKind.series, 2),
              images: _art('show'),
            ),
            blocked(
              1,
              title: 'Bare.Release',
              series: 'Bare',
              ref: _ref(id, MediaKind.movie, 1),
            ),
          ],
        ],
      );
      await openBlocklist(tester);

      PosterThumbnail posterOf(String title) =>
          tester.widget<PosterThumbnail>(_poster(title));
      expect(posterOf('Film.Release').kind, MediaKind.movie);
      expect(posterOf('Film.Release').images.single.remoteUrl, _url('dune'));
      expect(posterOf('Show.Release').kind, MediaKind.series);
      expect(posterOf('Show.Release').images.single.remoteUrl, _url('show'));
      expect(posterOf('Bare.Release').images, isEmpty);
      expect(spy.served, containsAll([_url('dune'), _url('show')]));
      expect(tester.takeException(), isNull);
      expect(find.text('Movie: Dune'), findsOneWidget);
      expect(find.text('Series: Show'), findsOneWidget);
      await _stop(tester, app);
    });

    testWidgets('a row without a subject keeps the block icon', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final (app, _) = await _start(
        tester,
        module,
        (server, id) => server.blocked = [
          [blocked(1)],
        ],
      );
      await openBlocklist(tester);

      expect(find.byType(PosterThumbnail), findsNothing);
      expect(find.byIcon(Icons.block_outlined), findsOneWidget);
      await _stop(tester, app);
    });

    testWidgets('with artwork off a placeholder shows and no image is asked '
        'for', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.blocked = [
          [
            blocked(
              1,
              title: 'Film.Release',
              series: 'Dune',
              ref: _ref(id, MediaKind.movie, 1),
              images: _art('dune'),
            ),
          ],
        ],
        artwork: false,
      );
      await openBlocklist(tester);

      expect(find.byType(PosterThumbnail), findsOneWidget);
      expect(spy.served, isEmpty);
      expect(find.byType(Image), findsNothing);
      await _stop(tester, app);
    });

    testWidgets('select mode keeps the poster beside the checkbox and the '
        'targets at 48 dp', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final (app, _) = await _start(
        tester,
        module,
        (server, id) => server.blocked = [
          [
            blocked(
              2,
              title: 'Film.Release',
              series: 'Dune',
              ref: _ref(id, MediaKind.movie, 2),
              images: _art('dune'),
            ),
            blocked(
              1,
              title: 'Show.Release',
              series: 'Show',
              ref: _ref(id, MediaKind.series, 1),
            ),
          ],
        ],
      );
      await openBlocklist(tester);
      await tester.tap(find.text('Select'));
      await step(tester);

      expect(find.byType(Checkbox), findsNWidgets(2));
      expect(find.byType(PosterThumbnail), findsNWidgets(2));
      expect(
        tester.getSize(find.byType(CheckboxListTile).first).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(find.text('Film.Release'));
      await step(tester);
      expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile).first)
            .value,
        isTrue,
      );
      expect(find.text('1 selected'), findsOneWidget);
      await _stop(tester, app);
    });

    testWidgets('builds only the rows in view of 200', (tester) async {
      useScreen(tester, const Size(400, 800));
      final (app, spy) = await _start(
        tester,
        module,
        (server, id) => server.blocked = [
          [
            for (var n = 200; n >= 1; n--)
              blocked(
                n,
                title: 'Release.$n',
                series: 'Film $n',
                ref: _ref(id, MediaKind.movie, n),
                images: _art('film$n'),
              ),
          ],
        ],
      );
      await openBlocklist(tester);

      final built = find.byType(PosterThumbnail, skipOffstage: false);
      expect(built, findsWidgets);
      expect(tester.widgetList(built).length, lessThan(40));
      expect(spy.served.length, lessThan(40));
      await _stop(tester, app);
    });

    for (final scale in [1.0, 2.0, 3.0]) {
      for (final select in [false, true]) {
        testWidgets('fits 320 dp at ${(scale * 100).round()}% text'
            '${select ? ' in select mode' : ''}', (tester) async {
          final semantics = tester.ensureSemantics();
          useScreen(tester, const Size(320, 640));
          final (app, _) = await _start(
            tester,
            module,
            (server, id) => server.blocked = [
              [
                blocked(
                  1,
                  title: 'Film.Release',
                  series: _long,
                  ref: _ref(id, MediaKind.movie, 1),
                  images: _art('film'),
                ),
              ],
            ],
            textScale: scale,
          );
          await openBlocklist(tester);
          if (select) {
            await tester.tap(find.text('Select'));
            await step(tester);
          }

          await tester.scrollUntilVisible(
            find.textContaining('A Film With'),
            100,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(tester.takeException(), isNull);
          expectTextFits(find.textContaining('A Film With'));
          await expectAccessibleThroughout(tester);
          semantics.dispose();
          await _stop(tester, app);
        });
      }
    }

    testWidgets('are accessible in true black', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      useScreen(tester, const Size(320, 640));
      final (app, _) = await _start(
        tester,
        module,
        (server, id) => server.blocked = [
          [
            blocked(
              1,
              title: 'Film.Release',
              series: 'Dune',
              ref: _ref(id, MediaKind.movie, 1),
            ),
          ],
        ],
        trueBlack: true,
      );
      await openBlocklist(tester);

      await expectAccessibleThroughout(tester);
      semantics.dispose();
      await _stop(tester, app);
    });
  });
}
