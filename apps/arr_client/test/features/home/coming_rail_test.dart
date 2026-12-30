library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/home/coming_data.dart';
import 'package:arr_client/features/home/coming_rail.dart';
import 'package:arr_client/features/home/quiet_home.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../text_fits.dart';
import '../activity/queue/support.dart' show entry;
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

const _heading = 'Coming to your library';

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

ItemRef _ref(
  HomeHarness home,
  MediaKind kind,
  int id, [
  String name = 'Films',
]) => ItemRef(instanceId: home.ids[name]!, kind: kind, remoteId: id);

QueueItem _film(
  HomeHarness home,
  int id,
  String title, {
  Duration? eta = const Duration(minutes: 20),
  double progress = 0.5,
  QueueStatus status = QueueStatus.downloading,
  TrackedState tracked = TrackedState.downloading,
  QueueSeverity severity = QueueSeverity.ok,
  List<String> messages = const [],
  String? downloadId = 'own',
  bool withRef = true,
  List<MediaImage>? images,
}) => entry(
  id,
  '$title.2020.1080p.WEB',
  eta: eta,
  progress: progress,
  status: status,
  trackedState: tracked,
  severity: severity,
  messages: messages,
  downloadId: downloadId,
  itemRef: withRef ? _ref(home, MediaKind.movie, id) : null,
  movie: QueueMovie(title: title, images: images ?? _poster('m$id')),
);

QueueItem _episode(
  HomeHarness home,
  int id,
  String series,
  int number, {
  int seriesId = 50,
  Duration? eta = const Duration(minutes: 20),
  double progress = 0.5,
  String? downloadId = 'pack',
  QueueStatus status = QueueStatus.downloading,
}) => entry(
  id,
  '$series.S01E$number.1080p.WEB',
  eta: eta,
  progress: progress,
  status: status,
  downloadId: downloadId,
  itemRef: _ref(home, MediaKind.episode, 1000 + id),
  parent: _ref(home, MediaKind.series, seriesId),
  episode: QueueEpisode(
    seasonNumber: 1,
    episodeNumber: number,
    images: _poster('s$seriesId'),
  ),
  details: QueueDetails(seriesTitle: series),
);

Future<HomeHarness> _open(
  WidgetTester tester, {
  required List<QueueItem> Function(HomeHarness home) queue,
  Size size = const Size(400, 3600),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  bool seeded = true,
  ArtworkSpy? spy,
  Completer<void>? gate,
  Set<CapabilityKind> offers = _offers,
  List<ItemRef>? opened,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: offers,
  );
  if (seeded) {
    home
      ..airing('Films', 'Night Show', DateTime(2026, 11, 26, 20, 30))
      ..premiere('Films', 'Next Film', DateTime(2026, 11, 28), id: 2)
      ..imported('Films', 'Fresh Film', DateTime(2026, 11, 26, 9), id: 3);
  }
  home.server('Films').library = FakeLibrary(items: <LibraryItem>[])
    ..route = (ref) {
      opened?.add(ref);
      throw UnimplementedError();
    };
  home.server('Films').queue
    ..items = queue(home)
    ..readGate = gate;
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _poll(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Finder _cards() => find.descendant(
  of: find.byType(ComingRail),
  matching: find.byType(PosterCard, skipOffstage: false),
);

Finder _card(String title) => find.descendant(
  of: find.byType(ComingRail),
  matching: find.byWidgetPredicate(
    (widget) => widget is PosterCard && widget.title == title,
    skipOffstage: false,
  ),
);

List<String> _titles(WidgetTester tester) => [
  for (final coming in ProviderScope.containerOf(
    tester.element(find.byType(ComingRail)),
  ).read(comingProvider).titles)
    coming.title,
];

String? _reason(WidgetTester tester, String title) =>
    tester.widget<PosterCard>(_card(title)).reason;

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

void main() {
  group('logic', () {
    test('a ring never leaves 0 to 1', () {
      expect(ringValue(-0.5), 0);
      expect(ringValue(0), 0);
      expect(ringValue(0.25), 0.25);
      expect(ringValue(1), 1);
      expect(ringValue(1.7), 1);
      expect(ringValue(double.nan), 0);
    });

    test('only a download that is arriving counts', () {
      QueueItem item({
        QueueStatus status = QueueStatus.downloading,
        TrackedState tracked = TrackedState.downloading,
        QueueSeverity severity = QueueSeverity.ok,
        List<String> messages = const [],
        double progress = 0.5,
        String? downloadId = 'x',
        ItemRef? itemRef = const ItemRef(
          instanceId: 'a',
          kind: MediaKind.movie,
          remoteId: 1,
        ),
      }) => QueueItem(
        id: 1,
        title: 'T',
        status: status,
        trackedState: tracked,
        severity: severity,
        messages: messages,
        progress: progress,
        sizeLeft: 1,
        protocol: DownloadProtocol.torrent,
        downloadId: downloadId,
        itemRef: itemRef,
      );
      expect(isComing(item()), isTrue);
      expect(isComing(item(status: QueueStatus.queued)), isFalse);
      expect(isComing(item(status: QueueStatus.paused)), isFalse);
      expect(isComing(item(status: QueueStatus.completed)), isFalse);
      expect(isComing(item(status: QueueStatus.failed)), isFalse);
      expect(
        isComing(item(status: QueueStatus.delayed, downloadId: null)),
        isTrue,
      );
      expect(
        isComing(item(status: QueueStatus.delayed, downloadId: 'x')),
        isFalse,
      );
      expect(
        isComing(item(status: QueueStatus.fallback, downloadId: '')),
        isTrue,
      );
      expect(
        isComing(
          item(status: QueueStatus.downloadClientUnavailable, downloadId: null),
        ),
        isFalse,
      );
      expect(isComing(item(tracked: TrackedState.importing)), isFalse);
      expect(isComing(item(tracked: TrackedState.importPending)), isFalse);
      expect(isComing(item(tracked: TrackedState.imported)), isFalse);
      expect(isComing(item(tracked: TrackedState.failed)), isFalse);
      expect(isComing(item(tracked: TrackedState.importBlocked)), isFalse);
      expect(isComing(item(tracked: TrackedState.unknown)), isFalse);
      expect(
        isComing(item(severity: QueueSeverity.warning, messages: ['No'])),
        isFalse,
      );
      expect(
        isComing(item(severity: QueueSeverity.error, messages: ['No'])),
        isFalse,
      );
      expect(isComing(item(severity: QueueSeverity.warning)), isTrue);
      expect(isComing(item(progress: 1)), isFalse);
      expect(isComing(item(progress: 0.999)), isTrue);
      expect(isComing(item(itemRef: null)), isFalse);
    });
  });

  group('rail', () {
    testWidgets('sits between Tonight and Coming soon with a poster and '
        'a ring', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      expect(find.text(_heading), findsOneWidget);
      expect(_top(tester, 'Tonight'), lessThan(_top(tester, _heading)));
      expect(_top(tester, _heading), lessThan(_top(tester, 'Coming soon')));
      expect(_titles(tester), ['Arriving Film']);
      final ring = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: _card('Arriving Film'),
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(ring.value, 0.5);
      expect(_reason(tester, 'Arriving Film'), 'Ready in 20 min');
      expect(
        find.descendant(
          of: _card('Arriving Film'),
          matching: find.text('Ready in 20 min'),
        ),
        findsOneWidget,
      );
      await _finish(tester, home);
    });

    testWidgets('the ring is purple, the colour of downloading', (
      tester,
    ) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      final ring = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: _card('Arriving Film'),
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(ring.color, ItemStateColors.dark.downloading.accent);
      expect(
        find.descendant(
          of: _card('Arriving Film'),
          matching: find.byIcon(Icons.download),
        ),
        findsOneWidget,
      );
      await _finish(tester, home);
    });

    testWidgets('the ring is also on a Home with nothing else on it', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seeded: false,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      expect(find.text(_heading), findsOneWidget);
      expect(find.byType(QuietHome), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('two episodes of one series are one poster named for the '
        'series', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _episode(home, 1, 'Long Show', 1),
          _episode(home, 2, 'Long Show', 2),
          _episode(home, 3, 'Long Show', 3),
        ],
      );

      expect(_titles(tester), ['Long Show']);
      await _finish(tester, home);
    });

    testWidgets('two downloads of one series show the one that is ready '
        'first', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _episode(
            home,
            1,
            'Long Show',
            1,
            eta: const Duration(hours: 3),
            progress: 0.1,
            downloadId: 'slow',
          ),
          _episode(
            home,
            2,
            'Long Show',
            2,
            eta: const Duration(minutes: 4),
            progress: 0.8,
            downloadId: 'fast',
          ),
        ],
      );

      expect(_titles(tester), ['Long Show']);
      expect(_reason(tester, 'Long Show'), 'Ready in 4 min');
      final ring = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: _card('Long Show'),
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(ring.value, 0.8);
      await _finish(tester, home);
    });

    testWidgets('the same series on two services is two posters', (
      tester,
    ) async {
      final home = await _open(
        tester,
        queue: (home) => [_episode(home, 1, 'Long Show', 1)],
      );
      home.server('Shows').queue.items = [
        entry(
          9,
          'Long.Show.S01E01',
          itemRef: _ref(home, MediaKind.episode, 1009, 'Shows'),
          parent: _ref(home, MediaKind.series, 50, 'Shows'),
          episode: const QueueEpisode(seasonNumber: 1, episodeNumber: 1),
          details: const QueueDetails(seriesTitle: 'Long Show'),
        ),
      ];
      await _poll(tester);

      expect(_titles(tester), ['Long Show', 'Long Show']);
      await _finish(tester, home);
    });

    testWidgets('stuck, failed, paused and finished entries stay off Home', (
      tester,
    ) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _film(home, 1, 'Good Film'),
          _film(
            home,
            2,
            'Stuck Film',
            severity: QueueSeverity.warning,
            messages: ['Stalled'],
          ),
          _film(home, 3, 'Failed Film', status: QueueStatus.failed),
          _film(home, 4, 'Failed Tracked', tracked: TrackedState.failed),
          _film(home, 5, 'Paused Film', status: QueueStatus.paused),
          _film(home, 6, 'Queued Film', status: QueueStatus.queued),
          _film(home, 7, 'Imported Film', tracked: TrackedState.imported),
          _film(home, 8, 'Blocked Film', tracked: TrackedState.importBlocked),
          _film(home, 9, 'Importing Film', tracked: TrackedState.importing),
          _film(home, 10, 'Done Film', progress: 1),
          _film(
            home,
            11,
            'No Client Film',
            status: QueueStatus.downloadClientUnavailable,
            downloadId: null,
          ),
          _film(home, 12, 'Unlinked Film', withRef: false),
        ],
      );

      expect(_titles(tester), ['Good Film']);
      expect(find.textContaining('Stalled'), findsNothing);
      expect(find.textContaining('Needs a look'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('an entry that cannot be named in plain words is left to '
        'Activity', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _film(home, 1, 'Good Film'),
          entry(
            2,
            'Release.Name.Only.1080p',
            itemRef: _ref(home, MediaKind.episode, 20),
            parent: _ref(home, MediaKind.series, 51),
            episode: const QueueEpisode(seasonNumber: 1, episodeNumber: 1),
          ),
          entry(
            3,
            'Release.Without.Series.1080p',
            itemRef: _ref(home, MediaKind.episode, 21),
            episode: const QueueEpisode(seasonNumber: 1, episodeNumber: 1),
            details: const QueueDetails(seriesTitle: 'Orphan'),
          ),
          entry(
            4,
            'Album Release',
            itemRef: _ref(home, MediaKind.album, 22),
            album: const QueueAlbum(title: 'An Album'),
          ),
        ],
      );

      expect(_titles(tester), ['Good Film']);
      await _finish(tester, home);
    });

    testWidgets('the soonest to be ready comes first and waiting comes '
        'last', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _film(home, 1, 'Waits', status: QueueStatus.delayed, eta: null),
          _film(home, 2, 'Two Hours', eta: const Duration(hours: 2)),
          _film(home, 3, 'No Time', eta: null),
          _film(home, 4, 'Five Minutes', eta: const Duration(minutes: 5)),
          _film(home, 5, 'Also Five', eta: const Duration(minutes: 5)),
          _film(home, 6, 'Zero', eta: Duration.zero),
        ],
      );

      expect(_titles(tester), [
        'Zero',
        'Five Minutes',
        'Also Five',
        'Two Hours',
        'No Time',
        'Waits',
      ]);
      await _finish(tester, home);
    });

    testWidgets('the rail shows at most 20 titles', (tester) async {
      final home = await _open(
        tester,
        size: const Size(400, 3600),
        queue: (home) => [
          for (var i = 1; i <= 25; i++)
            _film(home, i, 'Film $i', eta: Duration(minutes: i)),
        ],
      );

      final label = find.bySemanticsLabel(RegExp('^$_heading, 20 titles\$'));
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(label, findsOneWidget);
      semantics.dispose();
      final shown = _titles(tester);
      expect(shown, hasLength(20));
      expect(shown.first, 'Film 1');
      expect(shown.last, 'Film 20');
      await _finish(tester, home);
    });

    testWidgets('waiting for a release says so and shows an empty ring', (
      tester,
    ) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _film(
            home,
            1,
            'Waits',
            status: QueueStatus.delayed,
            eta: null,
            progress: 0,
          ),
        ],
      );

      expect(_reason(tester, 'Waits'), 'Waiting for a release');
      await _finish(tester, home);
    });

    testWidgets('the time is worded like Activity', (tester) async {
      final home = await _open(
        tester,
        size: const Size(2400, 3600),
        queue: (home) => [
          _film(home, 1, 'Seconds', eta: const Duration(seconds: 59)),
          _film(home, 2, 'One', eta: const Duration(minutes: 1)),
          _film(home, 3, 'Hour Less', eta: const Duration(minutes: 59)),
          _film(home, 4, 'Hour', eta: const Duration(minutes: 60)),
          _film(
            home,
            5,
            'Day Less',
            eta: const Duration(hours: 23, minutes: 59),
          ),
          _film(home, 6, 'Day', eta: const Duration(hours: 24)),
          _film(home, 7, 'None', eta: null),
        ],
      );

      expect(_reason(tester, 'Seconds'), 'Ready in under 1 min');
      expect(_reason(tester, 'One'), 'Ready in 1 min');
      expect(_reason(tester, 'Hour Less'), 'Ready in 59 min');
      expect(_reason(tester, 'Hour'), 'Ready in 1 h 0 min');
      expect(_reason(tester, 'Day Less'), 'Ready in 23 h 59 min');
      expect(_reason(tester, 'Day'), 'Ready in 1 d 0 h');
      expect(_reason(tester, 'None'), 'Downloading');
      await _finish(tester, home);
    });

    testWidgets('a tap opens the title page', (tester) async {
      final opened = <ItemRef>[];
      final home = await _open(
        tester,
        opened: opened,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      await tester.tap(_card('Arriving Film'));
      await tester.pumpAndSettle();

      expect(location(tester), '/instances/${home.ids['Films']}/item');
      expect(opened, [
        ItemRef(
          instanceId: home.ids['Films']!,
          kind: MediaKind.movie,
          remoteId: 7,
        ),
      ]);
      await _finish(tester, home);
    });

    testWidgets('a film and a series poster carry the title page tag and '
        'fly only after a tap', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _film(home, 7, 'Arriving Film'),
          _episode(home, 1, 'Long Show', 1, seriesId: 50),
        ],
      );

      expect(tester.widget<PosterCard>(_card('Arriving Film')).heroTag, (
        'title-poster',
        _ref(home, MediaKind.movie, 7),
      ));
      expect(tester.widget<PosterCard>(_card('Long Show')).heroTag, (
        'title-poster',
        _ref(home, MediaKind.series, 50),
      ));
      expect(find.byType(Hero), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a series poster opens the series', (tester) async {
      final opened = <ItemRef>[];
      final home = await _open(
        tester,
        opened: opened,
        queue: (home) => [_episode(home, 1, 'Long Show', 1, seriesId: 50)],
      );

      await tester.tap(_card('Long Show'));
      await tester.pumpAndSettle();

      expect(location(tester), '/instances/${home.ids['Films']}/item');
      expect(opened, [
        ItemRef(
          instanceId: home.ids['Films']!,
          kind: MediaKind.series,
          remoteId: 50,
        ),
      ]);
      await _finish(tester, home);
    });

    testWidgets('without a library to open the poster opens its entry in '
        'Activity', (tester) async {
      final home = await _open(
        tester,
        offers: {
          CapabilityKind.calendar,
          CapabilityKind.health,
          CapabilityKind.queue,
        },
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      await tester.tap(_card('Arriving Film'));
      await tester.pumpAndSettle();

      expect(location(tester), '/instances/${home.ids['Films']}/queue/7');
      await _finish(tester, home);
    });

    testWidgets('a poster opens the entry that is in the queue now', (
      tester,
    ) async {
      final home = await _open(
        tester,
        offers: {
          CapabilityKind.calendar,
          CapabilityKind.health,
          CapabilityKind.queue,
        },
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );
      home.server('Films').queue.items = [
        entry(
          8,
          'Arriving.Film.again',
          eta: const Duration(minutes: 20),
          itemRef: _ref(home, MediaKind.movie, 7),
          movie: const QueueMovie(title: 'Arriving Film'),
        ),
      ];
      await _poll(tester);

      await tester.tap(_card('Arriving Film'));
      await tester.pumpAndSettle();

      expect(location(tester), '/instances/${home.ids['Films']}/queue/8');
      await _finish(tester, home);
    });

    testWidgets('See all opens Activity', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      final seeAll = find.descendant(
        of: find
            .ancestor(
              of: find.text(_heading),
              matching: find.byType(PosterRail),
            )
            .first,
        matching: find.widgetWithText(TextButton, 'See all'),
      );
      expect(seeAll, findsOneWidget);
      expect(tester.getSize(seeAll).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(seeAll).width, greaterThanOrEqualTo(48));
      await tester.tap(seeAll);
      await tester.pumpAndSettle();

      expect(location(tester), startsWith('/activity'));
      await _finish(tester, home);
    });

    testWidgets('a poster is a tap target of at least 48 dp', (tester) async {
      final opened = <ItemRef>[];
      final home = await _open(
        tester,
        opened: opened,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      final size = tester.getSize(_card('Arriving Film'));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      final ink = find.descendant(
        of: _card('Arriving Film'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(ink).shortestSide, greaterThanOrEqualTo(48));
      final corner = tester.getRect(_card('Arriving Film')).bottomRight;
      await tester.tapAt(corner - const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(opened, hasLength(1));
      await _finish(tester, home);
    });
  });

  group('quiet', () {
    testWidgets('an empty queue shows no rail and leaves no gap', (
      tester,
    ) async {
      final home = await _open(tester, queue: (_) => []);

      expect(find.text(_heading), findsNothing);
      expect(find.byType(PosterCard), findsWidgets);
      expect(_cards(), findsNothing);
      expect(tester.getSize(find.byType(ComingRail)).height, 0);
      await _finish(tester, home);
    });

    testWidgets('a queue with nothing arriving shows no rail', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _film(
            home,
            1,
            'Stuck',
            severity: QueueSeverity.error,
            messages: ['No files found'],
          ),
          _film(home, 2, 'Paused', status: QueueStatus.paused),
        ],
      );

      expect(find.text(_heading), findsNothing);
      expect(tester.getSize(find.byType(ComingRail)).height, 0);
      await _finish(tester, home);
    });

    testWidgets('a queue that has not answered yet shows nothing', (
      tester,
    ) async {
      final gate = Completer<void>();
      final home = await _open(
        tester,
        gate: gate,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      expect(find.text(_heading), findsNothing);
      expect(tester.getSize(find.byType(ComingRail)).height, 0);
      gate.complete();
      await _poll(tester);
      expect(find.text(_heading), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('a queue that fails shows nothing and says nothing', (
      tester,
    ) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );
      home.server('Films').queue.failure = const Unreachable();
      await _poll(tester);
      await _poll(tester);

      expect(find.text(_heading), findsNothing);
      expect(tester.getSize(find.byType(ComingRail)).height, 0);
      expect(find.textContaining('reach'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a queue that fails from the start shows nothing', (
      tester,
    ) async {
      late HomeHarness opened;
      final home = await _open(
        tester,
        queue: (home) {
          opened = home;
          home.server('Films').queue.failure = const ServerError(
            statusCode: 500,
          );
          return [_film(home, 7, 'Arriving Film')];
        },
      );

      expect(identical(opened, home), isTrue);
      expect(find.text(_heading), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('the rail appears within one poll of a download starting and '
        'goes when it ends', (tester) async {
      final home = await _open(tester, queue: (_) => []);
      expect(find.text(_heading), findsNothing);

      home.server('Films').queue.items = [_film(home, 7, 'Arriving Film')];
      await _poll(tester);
      expect(find.text(_heading), findsOneWidget);
      expect(_titles(tester), ['Arriving Film']);

      home.server('Films').queue.items = [];
      await _poll(tester);
      expect(find.text(_heading), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('an unchanged queue does not rebuild the rail and a change '
        'does', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );
      final queue = home.server('Films').queue;
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ComingRail)),
      );
      var rebuilds = 0;
      container.listen(comingProvider, (_, _) => rebuilds++);

      final reads = queue.reads;
      await _poll(tester);
      queue.items = [_film(home, 7, 'Arriving Film')];
      await _poll(tester);
      expect(queue.reads, greaterThan(reads + 1));
      expect(rebuilds, 0);

      queue.items = [_film(home, 7, 'Arriving Film', progress: 0.6)];
      await _poll(tester);
      expect(rebuilds, 1);

      queue.items = [
        _film(
          home,
          7,
          'Arriving Film',
          progress: 0.6,
          eta: const Duration(minutes: 3),
        ),
      ];
      await _poll(tester);
      expect(rebuilds, 2);

      queue.items = [
        _film(
          home,
          7,
          'Arriving Film Again',
          progress: 0.6,
          eta: const Duration(minutes: 3),
        ),
      ];
      await _poll(tester);
      expect(rebuilds, 3);

      queue.items = [
        _film(
          home,
          7,
          'Arriving Film Again',
          progress: 0.6,
          eta: const Duration(minutes: 3),
          images: _poster('other'),
        ),
      ];
      await _poll(tester);
      expect(rebuilds, 4);

      queue.items = [
        _film(
          home,
          7,
          'Arriving Film Again',
          progress: 0.6,
          eta: const Duration(minutes: 3),
          images: _poster('other'),
        ),
      ];
      await _poll(tester);
      expect(rebuilds, 4);
      await _finish(tester, home);
    });

    testWidgets('the poster follows the poll of Activity and adds no poll of '
        'its own', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );
      final queue = home.server('Films').queue;
      final before = queue.reads;
      expect(before, greaterThan(0));

      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 100));
      expect(queue.reads, before + 1);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 100));
      expect(queue.reads, before + 2);

      queue.items = [_film(home, 7, 'Arriving Film', progress: 0.9)];
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 100));
      final ring = tester.widget<CircularProgressIndicator>(
        find.descendant(
          of: _card('Arriving Film'),
          matching: find.byType(CircularProgressIndicator),
        ),
      );
      expect(ring.value, 0.9);
      expect(queue.reads, before + 3);
      await _finish(tester, home);
    });

    testWidgets('the time follows the poll when only the time moves', (
      tester,
    ) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );
      expect(_reason(tester, 'Arriving Film'), 'Ready in 20 min');

      home.server('Films').queue.items = [
        _film(home, 7, 'Arriving Film', eta: const Duration(minutes: 9)),
      ];
      await _poll(tester);

      expect(_reason(tester, 'Arriving Film'), 'Ready in 9 min');
      await _finish(tester, home);
    });

    testWidgets('a renamed title shows on the next poll', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      home.server('Films').queue.items = [
        entry(
          7,
          'Renamed.Film',
          eta: const Duration(minutes: 20),
          itemRef: _ref(home, MediaKind.movie, 7),
          movie: const QueueMovie(title: 'Renamed Film'),
        ),
      ];
      await _poll(tester);

      expect(_titles(tester), ['Renamed Film']);
      expect(_card('Renamed Film'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('a new target opens on the next poll', (tester) async {
      final opened = <ItemRef>[];
      final home = await _open(
        tester,
        opened: opened,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      home.server('Films').queue.items = [
        entry(
          7,
          'Arriving.Film',
          eta: const Duration(minutes: 20),
          itemRef: _ref(home, MediaKind.movie, 9),
          movie: const QueueMovie(title: 'Arriving Film'),
        ),
      ];
      await _poll(tester);

      await tester.tap(_card('Arriving Film'));
      await tester.pumpAndSettle();
      expect(opened.single.remoteId, 9);
      await _finish(tester, home);
    });

    testWidgets('a release that is grabbed stops waiting on the next poll', (
      tester,
    ) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _film(
            home,
            7,
            'Arriving Film',
            status: QueueStatus.delayed,
            eta: null,
            progress: 0,
          ),
        ],
      );
      expect(_reason(tester, 'Arriving Film'), 'Waiting for a release');

      home.server('Films').queue.items = [
        _film(
          home,
          7,
          'Arriving Film',
          eta: null,
          progress: 0,
          downloadId: null,
        ),
      ];
      await _poll(tester);

      expect(_reason(tester, 'Arriving Film'), 'Downloading');
      await _finish(tester, home);
    });

    testWidgets('pulling down on Home reads the queue again', (tester) async {
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );
      final queue = home.server('Films').queue;
      final before = queue.reads;

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(queue.reads, greaterThan(before));
      await _finish(tester, home);
    });
  });

  group('ring', () {
    testWidgets('is clamped from 0 to 1', (tester) async {
      for (final (given, shown) in [
        (-1.0, 0.0),
        (0.0, 0.0),
        (0.4, 0.4),
        (1.0, 1.0),
        (3.0, 1.0),
        (double.nan, 0.0),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: ComingRing(progress: given)),
          ),
        );
        final ring = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(ring.value, shown, reason: '$given');
      }
    });

    testWidgets('does not move, with or without reduced motion', (
      tester,
    ) async {
      for (final reduced in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: const Scaffold(body: ComingRing(progress: 0.5)),
            ),
          ),
        );
        expect(tester.hasRunningAnimations, isFalse);
        await tester.pump(const Duration(seconds: 2));
        expect(tester.hasRunningAnimations, isFalse);
      }
    });

    testWidgets('is hidden from a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ComingRing(progress: 0.5))),
      );
      final heard = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          '${node.label}|${node.value}',
      ];
      expect(heard.where((said) => said != '|'), isEmpty);
      semantics.dispose();
    });
  });

  for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
    final margin = width < 600
        ? 16.0
        : width <= 840 + 48
        ? 24.0
        : (width - 840) / 2;
    for (final rtl in [false, true]) {
      testWidgets('the rail heading and first poster start at the page edge, '
          '${width.round()} dp ${rtl ? 'right to left' : 'left to right'}', (
        tester,
      ) async {
        final home = await HomeHarness.start(
          tester,
          now: noon,
          size: Size(width, 3600),
          offers: _offers,
        );
        home.server('Films').queue.items = [_film(home, 7, 'Arriving Film')];
        await home.pump(tester, rtl: rtl);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 100));

        final view = tester.getRect(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        final heading = tester.getRect(find.text(_heading));
        final card = tester.getRect(_card('Arriving Film'));
        if (rtl) {
          expect(view.right - heading.right, margin);
          expect(view.right - card.right, margin);
        } else {
          expect(heading.left - view.left, margin);
          expect(card.left - view.left, margin);
        }
        await _finish(tester, home);
      });
    }
  }

  group('waiting', () {
    for (final status in [QueueStatus.delayed, QueueStatus.fallback]) {
      testWidgets('${status.name} says Waiting for a release and sits last', (
        tester,
      ) async {
        final home = await _open(
          tester,
          queue: (home) => [
            _film(
              home,
              1,
              'Waits',
              status: status,
              eta: null,
              progress: 0,
              downloadId: null,
            ),
            _film(home, 2, 'Going', eta: const Duration(hours: 5)),
          ],
        );

        expect(_titles(tester), ['Going', 'Waits']);
        expect(_reason(tester, 'Waits'), 'Waiting for a release');
        await _finish(tester, home);
      });
    }

    testWidgets('a delayed release with a time says when it is grabbed', (
      tester,
    ) async {
      final home = await _open(
        tester,
        queue: (home) => [
          _film(
            home,
            1,
            'Waits',
            status: QueueStatus.delayed,
            eta: const Duration(minutes: 7),
            progress: 0,
          ),
        ],
      );

      expect(
        _reason(tester, 'Waits'),
        'Waiting for a release, grabbed in 7 min',
      );
      await _finish(tester, home);
    });
  });

  group('artwork', () {
    testWidgets('asks for the poster and loads it', (tester) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        spy: spy,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      expect(spy.asked, contains(Uri.parse('https://images.invalid/m7.jpg')));
      await _finish(tester, home);
    });

    testWidgets('a series poster comes from the series', (tester) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        spy: spy,
        queue: (home) => [_episode(home, 1, 'Long Show', 1)],
      );

      expect(spy.asked, contains(Uri.parse('https://images.invalid/s50.jpg')));
      await _finish(tester, home);
    });

    testWidgets('off asks for nothing, makes no request and shows a '
        'typographic tile', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        spy: spy,
        queue: (home) => [
          _film(home, 7, 'Arriving Film'),
          _episode(home, 1, 'Long Show', 1),
        ],
      );

      expect(_titles(tester), hasLength(2));
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      final images = find.descendant(
        of: find.byType(ComingRail),
        matching: find.byWidgetPredicate((widget) {
          if (widget is Image || widget is FadeInImage) return true;
          if (widget is DecoratedBox) {
            return widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).image != null;
          }
          return false;
        }, skipOffstage: false),
      );
      for (final element in images.evaluate()) {
        final widget = element.widget;
        if (widget is Image) {
          var provider = widget.image;
          while (provider is ResizeImage) {
            provider = provider.imageProvider;
          }
          expect(provider, isA<AssetImage>());
        } else {
          fail('a picture other than a bundled asset: $widget');
        }
      }
      expect(
        find.descendant(
          of: find.byType(ComingRail),
          matching: find.text('Arriving Film'),
        ),
        findsWidgets,
      );
      await _finish(tester, home);
    });
  });

  group('reading', () {
    testWidgets('a screen reader hears the title, how far, when and the '
        'place, in the order of the rail', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        queue: (home) => [
          _film(home, 1, 'Later Film', eta: const Duration(hours: 1)),
          _film(home, 2, 'Sooner Film', eta: const Duration(minutes: 3)),
          _film(
            home,
            3,
            'Waiting Film',
            status: QueueStatus.delayed,
            eta: null,
            progress: 0,
          ),
        ],
      );

      final sooner = find.bySemanticsLabel(
        RegExp(r'^Sooner Film, 50 percent, Ready in 3 min, 1 of 3$'),
      );
      final later = find.bySemanticsLabel(
        RegExp(r'^Later Film, 50 percent, Ready in 1 h 0 min, 2 of 3$'),
      );
      final waiting = find.bySemanticsLabel(
        RegExp(r'^Waiting Film, Waiting for a release, 3 of 3$'),
      );
      expect(sooner, findsOneWidget);
      expect(later, findsOneWidget);
      expect(waiting, findsOneWidget);
      expect(
        tester.getTopLeft(sooner).dx,
        lessThan(tester.getTopLeft(later).dx),
      );
      expect(
        tester.getTopLeft(later).dx,
        lessThan(tester.getTopLeft(waiting).dx),
      );
      expect(
        find.bySemanticsLabel(RegExp('^$_heading, 3 titles\$')),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text(_heading)),
        isSemantics(label: _heading, isHeader: true),
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('the ring says nothing that the label does not, and colour '
        'is not alone', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        queue: (home) => [_film(home, 7, 'Arriving Film')],
      );

      expectColourNotAlone(tester);
      semantics.dispose();
      await _finish(tester, home);
    });
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('fits 320 dp from 100% to 300% text and is accessible, '
        '$name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 3600),
        trueBlack: black,
        queue: (home) => [
          _film(
            home,
            1,
            'A Very Long Title That Must Wrap Over All Of Its Lines',
            eta: const Duration(hours: 23, minutes: 59),
          ),
          _film(home, 2, 'Short', eta: const Duration(minutes: 20)),
        ],
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        await home.pump(tester, textScale: scale, trueBlack: black);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull, reason: '$scale');
        final reasons = find.descendant(
          of: _card('Short'),
          matching: find.textContaining('Ready in'),
        );
        expect(reasons, findsOneWidget);
        for (final element in reasons.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(
            paragraph.maxLines,
            (scale >= 2 ? 2 : 1) + 1,
            reason: 'the line may use the room the rail keeps for it',
          );
        }
        final title = find.descendant(
          of: _card('Short'),
          matching: find.text('Short'),
        );
        expect(title, findsWidgets);
        for (final element in title.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(paragraph.didExceedMaxLines, isFalse, reason: '$scale');
        }
        if (scale > 1.25) continue;
        expectTextFits(find.textContaining('A Very Long', skipOffstage: false));
        expectTextFits(find.text(_heading));
        expectTextFits(reasons);
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }
}
