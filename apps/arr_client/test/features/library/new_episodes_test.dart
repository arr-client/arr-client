library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/library/library_entry.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import 'library_screen_test.dart' show openLibrary, pumpSome;

final _shows = <String, FakeLibrary>{};

final _module = FakeModule(
  'shows',
  offers: {CapabilityKind.library},
  itemKind: MediaKind.series,
  category: ModuleCategory.series,
  library: (context) => _shows[context.instance.name]!,
);

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

Series _series(
  String title, {
  String instance = 'x',
  int id = 1,
  int files = 5,
  ItemState state = ItemState.downloaded,
  DateTime? added,
}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title,
  sortTitle: title.toLowerCase(),
  monitored: true,
  state: state,
  episodeFileCount: files,
  episodeCount: files,
  addedAt: added,
);

SeenMark _seen(int files) => SeenMark(
  seenAt: DateTime.now().toUtc().subtract(const Duration(days: 3)),
  fileCount: files,
);

Future<TestApp> start(WidgetTester tester) async {
  usePhone(tester);
  return TestApp.start(tester, modules: [_module]);
}

Future<String> _addShows(
  TestApp app,
  List<Series> Function(String id) items,
) async {
  final library = FakeLibrary(itemKind: MediaKind.series);
  _shows['Shows'] = library;
  final id = await app.add(_module, 'Shows');
  library.items = items(id);
  return id;
}

Widget _app(Widget body, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? ArrTheme.light(),
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: body),
);

void main() {
  group('the library of series', () {
    setUp(_shows.clear);

    testWidgets('marks a series that gained episodes since it was seen', (
      tester,
    ) async {
      final app = await start(tester);
      final id = await _addShows(app, (id) => [_series('Alpha', instance: id)]);
      await app.services.seen.scope(id).mark(1, _seen(3));
      final semantics = tester.ensureSemantics();

      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('New 2'), findsOneWidget);
      expect(find.text('Downloaded'), findsOneWidget);
      expect(find.text('Caught up'), findsNothing);
      expect(
        find.bySemanticsLabel(
          'Alpha, Downloaded, 2 new episodes, 100% (5 of 5 episodes)',
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('says caught up when every file was seen', (tester) async {
      final app = await start(tester);
      final id = await _addShows(app, (id) => [_series('Alpha', instance: id)]);
      await app.services.seen.scope(id).mark(1, _seen(5));
      final semantics = tester.ensureSemantics();

      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('Caught up'), findsOneWidget);
      expect(find.text('Downloaded'), findsNothing);
      expect(find.textContaining('New'), findsNothing);
      expect(
        find.bySemanticsLabel('Alpha, Caught up, 100% (5 of 5 episodes)'),
        findsOneWidget,
      );
      semantics.dispose();
      await app.stop(tester);
    });

    testWidgets('clears the marker when the series is marked seen', (
      tester,
    ) async {
      final app = await start(tester);
      final id = await _addShows(app, (id) => [_series('Alpha', instance: id)]);
      final scope = app.services.seen.scope(id);
      await scope.mark(1, _seen(3));
      await openLibrary(tester, app);
      await pumpSome(tester);
      expect(find.text('New 2'), findsOneWidget);

      await scope.mark(
        1,
        SeenMark(seenAt: DateTime.now().toUtc(), fileCount: 5),
      );
      await pumpSome(tester);

      expect(find.textContaining('New'), findsNothing);
      expect(find.text('Caught up'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('keeps the marks of two instances apart', (tester) async {
      final app = await start(tester);
      final id = await _addShows(app, (id) => [_series('Alpha', instance: id)]);
      final other = FakeLibrary(itemKind: MediaKind.series);
      _shows['Anime'] = other;
      final otherId = await app.add(_module, 'Anime');
      other.items = [_series('Beta', instance: otherId)];
      await app.services.seen.scope(id).mark(1, _seen(3));
      await app.services.seen.scope(otherId).mark(1, _seen(5));

      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('New 2'), findsOneWidget);
      expect(find.text('Caught up'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('marks a series added this week that was never opened', (
      tester,
    ) async {
      final app = await start(tester);
      await _addShows(
        app,
        (id) => [
          _series(
            'Alpha',
            instance: id,
            added: DateTime.now().subtract(const Duration(days: 1)),
          ),
          _series(
            'Beta',
            instance: id,
            id: 2,
            added: DateTime.now().subtract(const Duration(days: 200)),
          ),
        ],
      );

      await openLibrary(tester, app);
      await pumpSome(tester);

      expect(find.text('New 5'), findsOneWidget);
      expect(find.text('Caught up'), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('the tiles of a series', () {
    final artwork = _NoArtwork();
    final entry = LibraryEntry(_series('Alpha', id: 7));

    for (final (mode, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final (width, scale) in [
        (narrowWidth, largestTextScale),
        (412.0, 1.0),
      ]) {
        for (final news in [
          const SeriesNews(newCount: 12, caughtUp: false),
          const SeriesNews(newCount: 0, caughtUp: true),
        ]) {
          testWidgets(
            'are accessible with ${news.hasNew ? 'a new marker' : 'caught up'} '
            'at $scale x text on $width dp, $mode',
            (tester) async {
              final semantics = tester.ensureSemantics();
              useScreenSize(tester, width, 800);
              useTextScale(tester, scale);
              await tester.pumpWidget(
                _app(
                  theme: theme,
                  ListView(
                    children: [
                      Builder(
                        builder: (context) => SizedBox(
                          height: LibraryListTile.height(
                            context,
                            showsNews: true,
                            showsFact: true,
                          ),
                          child: LibraryListTile(
                            entry: entry,
                            artwork: artwork,
                            fact: 'Dec 8, 2026',
                            news: news,
                            onTap: () {},
                          ),
                        ),
                      ),
                      Builder(
                        builder: (context) {
                          final tile = (width - 32) / 2;
                          return SizedBox(
                            width: tile,
                            height: LibraryGridTile.height(
                              context,
                              tile,
                              showsInstance: false,
                              showsFact: true,
                            ),
                            child: LibraryGridTile(
                              entry: entry,
                              artwork: artwork,
                              width: tile,
                              fact: 'Dec 8, 2026',
                              showsFact: true,
                              news: news,
                              onTap: () {},
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );

              expect(tester.takeException(), isNull);
              expect(
                find.text(news.hasNew ? 'New 12' : 'Caught up'),
                findsNWidgets(2),
              );
              await expectAccessibleThroughout(tester, bothThemes: false);
              semantics.dispose();
            },
          );
        }
      }
    }
  });
}
