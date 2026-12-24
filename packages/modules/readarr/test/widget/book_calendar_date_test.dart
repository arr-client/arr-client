import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

void main() {
  for (final (written, shown, year) in [
    ('2999-03-05T00:00:00Z', 'Out Mar 5', '2999'),
    ('2999-03-05T23:30:00Z', 'Out Mar 5', '2999'),
    ('2999-01-01T00:00:00Z', 'Out Jan 1', '2999'),
    ('2999-12-31T23:30:00Z', 'Out Dec 31', '2999'),
  ]) {
    testWidgets('an unreleased book comes out on the day written, $written, '
        'whatever the time zone', (tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final server = FakeReadarr()..holdPage();
      (byId(server.books, 1)['statistics']!
              as Map<String, Object?>)['bookFileCount'] =
          0;
      server.bookFiles.clear();
      server.queue.clear();
      byId(server.books, 1)['releaseDate'] = written;
      final screens = Screens(server: server);
      await ok(screens.harness.library.children(authorRef(1)));
      await screens.open(
        tester,
        screens.harness.library.detailRoute(bookRef(1)),
      );

      expect(find.text(shown), findsOneWidget);
      expect(find.textContaining('$year · '), findsOneWidget);
      expect(find.byIcon(ItemState.unreleased.stateIcon), findsWidgets);
      expect(find.widgetWithText(FilledButton, 'Search for it'), findsNothing);
    });
  }
}
