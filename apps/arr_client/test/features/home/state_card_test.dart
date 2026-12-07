library;

import 'package:arr_client/features/home/dashboard/dashboard_card.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

const _longDate = 'Tuesday, December 8, 2026, 12:00 PM and some more words';

Widget _card(
  BuildContext context, {
  required String when,
  Key? art,
  bool thumbnail = true,
  ItemState state = ItemState.downloaded,
  String title = 'Slow Horses - S06E02',
}) => StateCard(
  tone: state.tone(context),
  width: 220,
  label: '$title, $when, ${state.stateLabel(UiLocalizations.of(context))}',
  title: title,
  when: when,
  thumbnail: thumbnail ? SizedBox(key: art, width: 216, height: 121.5) : null,
  badge: StateBadge.item(context, state, announce: false),
  word: state.needsWord ? ItemStateLine(state) : null,
);

Future<void> _pump(
  WidgetTester tester,
  List<Widget Function(BuildContext)> cards, {
  double width = 960,
  double textScale = 1,
}) async {
  useScreenSize(tester, width);
  useTextScale(tester, textScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: ArrTheme.light(),
      darkTheme: ArrTheme.dark(),
      localizationsDelegates: uiLocalizationsDelegates,
      supportedLocales: UiLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => DashboardRail(
            children: [for (final build in cards) build(context)],
          ),
        ),
      ),
    ),
  );
}

Finder _badge(String word) =>
    find.byWidgetPredicate((w) => w is Tooltip && w.message == word);

void main() {
  const shortArt = Key('short');
  const longArt = Key('long');

  testWidgets('the title sits right under the art whatever the date says', (
    tester,
  ) async {
    await _pump(tester, [
      (context) =>
          _card(context, when: 'Today 12:00', title: 'Short', art: shortArt),
      (context) => _card(context, when: _longDate, title: 'Long', art: longArt),
    ]);

    final shortGap =
        tester.getTopLeft(find.text('Short')).dy -
        tester.getBottomLeft(find.byKey(shortArt)).dy;
    final longGap =
        tester.getTopLeft(find.text('Long')).dy -
        tester.getBottomLeft(find.byKey(longArt)).dy;
    expect(shortGap, longGap);
    expect(shortGap, lessThan(12));
  });

  testWidgets('the date follows the title with no gap at 12:00', (
    tester,
  ) async {
    await _pump(tester, [
      (context) => _card(context, when: 'Today 12:00', title: 'Short'),
      (context) => _card(context, when: _longDate, title: 'Long'),
    ]);

    final gap =
        tester.getTopLeft(find.text('Today 12:00')).dy -
        tester.getBottomLeft(find.text('Short')).dy;
    expect(gap, lessThan(8));
  });

  testWidgets('without art the badge sits next to the title', (tester) async {
    await _pump(tester, [
      (context) => _card(context, when: 'Today 12:00', thumbnail: false),
    ]);

    final badge = tester.getRect(_badge('Downloaded'));
    final title = tester.getRect(find.text('Slow Horses - S06E02'));
    expect(title.left - badge.right, 8);
    expect(title.top, badge.top);
  });

  testWidgets('with art the badge sits on the art', (tester) async {
    await _pump(tester, [
      (context) => _card(context, when: 'Today 12:00', art: shortArt),
    ]);

    final art = tester.getRect(find.byKey(shortArt));
    final badge = tester.getRect(_badge('Downloaded'));
    expect(art.contains(badge.topLeft), isTrue);
    expect(art.contains(badge.bottomRight), isTrue);
  });

  testWidgets('the word is written for ambiguous states only', (tester) async {
    await _pump(tester, [
      for (final state in ItemState.values)
        (context) => _card(context, when: 'Today', state: state),
    ], width: 2000);

    for (final (state, word) in [
      (ItemState.downloaded, 'Downloaded'),
      (ItemState.missing, 'Missing'),
      (ItemState.downloading, 'Downloading'),
      (ItemState.unreleased, 'Unreleased'),
      (ItemState.unmonitored, 'Unmonitored'),
      (ItemState.needsAttention, 'Needs attention'),
      (ItemState.partial, 'Partly downloaded'),
    ]) {
      expect(
        find.text(word),
        state.needsWord ? findsOneWidget : findsNothing,
        reason: word,
      );
      expect(_badge(word), findsOneWidget, reason: word);
    }
  });

  testWidgets('keeps its words whole at 200% text on a narrow phone', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      [
        (context) => _card(
          context,
          when: 'Tomorrow 12:00 PM',
          state: ItemState.needsAttention,
        ),
      ],
      width: narrowWidth,
      textScale: largestTextScale,
    );

    expect(find.text('Needs attention'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectAccessible(tester);
    semantics.dispose();
  });

  testWidgets('is accessible in light, dark and true black', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, [
      for (final state in ItemState.values)
        (context) => _card(context, when: 'Tue 12:00', state: state),
    ], width: 2000);

    await expectAccessibleThroughout(tester);
    semantics.dispose();
  });
}
