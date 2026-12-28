library;

import 'dart:async';

import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/features/library/library_view_body.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import 'library_screen_test.dart' show addServer, movie, pumpSome, start;

Future<void> _openLibrary(WidgetTester tester, TestApp app) async {
  await app.pump(tester);
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Library'),
    ),
  );
  await pumpSome(tester);
}

Finder _spinner() => find.descendant(
  of: find.byType(LibraryViewBody),
  matching: find.byType(CircularProgressIndicator),
);

Iterable<SkeletonBlock> _posters(WidgetTester tester) => tester
    .widgetList<SkeletonBlock>(
      find.descendant(
        of: find.byType(PosterGridSkeleton),
        matching: find.byType(SkeletonBlock),
      ),
    )
    .where((block) => block.height == (block.width ?? 0) * PosterCard.aspect);

void main() {
  testWidgets('the library is a grid of poster tiles while it is read', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await start(tester);
    final slow = FakeLibrary(
      items: [for (var i = 0; i < 8; i++) movie(i == 0 ? 'Late' : 'Film $i')],
    )..gate = Completer();
    await addServer(app, 'Attic', slow);

    await _openLibrary(tester, app);

    expect(find.byType(PosterGridSkeleton), findsOneWidget);
    expect(_spinner(), findsNothing);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Loading'))
          .hasFlag(SemanticsFlag.isLiveRegion),
      isTrue,
    );
    final skeletonWidth = _posters(tester).first.width!;
    final posterFinder = find.byWidgetPredicate(
      (widget) =>
          widget is SkeletonBlock &&
          widget.width != null &&
          widget.height == widget.width! * PosterCard.aspect,
    );
    final skeletonTop = tester.getTopLeft(posterFinder.first).dy;
    final skeletonColumns = posterFinder
        .evaluate()
        .where(
          (poster) =>
              tester.getTopLeft(find.byWidget(poster.widget)).dy == skeletonTop,
        )
        .length;

    slow.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(PosterGridSkeleton), findsNothing);
    expect(find.text('Late'), findsOneWidget);
    final real = tester.widget<LibraryGridTile>(
      find.byType(LibraryGridTile).first,
    );
    expect(real.width, closeTo(skeletonWidth, 0.001));
    final realTop = tester.getTopLeft(find.byType(LibraryGridTile).first).dy;
    final realColumns = find
        .byType(LibraryGridTile)
        .evaluate()
        .where(
          (tile) => tester.getTopLeft(find.byWidget(tile.widget)).dy == realTop,
        )
        .length;
    expect(skeletonColumns, greaterThan(1));
    expect(skeletonColumns, realColumns);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('the skeleton is as tall per row as the real tile', (
    tester,
  ) async {
    final app = await start(tester);
    final slow = FakeLibrary(items: [movie('Late'), movie('Later')])
      ..gate = Completer();
    await addServer(app, 'Attic', slow);

    await _openLibrary(tester, app);
    final posters = find.byWidgetPredicate(
      (widget) =>
          widget is SkeletonBlock &&
          widget.width != null &&
          widget.height == widget.width! * PosterCard.aspect,
    );
    expect(tester.getTopLeft(posters.first).dx, screenMargin(400));
    final rows = <double>{
      for (var i = 0; i < posters.evaluate().length; i++)
        tester.getTopLeft(posters.at(i)).dy,
    }.toList()..sort();

    slow.gate!.complete();
    await tester.pumpAndSettle();
    final tile = tester.getSize(find.byType(LibraryGridTile).first);

    expect(rows.length, greaterThan(1));
    expect(rows[1] - rows[0], closeTo(tile.height + 16, 0.5));
    await app.stop(tester);
  });

  testWidgets('the chosen list layout loads as rows of the real height', (
    tester,
  ) async {
    final app = await start(tester);
    await app.services.preferences.saveView(
      await app.activeProfile,
      MediaKind.movie,
      const LibraryView(layout: LibraryLayout.list),
    );
    final slow = FakeLibrary(items: [movie('Late'), movie('Later')])
      ..gate = Completer();
    await addServer(app, 'Attic', slow);

    await _openLibrary(tester, app);

    expect(find.byType(PosterGridSkeleton), findsNothing);
    final list = tester.widget<PosterListSkeleton>(
      find.byType(PosterListSkeleton),
    );
    expect(list.posterWidth, LibraryListTile.posterWidth);
    final extent = list.itemExtent;

    slow.gate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(PosterListSkeleton), findsNothing);
    expect(
      tester.getSize(find.byType(LibraryListTile).first).height,
      closeTo(extent, 0.5),
    );
    await app.stop(tester);
  });

  testWidgets('a failed read shows the failure and Retry, no skeleton', (
    tester,
  ) async {
    final app = await start(tester);
    final broken = FakeLibrary(items: [movie('Hidden')])
      ..failure = const Unreachable();
    await addServer(app, 'Attic', broken);

    await _openLibrary(tester, app);
    await tester.pumpAndSettle();

    expect(find.byType(PosterGridSkeleton), findsNothing);
    expect(find.byType(SkeletonBlock), findsNothing);
    expect(find.textContaining('did not answer'), findsWidgets);
    expect(find.widgetWithText(FilledButton, 'Retry'), findsWidgets);
    await app.stop(tester);
  });

  testWidgets('saved data stays on screen while the server is asked', (
    tester,
  ) async {
    final app = await start(tester);
    final library = FakeLibrary(
      items: [movie('Fresh')],
      cached: Cached([
        movie('Saved'),
      ], fetchedAt: DateTime.now().subtract(const Duration(hours: 2))),
    )..gate = Completer();
    await addServer(app, 'Films', library);

    await _openLibrary(tester, app);

    expect(find.text('Saved'), findsOneWidget);
    expect(find.byType(PosterGridSkeleton), findsNothing);

    library.gate!.complete();
    await tester.pumpAndSettle();
    await app.stop(tester);
  });

  testWidgets('an empty library says so, not a skeleton', (tester) async {
    final app = await start(tester);
    await addServer(app, 'Attic', FakeLibrary(items: []));

    await _openLibrary(tester, app);
    await tester.pumpAndSettle();

    expect(find.byType(PosterGridSkeleton), findsNothing);
    expect(find.byType(SkeletonBlock), findsNothing);
    await app.stop(tester);
  });

  testWidgets('holds at 320 dp and 300% text', (tester) async {
    final app = await start(tester, const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final slow = FakeLibrary(items: [movie('Late')])..gate = Completer();
    await addServer(app, 'Attic', slow);

    await _openLibrary(tester, app);

    expect(find.byType(PosterGridSkeleton), findsOneWidget);
    expect(tester.takeException(), isNull);
    slow.gate!.complete();
    await tester.pumpAndSettle();
    await app.stop(tester);
  });
}
