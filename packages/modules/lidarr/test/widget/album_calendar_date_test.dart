import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

void main() {
  for (final day in ['2999-03-05T00:00:00Z', '2999-03-05T23:30:00Z']) {
    testWidgets('an unreleased album comes out on the day written, $day, '
        'whatever the time zone', (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final server = named();
      final screens = Screens(server: server);
      keepQueue(server, const {});
      final statistics =
          byId(server.albums, 1)['statistics']! as Map<String, Object?>;
      statistics['trackFileCount'] = 0;
      byId(server.albums, 1)['releaseDate'] = day;
      await screens.open(
        tester,
        screens.harness.library.detailRoute(albumRef(1)),
      );

      expect(find.text('Comes out Mar 5'), findsOneWidget);
      expect(find.byIcon(ItemState.unreleased.stateIcon), findsWidgets);
      expect(find.widgetWithText(FilledButton, 'Search for it'), findsNothing);
    });
  }
}
