library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/app/slots/torrent_library_slot.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../features/activity/queue/support.dart';
import '../../features/home/support.dart' show ArtworkSpy;
import '../../text_fits.dart';
import '../fake_library.dart';
import '../support.dart';

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

class _Scene {
  _Scene(this.app, this.module, this.ids, this.opened, this.shown);

  final TestApp app;

  final QueueModule module;

  final Map<String, String> ids;

  final List<String> opened;

  final List<TorrentLibrary> shown;

  FakeQueue queue(String name) => module.of(name);

  ItemRef ref(String name, int id, [MediaKind kind = MediaKind.movie]) =>
      ItemRef(instanceId: ids[name]!, kind: kind, remoteId: id);
}

Future<_Scene> _open(
  WidgetTester tester, {
  List<String> services = const ['Films'],
  required void Function(_Scene scene) seed,
  List<String> hashes = const [],
  bool artwork = true,
  ArtworkSpy? spy,
  Size size = const Size(400, 1600),
  double textScale = 1,
  ThemeData? theme,
  bool withQueue = true,
}) async {
  useScreen(tester, size);
  final module = QueueModule(
    library: FakeLibrary()
      ..route = (ref) => ModuleRoute(
        instanceId: ref.instanceId,
        path: 'films/items/${ref.remoteId}',
      ),
  );
  final app = await TestApp.start(
    tester,
    modules: [if (withQueue) module else FakeModule('plain', offers: const {})],
  );
  final ids = <String, String>{};
  if (withQueue) {
    for (final name in services) {
      ids[name] = await app.add(module, name);
    }
  }
  if (!artwork) {
    await app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final opened = <String>[];
  final shown = <TorrentLibrary>[];
  final scene = _Scene(app, module, ids, opened, shown);
  seed(scene);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: TorrentLibraryReader(
            builder: (context, library) {
              shown.add(library);
              return ListView(
                children: [
                  for (final hash in hashes)
                    KeyedSubtree(
                      key: ValueKey(hash),
                      child: Column(
                        children: [
                          Text('$hash in queue: ${library.inQueue([hash])}'),
                          ?library.line(context, [hash]),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
      GoRoute(
        path: '/instances/:id/:path(.*)',
        builder: (context, state) {
          opened.add(state.uri.toString());
          return const Scaffold(body: Text('opened'));
        },
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        ?spy?.override,
      ],
      retry: (_, _) => null,
      child: ThirdPartyArtworkScope(
        allowed: artwork,
        child: MaterialApp.router(
          routerConfig: router,
          theme: theme ?? ArrTheme.light(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await step(tester);
  return scene;
}

Future<void> _close(WidgetTester tester, _Scene scene) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 11));
  await scene.app.stop(tester);
}

QueueMovie _film(String name, {int year = 2021, String art = 'film'}) =>
    QueueMovie(title: name, year: year, images: _art(art));

void main() {
  testWidgets('a torrent matches a queue entry by hash, ignoring case, and '
      'says what it is for, in what state', (tester) async {
    final scene = await _open(
      tester,
      hashes: ['aBc123', 'nothing'],
      seed: (scene) => scene.queue('Films').items = [
        entry(
          1,
          'Dune.2021.1080p',
          downloadId: 'AbC123',
          movie: _film('Dune'),
          itemRef: const ItemRef(
            instanceId: 'x',
            kind: MediaKind.movie,
            remoteId: 7,
          ),
        ),
      ],
    );

    expect(find.text('For: Dune (2021)'), findsOneWidget);
    expect(find.text('Downloading'), findsOneWidget);
    expect(find.text('aBc123 in queue: true'), findsOneWidget);
    expect(find.byType(StateBadge), findsOneWidget);
    expect(find.text('nothing in queue: false'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('nothing')),
        matching: find.textContaining('For'),
      ),
      findsNothing,
    );
    await _close(tester, scene);
  });

  testWidgets('an episode names the series and the episode number', (
    tester,
  ) async {
    final scene = await _open(
      tester,
      hashes: ['aaa'],
      seed: (scene) => scene.queue('Films').items = [
        entry(
          1,
          'Show.Name.S01E02.1080p.WEB-DL.x264-GRP',
          downloadId: 'aaa',
          episode: const QueueEpisode(seasonNumber: 1, episodeNumber: 2),
          details: const QueueDetails(seriesTitle: 'Show Name'),
        ),
      ],
    );

    expect(find.text('For: Show Name, S01E02'), findsOneWidget);
    await _close(tester, scene);
  });

  testWidgets('a season pack lists its entries with a count', (tester) async {
    final scene = await _open(
      tester,
      hashes: ['pack'],
      seed: (scene) => scene.queue('Films').items = [
        for (var i = 1; i <= 7; i++)
          entry(
            i,
            'Show.S01.1080p',
            downloadId: 'pack',
            episode: QueueEpisode(seasonNumber: 1, episodeNumber: i),
            details: const QueueDetails(seriesTitle: 'Show Name'),
          ),
      ],
    );

    expect(find.text('For 7 items'), findsOneWidget);
    expect(find.text('For: Show Name, S01E01'), findsOneWidget);
    expect(find.text('For: Show Name, S01E05'), findsOneWidget);
    expect(find.text('For: Show Name, S01E06'), findsNothing);
    expect(find.text('and 2 more'), findsOneWidget);
    await _close(tester, scene);
  });

  testWidgets('with two services the line names the service', (tester) async {
    final scene = await _open(
      tester,
      services: ['Films', 'Anime'],
      hashes: ['one', 'two'],
      seed: (scene) {
        scene.queue('Films').items = [
          entry(1, 'A', downloadId: 'one', movie: _film('First')),
        ];
        scene.queue('Anime').items = [
          entry(1, 'B', downloadId: 'two', movie: _film('Second')),
        ];
      },
    );

    expect(find.text('Downloading · Films'), findsOneWidget);
    expect(find.text('Downloading · Anime'), findsOneWidget);
    await _close(tester, scene);
  });

  testWidgets('with one service the line does not name it', (tester) async {
    final scene = await _open(
      tester,
      hashes: ['one'],
      seed: (scene) => scene.queue('Films').items = [
        entry(1, 'A', downloadId: 'one', movie: _film('First')),
      ],
    );

    expect(find.textContaining('· Films'), findsNothing);
    await _close(tester, scene);
  });

  testWidgets('a queue that could not be read makes no claim about a torrent '
      'but another queue still matches', (tester) async {
    final scene = await _open(
      tester,
      services: ['Films', 'Anime'],
      hashes: ['one', 'other'],
      seed: (scene) {
        scene.queue('Films').items = [
          entry(1, 'A', downloadId: 'one', movie: _film('First')),
        ];
        scene.queue('Anime').failure = const Unreachable();
      },
    );

    expect(find.text('one in queue: true'), findsOneWidget);
    expect(find.text('other in queue: null'), findsOneWidget);
    expect(scene.shown.last.complete, isFalse);
    expect(scene.shown.last.failed, isTrue);
    await _close(tester, scene);
  });

  testWidgets('a failed read of the only queue claims nothing', (tester) async {
    final scene = await _open(
      tester,
      hashes: ['one'],
      seed: (scene) {
        scene.queue('Films').items = [
          entry(1, 'A', downloadId: 'one', movie: _film('First')),
        ];
        scene.queue('Films').failure = const Unreachable();
      },
    );

    expect(find.text('one in queue: null'), findsOneWidget);
    expect(find.textContaining('For'), findsNothing);
    await _close(tester, scene);
  });

  testWidgets('without a queue service there is no library and no request', (
    tester,
  ) async {
    final scene = await _open(
      tester,
      withQueue: false,
      hashes: ['one'],
      seed: (scene) {},
    );

    expect(scene.shown.last.configured, isFalse);
    expect(find.text('one in queue: null'), findsOneWidget);
    expect(scene.module.queues, isEmpty);
    await _close(tester, scene);
  });

  testWidgets('one queue read serves every torrent, and it stops when the '
      'screen goes', (tester) async {
    final scene = await _open(
      tester,
      hashes: [for (var i = 0; i < 300; i++) 'h$i'],
      seed: (scene) => scene.queue('Films').items = [
        entry(
          1,
          'A',
          downloadId: 'h1',
          movie: const QueueMovie(title: 'First', year: 2021),
        ),
      ],
    );
    final queue = scene.queue('Films');

    expect(queue.reads, 1);
    await tester.pump(const Duration(seconds: 4));
    await step(tester);
    expect(queue.reads, 2);

    await tester.pumpWidget(const SizedBox.shrink());
    final before = queue.reads;
    await tester.pump(const Duration(seconds: 20));
    expect(queue.reads, before);
    await scene.app.stop(tester);
  });

  testWidgets('a tap on the line opens the item and nothing else', (
    tester,
  ) async {
    final scene = await _open(
      tester,
      hashes: ['one'],
      seed: (scene) => scene.queue('Films').items = [
        entry(
          1,
          'A',
          downloadId: 'one',
          movie: _film('First'),
          itemRef: scene.ref('Films', 7),
        ),
      ],
    );

    await tester.tap(find.text('For: First (2021)'));
    await step(tester);

    expect(scene.opened, ['/instances/${scene.ids['Films']}/films/items/7']);
    await _close(tester, scene);
  });

  testWidgets('with third-party artwork on the poster is asked for', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final scene = await _open(
      tester,
      spy: spy,
      hashes: ['one'],
      seed: (scene) => scene.queue('Films').items = [
        entry(1, 'A', downloadId: 'one', movie: _film('First')),
      ],
    );

    expect(spy.served, contains(Uri.parse('https://images.invalid/film.jpg')));
    await _close(tester, scene);
  });

  testWidgets('with third-party artwork off a placeholder shows, no image is '
      'asked for and the state keeps its word and icon', (tester) async {
    final spy = ArtworkSpy();
    final scene = await _open(
      tester,
      spy: spy,
      artwork: false,
      hashes: ['one'],
      seed: (scene) => scene.queue('Films').items = [
        entry(1, 'A', downloadId: 'one', movie: _film('First')),
      ],
    );

    expect(spy.served, isEmpty);
    expect(find.byType(Image), findsNothing);
    expect(find.byType(ArtworkPlaceholder), findsOneWidget);
    expect(find.text('Downloading'), findsOneWidget);
    expect(find.byType(StateBadge), findsOneWidget);
    await _close(tester, scene);
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('lays out at 320 dp and $scale x text, $name theme, spoken '
          'with state first', (tester) async {
        final semantics = tester.ensureSemantics();
        final scene = await _open(
          tester,
          size: const Size(320, 2400),
          textScale: scale,
          theme: theme,
          hashes: ['one', 'pack'],
          seed: (scene) => scene.queue('Films').items = [
            entry(
              1,
              'A',
              downloadId: 'one',
              movie: _film('A Film With A Very Long Title That Must Wrap'),
              itemRef: scene.ref('Films', 7),
            ),
            for (var i = 1; i <= 3; i++)
              entry(
                10 + i,
                'Pack',
                downloadId: 'pack',
                episode: QueueEpisode(seasonNumber: 1, episodeNumber: i),
                details: const QueueDetails(seriesTitle: 'Show Name Of Length'),
                itemRef: scene.ref('Films', 20 + i),
              ),
          ],
        );

        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('For', skipOffstage: false));
        final label = tester
            .getSemantics(
              find.text(
                'For: A Film With A Very Long Title That Must Wrap (2021)',
              ),
            )
            .label;
        expect(label.indexOf('Downloading'), 0);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
        await _close(tester, scene);
      });
    }
  }
}
