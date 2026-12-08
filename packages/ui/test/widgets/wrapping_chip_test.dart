import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

const _label = 'A tag';

Future<void> _pump(WidgetTester tester, {required bool choice}) async {
  var selected = true;
  await tester.pumpWidget(
    MaterialApp(
      theme: ArrTheme.light(),
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            void select(bool on) => setState(() => selected = on);
            return Wrap(
              children: [
                if (choice)
                  WrappingChip.choice(
                    label: _label,
                    selected: selected,
                    onSelected: select,
                  )
                else
                  WrappingChip.filter(
                    label: _label,
                    selected: selected,
                    onSelected: select,
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final choice in [false, true]) {
    testWidgets('the tick of a ${choice ? 'choice' : 'filter'} chip comes and '
        'goes without lying over the label', (tester) async {
      await _pump(tester, choice: choice);
      final label = find.text(_label);
      final tick = find.byIcon(Icons.check);
      expect(tick, findsOneWidget);
      expect(
        tester.getRect(tick).right,
        lessThanOrEqualTo(tester.getRect(label).left),
      );

      for (final selected in [false, true]) {
        await tester.tap(label);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final early = tester.getTopLeft(label);

        expect(tick, selected ? findsOneWidget : findsNothing);
        if (selected) {
          expect(tester.getRect(tick).right, lessThanOrEqualTo(early.dx));
        }
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(label), early);
      }
    });
  }
}
