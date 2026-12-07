import 'package:arr_client/features/calendar/marker_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

Future<BuildContext> _context(WidgetTester tester, ThemeData theme) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  testWidgets('a dark page without the extension reads the dark colours', (
    tester,
  ) async {
    final context = await _context(
      tester,
      ThemeData(brightness: Brightness.dark),
    );
    expect(
      MarkerState.missing.color(context),
      ItemStateColors.dark.missing.accent,
    );
    expect(MarkerState.onAir.color(context), ItemStateColors.dark.onAir.accent);
  });

  testWidgets('the arr theme gives its own colours', (tester) async {
    final context = await _context(tester, ArrTheme.light());
    expect(
      MarkerState.downloaded.color(context),
      ItemStateColors.light.downloaded.accent,
    );
    expect(
      MarkerState.other.color(context),
      ItemStateColors.light.unmonitored.accent,
    );
  });
}
