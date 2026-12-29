import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

FakeLidarr _server() {
  final server = named();
  keepQueue(server, {failedImportEntry});
  final announced = byId(server.albums, 2);
  announced['releaseDate'] = '2999-01-01T00:00:00Z';
  final next = byId(server.albums, 3);
  next['releaseDate'] = '2999-01-01T00:00:00Z';
  return server;
}

void main() {
  testWidgets('the albums of an artist say needs attention, unreleased and '
      'downloaded in words, at a small size and twice the text', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth, 4000);
    final screens = Screens(server: _server());
    final handle = tester.ensureSemantics();

    await screens.open(
      tester,
      screens.harness.library.detailRoute(artistRef(1)),
      textScale: largestTextScale,
    );

    expect(find.text('Needs attention'), findsWidgets);
    expect(find.text('Unreleased'), findsOneWidget);
    expect(find.text('Downloaded'), findsOneWidget);
    expect(find.text('Missing'), findsNothing);
    expect(find.text('Downloading'), findsNothing);
    useScreenSize(tester, narrowWidth, 568);
    await tester.pumpAndSettle();
    await expectAccessibleThroughout(
      tester,
      scrollable: find.byType(Scrollable).first,
    );
    handle.dispose();
  });

  testWidgets('an album with a stuck download names it in words', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth, 568);
    final screens = Screens(server: _server());
    final handle = tester.ensureSemantics();

    await screens.open(
      tester,
      screens.harness.library.detailRoute(albumRef(1)),
      textScale: largestTextScale,
    );

    expect(find.text('Needs attention'), findsWidgets);
    await expectAccessibleThroughout(
      tester,
      scrollable: find.byType(Scrollable).first,
    );
    handle.dispose();
  });
}
