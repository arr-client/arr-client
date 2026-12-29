import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/lidarr_actions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

class _Server extends FakeLidarr {
  final files = Completer<void>();
  var holdFiles = false;
  var failFiles = false;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method == HttpMethod.get &&
        request.path.endsWith('/trackfile')) {
      if (holdFiles) await files.future;
      if (failFiles) return FakeLidarr.body('', status: 500);
    }
    return super.send(request);
  }
}

const _line = '3 of 3 files below the quality cutoff';

void main() {
  late _Server server;
  late Screens screens;

  setUp(() {
    server = named(_Server()) as _Server;
    screens = Screens(server: server);
  });

  Future<void> open(WidgetTester tester, {double textScale = 1}) =>
      screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
        textScale: textScale,
      );

  void size(WidgetTester tester, [Size size = const Size(400, 6000)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Finder button() => find.widgetWithText(TextButton, 'Search for upgrades');

  void flag(int below) {
    for (final (index, file) in server.trackFiles.indexed) {
      file['qualityCutoffNotMet'] = index < below;
    }
  }

  List<Map<String, Object?>> album1() => [
    for (final file in server.trackFiles)
      if (file['albumId'] == 1) file,
  ];

  testWidgets('says how many files are below the cutoff, in orange with an '
      'icon, and keeps the state', (tester) async {
    size(tester);
    final handle = tester.ensureSemantics();
    await open(tester);

    final flagged = album1().where((f) => f['qualityCutoffNotMet'] == true);
    expect(flagged, hasLength(3));
    expect(find.text(_line), findsOneWidget);
    expect(find.byIcon(Icons.arrow_circle_up), findsOneWidget);
    expect(find.bySemanticsLabel(_line), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Search for upgrades, ${byId(server.artists, 1)['artistName']} - First',
      ),
      findsOneWidget,
    );
    final tone = ItemState.needsAttention.tone(
      tester.element(find.text(_line)),
    );
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(of: find.text(_line), matching: find.byType(DecoratedBox))
          .first,
    );
    expect((box.decoration as BoxDecoration).color, tone.container);
    handle.dispose();
  });

  testWidgets('says nothing when no file is below the cutoff', (tester) async {
    size(tester);
    flag(0);
    await open(tester);

    expect(find.textContaining('below the quality cutoff'), findsNothing);
    expect(button(), findsNothing);
  });

  testWidgets('counts only the files below, of those on disk', (tester) async {
    size(tester);
    flag(1);
    await open(tester);

    expect(
      find.text('1 of ${album1().length} files below the quality cutoff'),
      findsOneWidget,
    );
  });

  testWidgets('says nothing while the files are not read', (tester) async {
    size(tester);
    server.holdFiles = true;
    await screens.open(
      tester,
      screens.harness.library.detailRoute(albumRef(1)),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('below the quality cutoff'), findsNothing);
    expect(button(), findsNothing);
    server.files.complete();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text(_line), findsOneWidget);
  });

  testWidgets('says nothing when the files could not be read', (tester) async {
    size(tester);
    server.failFiles = true;
    await open(tester);

    expect(find.textContaining('below the quality cutoff'), findsNothing);
    expect(button(), findsNothing);
    expect(find.textContaining('at cutoff'), findsNothing);
  });

  testWidgets('the button starts the album search, once, and waits for it', (
    tester,
  ) async {
    size(tester);
    await open(tester);

    await tester.tap(button());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(server.writes, hasLength(1));
    expect(sentBody(server.writes.single), {
      'name': 'AlbumSearch',
      'albumIds': [1],
    });
    expect(server.writes.single.path, 'api/v1/command');
  });

  testWidgets('the button is off while the page is offline', (tester) async {
    size(tester);
    await open(tester);
    await screens.back(tester);
    server.goOffline();
    await open(tester);

    expect(tester.widget<TextButton>(button()).onPressed, isNull);
    expect(server.writes, isEmpty);
  });

  testWidgets('the album page lists its tracks lazily with the line shown', (
    tester,
  ) async {
    size(tester, const Size(400, 600));
    for (var id = 100; id < 130; id++) {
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

    final last = find.textContaining('Extra 129', skipOffstage: false);
    final line = find.byType(AlbumUpgradeLine, skipOffstage: false);
    expect(last, findsNothing);
    expect(line, findsNothing);
    for (var i = 0; i < 60 && line.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
      await tester.pumpAndSettle();
    }
    expect(last, findsOneWidget);
    expect(line, findsOneWidget);
  });

  for (final trueBlack in [false, true]) {
    testWidgets('the line is accessible at 320 dp and twice the text'
        '${trueBlack ? ', in true black' : ''}', (tester) async {
      size(tester, const Size(narrowWidth, 640));
      final handle = tester.ensureSemantics();
      if (trueBlack) {
        screens
          ..theme = ArrTheme.dark(trueBlack: true)
          ..darkTheme = ArrTheme.dark(trueBlack: true);
      }
      await open(tester, textScale: largestTextScale);

      await expectAccessibleThroughout(
        tester,
        scrollable: find.byType(Scrollable).first,
        bothThemes: !trueBlack,
      );
      await scrollTo(tester, find.text(_line));
      expect(find.text(_line), findsOneWidget);
      handle.dispose();
    });
  }

  for (var step = 0; step <= 8; step++) {
    final scale = 1 + step * 0.25;
    testWidgets('the line wraps and its button is 48 dp at ${scale}x text', (
      tester,
    ) async {
      size(tester, const Size(narrowWidth, 640));
      await open(tester, textScale: scale);

      await scrollTo(tester, find.text(_line));
      expect(
        tester.getSize(find.text(_line)).width,
        lessThanOrEqualTo(narrowWidth),
      );
      await scrollTo(tester, button());
      expect(tester.takeException(), isNull);
      expect(tester.getSize(button()).height, greaterThanOrEqualTo(48));
    });
  }

  testWidgets('the line is accessible at 300% text', (tester) async {
    size(tester, const Size(narrowWidth, 640));
    final handle = tester.ensureSemantics();
    await open(tester, textScale: 3);

    await expectAccessibleThroughout(
      tester,
      scrollable: find.byType(Scrollable).first,
      pages: 120,
    );
    handle.dispose();
  });
}
