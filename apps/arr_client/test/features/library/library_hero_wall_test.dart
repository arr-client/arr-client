library;

import 'package:arr_client/features/library/library_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show open;
import 'library_screen_test.dart'
    show addServer, movie, openLibrary, pumpSome, start;

void main() {
  testWidgets('a library wall poster carries the tag of its title page', (
    tester,
  ) async {
    final app = await start(tester);
    final id = await addServer(
      app,
      'Films',
      FakeLibrary(items: [movie('Alpha', id: 7)]),
    );
    await openLibrary(tester, app);
    await pumpSome(tester);

    final tile = tester.widget<LibraryGridTile>(find.byType(LibraryGridTile));
    expect(tile.heroTag, (
      'title-poster',
      ItemRef(instanceId: id, kind: MediaKind.movie, remoteId: 7),
    ));
    expect(find.byType(Hero), findsNothing);
    await app.stop(tester);
  });

  testWidgets('with a detail pane beside the wall no poster is tagged', (
    tester,
  ) async {
    final app = await start(tester, const Size(1400, 900));
    await addServer(app, 'Films', FakeLibrary(items: [movie('Alpha', id: 7)]));
    await app.pump(tester);
    await open(tester, 'Library', NavigationRail);
    await pumpSome(tester);

    final tile = tester.widget<LibraryGridTile>(find.byType(LibraryGridTile));
    expect(tile.heroTag, isNull);
    await app.stop(tester);
  });
}
