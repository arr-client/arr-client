import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

void main() {
  for (final (name, theme) in [
    ('light', ArrTheme.light),
    ('dark', ArrTheme.dark),
    ('true black', () => ArrTheme.dark(trueBlack: true)),
  ]) {
    testWidgets('a stalled download reads Needs attention, $name', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      final screens = Screens()..theme = theme();

      for (final ref in [authorRef(1), bookRef(19)]) {
        await screens.open(
          tester,
          screens.harness.library.detailRoute(ref),
          textScale: 2,
        );
        final word = find.text('Needs attention', skipOffstage: false);
        await tester.scrollUntilVisible(
          find.text('Needs attention').first,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(word, findsAtLeastNWidgets(1));
        expect(find.text('Downloading', skipOffstage: false), findsNothing);
        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(
          tester,
          scrollable: find.byType(Scrollable).first,
          bothThemes: false,
          pages: 80,
        );
      }
      semantics.dispose();
    });
  }
}
