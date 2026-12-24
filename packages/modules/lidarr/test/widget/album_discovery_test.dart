import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/album_header.dart';
import 'package:lidarr/src/screens/album_track_row.dart';
import 'package:lidarr/src/screens/detail_parts.dart';
import 'package:lidarr/src/screens/track_file_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

class _Pictures implements ArtworkLoader {
  _Pictures({required this.allowed});

  final bool allowed;

  final asked = <MediaImage>[];

  final given = <String>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    if (!allowed) return null;
    final name = 'picture:${image.instancePath}';
    given.add(name);
    return AssetImage(name);
  }
}

class _Held extends FakeLidarr {
  final gate = Completer<void>();

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method == HttpMethod.get && request.path == 'api/v1/track') {
      await gate.future;
    }
    return super.send(request);
  }
}

void _screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder get _rows => find.byType(AlbumTrackRow);

Finder get _action => find.widgetWithText(FilledButton, 'Search for it');

void main() {
  late FakeLidarr server;
  late Screens screens;

  setUp(() {
    server = named();
    screens = Screens(server: server);
  });

  Future<void> open(WidgetTester tester, {double textScale = 1}) =>
      screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
        textScale: textScale,
      );

  void missing() {
    keepQueue(server, const {});
    final statistics =
        byId(server.albums, 1)['statistics']! as Map<String, Object?>;
    statistics['trackFileCount'] = 0;
  }

  void downloaded() {
    keepQueue(server, const {});
    final statistics =
        byId(server.albums, 1)['statistics']! as Map<String, Object?>;
    statistics['trackFileCount'] = statistics['trackCount'];
  }

  group('the first screen at 320 dp', () {
    testWidgets('has the cover, the title, the artist, the one action and '
        'the first track', (tester) async {
      _screen(tester, const Size(narrowWidth, 640));
      missing();
      await open(tester);

      final cover = find.byType(AlbumCover);
      final size = tester.getSize(find.byType(Artwork));
      expect(size.width, size.height);
      expect(size.width, closeTo(tester.getSize(cover).width * 0.6, 0.01));
      expect(tester.getTopLeft(cover).dy, lessThan(640));
      expect(find.text('First'), findsWidgets);
      expect(find.widgetWithText(InkWell, 'The Artist'), findsOneWidget);
      expect(_action, findsOneWidget);
      expect(tester.getBottomLeft(_action).dy, lessThanOrEqualTo(640));
      final first = _rows.first;
      expect(tester.getBottomLeft(first).dy, lessThanOrEqualTo(640));
      expect(tester.getBottomLeft(_rows.at(1)).dy, lessThanOrEqualTo(640));
      expect(find.text('1. Song 1'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('1. Song 1')).dy,
        greaterThan(tester.getBottomLeft(_action).dy),
      );
    });

    testWidgets('has a cover of 60% of the width and never over 320 dp', (
      tester,
    ) async {
      _screen(tester, const Size(1000, 1400));
      await open(tester);

      final size = tester.getSize(find.byType(Artwork));
      expect(size, const Size(320, 320));

      _screen(tester, const Size(500, 1400));
      await tester.pumpAndSettle();
      final narrow = tester.getSize(find.byType(Artwork));
      expect(narrow.width, narrow.height);
      expect(narrow.width, lessThan(320));
      expect(
        narrow.width,
        closeTo(tester.getSize(find.byType(AlbumCover)).width * 0.6, 0.01),
      );
    });
  });

  group('the one action', () {
    testWidgets('is Search for it for an album that is missing, in red, and '
        'sends the existing album search once', (tester) async {
      _screen(tester, const Size(400, 1400));
      missing();
      await open(tester);

      expect(find.text('Missing'), findsOneWidget);
      expect(find.byIcon(ItemState.missing.stateIcon), findsWidgets);
      expect(
        find.widgetWithText(FilledButton, 'Search for it'),
        findsOneWidget,
      );

      await tester.tap(_action);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(server.writes, hasLength(1));
      expect(sentBody(server.writes.single), {
        'name': 'AlbumSearch',
        'albumIds': [1],
      });
      expect(server.writes.single.path, 'api/v1/command');
    });

    testWidgets('is a quiet Downloading line, not a button, while it '
        'downloads', (tester) async {
      _screen(tester, const Size(400, 1400));
      server.queue.forEach(makeHealthy);
      await open(tester);

      expect(find.text('Downloading'), findsOneWidget);
      expect(find.byIcon(ItemState.downloading.stateIcon), findsWidgets);
      expect(_action, findsNothing);
      expect(
        find.ancestor(
          of: find.text('Downloading'),
          matching: find.byType(FilledButton),
        ),
        findsNothing,
      );
    });

    testWidgets('is Downloaded with the quality and a check, not a button, '
        'when it is on disk', (tester) async {
      _screen(tester, const Size(400, 1400));
      downloaded();
      await open(tester);

      expect(find.text('Downloaded, MP3-320'), findsOneWidget);
      expect(find.byIcon(ItemState.downloaded.stateIcon), findsWidgets);
      expect(_action, findsNothing);
      expect(
        find.ancestor(
          of: find.text('Downloaded, MP3-320'),
          matching: find.byType(FilledButton),
        ),
        findsNothing,
      );
    });

    testWidgets('names no quality when the files do not share one', (
      tester,
    ) async {
      _screen(tester, const Size(400, 1400));
      downloaded();
      final files = server.trackFiles.where((file) => file['albumId'] == 1);
      files.last['quality'] = {
        'quality': {'id': 6, 'name': 'FLAC'},
      };
      await open(tester);

      expect(find.text('Downloaded'), findsOneWidget);
      expect(find.textContaining('Downloaded, '), findsNothing);
    });

    testWidgets('names no quality while the tracks are loading', (
      tester,
    ) async {
      _screen(tester, const Size(400, 1400));
      final held = named(_Held()) as _Held;
      server = held;
      screens = Screens(server: held);
      downloaded();
      await screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
        settle: false,
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Downloaded'), findsOneWidget);
      expect(find.textContaining('Downloaded, '), findsNothing);
      expect(find.byType(AlbumTrackRow), findsNothing);
      held.gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Downloaded, MP3-320'), findsOneWidget);
    });

    testWidgets('names no quality while the tracks failed to load', (
      tester,
    ) async {
      _screen(tester, const Size(400, 1400));
      downloaded();
      server.overrides['track'] = FakeLidarr.body('{}', status: 500);
      await open(tester);

      expect(find.text('Downloaded'), findsOneWidget);
      expect(find.textContaining('Downloaded, '), findsNothing);
      expect(find.text('Retry tracks'), findsOneWidget);
    });

    testWidgets('is Search for it with the Partly downloaded chip when only '
        'some tracks have files', (tester) async {
      _screen(tester, const Size(400, 1400));
      keepQueue(server, const {});
      await open(tester);

      expect(
        server.trackFiles.where((file) => file['albumId'] == 1).length,
        lessThan(server.tracks.where((t) => t['albumId'] == 1).length),
      );
      expect(find.text('Partly downloaded'), findsOneWidget);
      expect(_action, findsOneWidget);
      expect(find.textContaining('Downloaded'), findsNothing);
    });

    for (final day in ['2999-03-05T00:00:00Z', '2999-03-05T23:30:00Z']) {
      testWidgets('is the day it comes out as written, $day, in blue-grey '
          'with a clock, before its release', (tester) async {
        _screen(tester, const Size(400, 1400));
        missing();
        byId(server.albums, 1)['releaseDate'] = day;
        await open(tester);

        expect(find.text('Comes out Mar 5'), findsOneWidget);
        expect(find.byIcon(ItemState.unreleased.stateIcon), findsWidgets);
        expect(_action, findsNothing);
      });
    }

    testWidgets('leaves Search automatically below the tracks for every '
        'state, off on saved data', (tester) async {
      _screen(tester, const Size(400, 3000));
      final automatic = find.widgetWithText(
        FilledButton,
        'Search automatically',
      );
      for (final prepare in <void Function()>[
        downloaded,
        () => server.queue.forEach(makeHealthy),
        () {
          missing();
          byId(server.albums, 1)['releaseDate'] = '2999-03-05T00:00:00Z';
        },
        missing,
      ]) {
        server = named();
        screens = Screens(server: server);
        prepare();
        await open(tester);

        expect(automatic, findsOneWidget);
        expect(tester.widget<FilledButton>(automatic).onPressed, isNotNull);
        expect(
          tester.getTopLeft(automatic).dy,
          greaterThan(tester.getBottomLeft(_rows.last).dy),
        );
        await tester.tap(automatic);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(sentBody(server.writes.single), {
          'name': 'AlbumSearch',
          'albumIds': [1],
        });
      }

      server = named();
      screens = Screens(server: server);
      downloaded();
      await open(tester);
      await screens.back(tester);
      server.goOffline();
      await open(tester);
      expect(tester.widget<FilledButton>(automatic).onPressed, isNull);
    });

    testWidgets('is off while the page shows saved data', (tester) async {
      _screen(tester, const Size(400, 1400));
      missing();
      await open(tester);
      await screens.back(tester);
      server.goOffline();
      await open(tester);

      expect(find.textContaining('Saved data from'), findsOneWidget);
      expect(tester.widget<FilledButton>(_action).onPressed, isNull);
      expect(server.writes, isEmpty);
    });
  });

  group('the tracks', () {
    testWidgets('are a numbered list with the length and a state icon, with '
        'the state in words for a screen reader', (tester) async {
      _screen(tester, const Size(400, 1400));
      final handle = tester.ensureSemantics();
      keepQueue(server, const {});
      await open(tester);

      expect(find.text('1. Song 1'), findsOneWidget);
      expect(find.text('4:42'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^1\. Song 1, 4:42, Downloaded$')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^4\. Song 4, .*, Missing$')),
        findsOneWidget,
      );
      expect(find.byIcon(ItemState.downloaded.stateIcon), findsWidgets);
      expect(find.byIcon(ItemState.missing.stateIcon), findsWidgets);
      handle.dispose();
    });

    testWidgets('draw no file card until a row is opened, and a row with no '
        'file opens nothing', (tester) async {
      _screen(tester, const Size(400, 1400));
      await open(tester);

      expect(find.byType(TrackFileCard), findsNothing);
      expect(find.text('Change quality'), findsNothing);

      await tester.tap(find.text('1. Song 1'));
      await tester.pumpAndSettle();
      expect(find.byType(TrackFileCard), findsOneWidget);
      expect(find.text('Change quality'), findsOneWidget);

      await tester.tap(find.text('4. Song 4'));
      await tester.pumpAndSettle();
      expect(find.byType(TrackFileCard), findsOneWidget);

      await tester.tap(find.text('1. Song 1'));
      await tester.pumpAndSettle();
      expect(find.byType(TrackFileCard), findsNothing);
    });

    testWidgets('are built only near the screen', (tester) async {
      _screen(tester, const Size(narrowWidth, 640));
      for (var id = 100; id < 160; id++) {
        server.tracks.add({
          ...server.tracks.first,
          'id': id,
          'trackFileId': 0,
          'hasFile': false,
          'trackFile': null,
          'title': 'Extra $id',
          'trackNumber': '$id',
          'absoluteTrackNumber': id,
        });
      }
      await open(tester);

      final built = find.byType(AlbumTrackRow, skipOffstage: false);
      expect(built, findsWidgets);
      expect(built.evaluate().length, lessThan(20));
      expect(find.text('159. Extra 159', skipOffstage: false), findsNothing);
    });
  });

  group('the artwork', () {
    testWidgets('is the cover with a faint blurred copy behind it', (
      tester,
    ) async {
      _screen(tester, const Size(400, 1400));
      final pictures = _Pictures(allowed: true);
      screens = Screens(server: server, artwork: pictures);
      await open(tester);

      expect(find.byType(ImageFiltered), findsOneWidget);
      expect(pictures.given, isNotEmpty);
      expect(pictures.given.toSet().single, contains('album/1/'));
    });

    testWidgets('is the placeholder and no picture is requested when third '
        'party artwork is off', (tester) async {
      _screen(tester, const Size(400, 1400));
      final pictures = _Pictures(allowed: false);
      screens = Screens(server: server, artwork: pictures);
      await open(tester);

      expect(pictures.given, isEmpty);
      expect(find.byType(Image), findsNothing);
      expect(find.byType(ImageFiltered), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AlbumCover),
          matching: find.byIcon(Icons.album_outlined),
        ),
        findsOneWidget,
      );
    });
  });

  for (final trueBlack in [false, true]) {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('the album page is accessible at 320 dp and '
          '${(scale * 100).round()}% text'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        _screen(tester, const Size(narrowWidth, 640));
        final handle = tester.ensureSemantics();
        missing();
        if (trueBlack) {
          screens
            ..theme = ArrTheme.dark(trueBlack: true)
            ..darkTheme = ArrTheme.dark(trueBlack: true);
        }
        await open(tester, textScale: scale);

        expect(tester.takeException(), isNull);
        expect(_action, findsOneWidget);
        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          pages: 200,
        );
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }
  }

  testWidgets('a track title that cannot break still fits at 300% text', (
    tester,
  ) async {
    _screen(tester, const Size(narrowWidth, 640));
    byId(server.tracks, 1)['title'] =
        'An_extremely_long_track_title_without_any_spaces_at_all';
    await open(tester, textScale: 3);

    final text = find.textContaining('An_extremely_long');
    await tester.scrollUntilVisible(
      text,
      200,
      maxScrolls: 100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(text, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(text);
    expect(paragraph.size.width, lessThanOrEqualTo(narrowWidth));
    expect(tester.takeException(), isNull);
  });
}
