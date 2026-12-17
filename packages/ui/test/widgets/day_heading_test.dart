import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import 'app.dart';

Widget _themed(
  Widget body, {
  ThemeData? theme,
  double scale = 1,
  DisplayPreferences preferences = const DisplayPreferences(),
}) => DisplayFormatsScope(
  preferences: preferences,
  child: DayClockScope(
    now: () => DateTime(2026, 12, 17, 0, 5),
    child: MaterialApp(
      theme: theme ?? ArrTheme.light(),
      localizationsDelegates: uiLocalizationsDelegates,
      supportedLocales: UiLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: body)),
    ),
  ),
);

Widget _heading(DateTime day, {int count = 14, bool partial = false}) =>
    Builder(
      builder: (context) => DayHeading(
        dayHeadingText(context, day),
        count: count,
        partial: partial,
        flagged: UiLocalizations.of(context).dayFailed(2),
      ),
    );

void main() {
  testWidgets('says Today and Yesterday with the date, then the date', (
    tester,
  ) async {
    for (final (day, prefix) in [
      (DateTime(2026, 12, 17), 'Today, '),
      (DateTime(2026, 12, 16), 'Yesterday, '),
      (DateTime(2026, 12, 15), ''),
    ]) {
      await tester.pumpWidget(_themed(_heading(day)));
      final text = tester.widget<Text>(find.byType(Text).first).data!;
      expect(text.startsWith(prefix), isTrue, reason: text);
      expect(
        text.contains('Today') || text.contains('Yesterday'),
        prefix.isNotEmpty,
      );
    }
  });

  testWidgets('says only the date when asked not to be relative', (
    tester,
  ) async {
    await tester.pumpWidget(
      _themed(
        Builder(
          builder: (context) => DayHeading(
            dayHeadingText(context, DateTime(2026, 12, 17), relative: false),
          ),
        ),
      ),
    );

    expect(find.textContaining('Today'), findsNothing);
    expect(find.textContaining('December 17, 2026'), findsOneWidget);
  });

  testWidgets('says the full date when relative dates are off', (tester) async {
    await tester.pumpWidget(
      _themed(
        _heading(DateTime(2026, 12, 17)),
        preferences: const DisplayPreferences(relativeDates: false),
      ),
    );

    expect(find.textContaining('Today'), findsNothing);
    expect(find.textContaining('December 17'), findsOneWidget);
  });

  testWidgets('a day just after midnight is Today, the one before Yesterday', (
    tester,
  ) async {
    await tester.pumpWidget(_themed(_heading(DateTime(2026, 12, 17))));
    expect(find.textContaining('Today'), findsOneWidget);
    await tester.pumpWidget(_themed(_heading(DateTime(2026, 12, 16))));
    expect(find.textContaining('Yesterday'), findsOneWidget);
  });

  testWidgets('labels the count as loaded while older events remain', (
    tester,
  ) async {
    await tester.pumpWidget(_themed(_heading(DateTime(2026, 12, 17))));
    expect(find.text('14 events'), findsOneWidget);
    expect(find.textContaining('loaded'), findsNothing);

    await tester.pumpWidget(
      _themed(_heading(DateTime(2026, 12, 17), partial: true)),
    );
    expect(find.text('14 events loaded so far'), findsOneWidget);
    expect(find.text('14 events'), findsNothing);
  });

  testWidgets('counts one event in the singular', (tester) async {
    await tester.pumpWidget(
      _themed(_heading(DateTime(2026, 12, 17), count: 1)),
    );
    expect(find.text('1 event'), findsOneWidget);
  });

  testWidgets('shows failures with the word and an icon', (tester) async {
    await tester.pumpWidget(_themed(_heading(DateTime(2026, 12, 17))));

    expect(find.text('2 failed'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    final icon = tester.widget<Icon>(find.byIcon(Icons.error_outline));
    expect(icon.color, ItemStateColors.light.missing.accent);
  });

  testWidgets('shows no failure badge where none failed', (tester) async {
    await tester.pumpWidget(
      _themed(
        Builder(
          builder: (context) => DayHeading(
            dayHeadingText(context, DateTime(2026, 12, 17)),
            count: 3,
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.error_outline), findsNothing);
    expect(find.textContaining('failed'), findsNothing);
  });

  testWidgets('is one header read in full and is no tap target', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _themed(_heading(DateTime(2026, 12, 17), partial: true)),
    );

    final node = tester.getSemantics(find.bySemanticsLabel(RegExp('Today')));
    expect(node.getSemanticsData().flagsCollection.isHeader, isTrue);
    expect(node.label, contains('14 events loaded so far'));
    expect(node.label, contains('2 failed'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(find.byType(InkWell), findsNothing);
    semantics.dispose();
  });

  testWidgets('fits 320 dp from 1.0 to 3.0 times text in three themes', (
    tester,
  ) async {
    useSmallScreen(tester);
    for (final theme in [
      ArrTheme.light(),
      ArrTheme.dark(),
      ArrTheme.dark(trueBlack: true),
    ]) {
      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        await tester.pumpWidget(
          _themed(
            _heading(DateTime(2026, 12, 17), partial: true),
            theme: theme,
            scale: scale,
          ),
        );
        expect(tester.takeException(), isNull, reason: 'scale $scale');
        expectTextFits(find.byType(RichText));
      }
    }
  });

  testWidgets('the failure badge is readable on true black', (tester) async {
    await tester.pumpWidget(
      _themed(
        _heading(DateTime(2026, 12, 17)),
        theme: ArrTheme.dark(trueBlack: true),
      ),
    );

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    final background =
        scaffold.backgroundColor ??
        Theme.of(tester.element(find.byType(Scaffold))).scaffoldBackgroundColor;
    expect(background, const Color(0xFF000000));
    final label = tester.widget<Text>(find.text('2 failed'));
    final tone = ItemStateColors.dark.missing;
    expect(label.style?.color, tone.onContainer);
  });
}
