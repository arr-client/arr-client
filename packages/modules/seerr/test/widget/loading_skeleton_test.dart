import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/discover_grid.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _title = 'seerr/titles/movie/19';

Map<String, Object?> _results() => {
  'page': 1,
  'totalPages': 1,
  'results': [
    for (var id = 19; id < 25; id++)
      {
        'id': id,
        'mediaType': 'movie',
        'title': 'Film $id',
        'releaseDate': '1968-10-04',
      },
  ],
};

HeldServer _server() => HeldServer()
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_member')))
  ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/discover/trending', json(_results()))
  ..set('GET api/v1/movie/19', json({'id': 19, 'title': 'Metropolis'}));

Future<void> _open(
  WidgetTester tester,
  HeldServer server, {
  String at = 'seerr/discover',
  Size size = const Size(400, 800),
  double textScale = 1,
  DiscoverLayoutScope? layout,
}) async {
  try {
    await openSeerr(
      tester,
      server,
      at: at,
      size: size,
      textScale: textScale,
      layout: layout,
    );
  } on FlutterError {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('the title page', () {
    testWidgets('is a title skeleton while the title is read', (tester) async {
      final semantics = tester.ensureSemantics();
      final server = _server();
      final read = server.held['GET api/v1/movie/19'] = Completer<void>();

      await _open(tester, server, at: _title);

      expect(find.byType(TitleSkeleton), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(TitleHeader), findsNothing);
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Loading'))
            .hasFlag(SemanticsFlag.isLiveRegion),
        isTrue,
      );

      read.complete();
      await settle(tester);

      expect(find.byType(TitleSkeleton), findsNothing);
      expect(find.byType(TitleHeader), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a failed read shows the failure and Retry, no skeleton', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/movie/19', unsent(const Unreachable()));

      await _open(tester, server, at: _title);
      await settle(tester);

      expect(find.byType(TitleSkeleton), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
    });

    testWidgets('holds at 320 dp and 300% text', (tester) async {
      final server = _server();
      server.held['GET api/v1/movie/19'] = Completer<void>();

      await _open(
        tester,
        server,
        at: _title,
        size: const Size(320, 640),
        textScale: 3,
      );

      expect(find.byType(TitleSkeleton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the Discover grid', () {
    testWidgets('is a poster grid skeleton while the first page is read', (
      tester,
    ) async {
      final server = _server();
      final read = server.held['GET api/v1/discover/trending'] =
          Completer<void>();

      await _open(tester, server, layout: _Grid());

      expect(find.byType(PosterGridSkeleton), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      final skeleton = tester.widget<PosterGridSkeleton>(
        find.byType(PosterGridSkeleton),
      );

      read.complete();
      await settle(tester);

      expect(find.byType(PosterGridSkeleton), findsNothing);
      expect(find.text('Film 19'), findsWidgets);
      final real = tester.widget<DiscoverTile>(find.byType(DiscoverTile).first);
      expect(real.posterWidth, skeleton.posterWidth);
      final row = tester.getTopLeft(
        find.byType(DiscoverTile).at(skeleton.columns),
      );
      expect(row.dx, tester.getTopLeft(find.byType(DiscoverTile).first).dx);
      final top = tester.getTopLeft(find.byType(DiscoverTile).first).dy;
      expect(
        find
            .byType(DiscoverTile)
            .evaluate()
            .where(
              (tile) => tester.getTopLeft(find.byWidget(tile.widget)).dy == top,
            ),
        hasLength(skeleton.columns),
      );
      expect(
        row.dy - tester.getTopLeft(find.byType(DiscoverTile).first).dy,
        greaterThanOrEqualTo(skeleton.extent + skeleton.mainSpacing),
      );
    });

    testWidgets('a failed first page shows the failure, no skeleton', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/discover/trending', unsent(const Unreachable()));

      await _open(tester, server, layout: _Grid());
      await settle(tester);

      expect(find.byType(PosterGridSkeleton), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Retry'), findsOneWidget);
    });

    testWidgets('the list layout keeps the spinner', (tester) async {
      final server = _server();
      server.held['GET api/v1/discover/trending'] = Completer<void>();

      await _open(tester, server, layout: _List());

      expect(find.byType(PosterGridSkeleton), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
    });

    testWidgets('holds at 320 dp and 300% text', (tester) async {
      final server = _server();
      server.held['GET api/v1/discover/trending'] = Completer<void>();

      await _open(
        tester,
        server,
        size: const Size(320, 640),
        textScale: 3,
        layout: _Grid(),
      );

      expect(find.byType(PosterGridSkeleton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

class _Grid implements DiscoverLayoutScope {
  @override
  Future<LibraryLayout> read() async => LibraryLayout.grid;

  @override
  Future<void> save(LibraryLayout layout) async {}
}

class _List implements DiscoverLayoutScope {
  @override
  Future<LibraryLayout> read() async => LibraryLayout.list;

  @override
  Future<void> save(LibraryLayout layout) async {}
}
