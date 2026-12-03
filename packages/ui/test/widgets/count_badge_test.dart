import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

void main() {
  testWidgets('a button with a count badge is named by its tooltip only', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: IconButton(
            tooltip: 'Filters, 1 on',
            onPressed: () {},
            icon: const CountBadge(count: 1, child: Icon(Icons.filter_list)),
          ),
        ),
      ),
    );

    final node = tester.getSemantics(find.byType(IconButton));
    expect(node.tooltip, 'Filters, 1 on');
    expect(node.label, isEmpty);
    expect(find.text('1'), findsOneWidget);
    expect(find.bySemanticsLabel('1'), findsNothing);
    handle.dispose();
  });

  testWidgets('the badge is hidden at zero', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CountBadge(count: 0, child: Icon(Icons.filter_list)),
      ),
    );
    expect(find.text('0'), findsNothing);
  });
}
