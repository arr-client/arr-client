import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sonarr/src/screens/sonarr_actions.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _synopsis = 'A teacher turns to a very different trade.';

const _long =
    'A teacher turns to a very different trade, and every choice he makes '
    'asks for another that is harder to take back. The longer it goes on the '
    'less of the quiet life he started with is left, until the people closest '
    'to him have to decide what they are willing to lose to keep it.';

Widget _marker(BuildContext context, DetailSlot slot) => SizedBox(
  height: 48,
  child: Semantics(header: true, child: Text('slot:${slot.name.name}')),
);

Future<Screens> _open(
  WidgetTester tester, {
  String? overview = _synopsis,
  double width = 400,
  double textScale = 1,
  ThemeData? theme,
  bool slots = true,
}) async {
  useScreenSize(tester, width, 6000);
  final screens = Screens();
  final ordered = [...screens.server.series]
    ..sort((a, b) {
      final byTitle = '${a['sortTitle']}'.toLowerCase().compareTo(
        '${b['sortTitle']}'.toLowerCase(),
      );
      return byTitle != 0
          ? byTitle
          : (a['id']! as int).compareTo(b['id']! as int);
    });
  final id = ordered[1]['id']! as int;
  final shown = byId(screens.server.series, id);
  shown['overview'] = overview;
  shown['alternateTitles'] = [
    {'title': 'Other Name', 'seasonNumber': -1},
  ];
  shown['nextAiring'] = DateTime.now()
      .add(const Duration(days: 3))
      .toUtc()
      .toIso8601String();
  if (theme != null) screens.theme = theme;
  if (slots) screens.slotWidget = _marker;
  await screens.harness.library.list();
  await screens.open(
    tester,
    screens.harness.library.detailRoute(seriesRef(id)),
    textScale: textScale,
  );
  return screens;
}

bool _hasText(RenderObject node) {
  var found = node is RenderParagraph;
  node.visitChildren((child) {
    if (_hasText(child)) found = true;
  });
  return found;
}

void _expectContentFollows(Element slot) {
  RenderObject? child = slot.renderObject;
  while (child != null && child.parent is! RenderSliverMultiBoxAdaptor) {
    child = child.parent;
  }
  expect(child, isA<RenderBox>());
  final list = child!.parent! as RenderSliverMultiBoxAdaptor;
  var next = list.childAfter(child as RenderBox);
  while (next != null && next.size.height == 0) {
    next = list.childAfter(next);
  }
  if (next != null) expect(_hasText(next), isTrue);
}

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

List<String> _headings(WidgetTester tester) {
  final found = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isHeader && data.label.isNotEmpty) {
      found.add(data.label);
    }
    node
        .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
        .forEach(visit);
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

void main() {
  const reading = [
    '<actions>',
    'Synopsis',
    _synopsis,
    'slot:watchProviders',
    'slot:castAndTrailer',
    'slot:moreLikeThis',
    'Previous series',
    'Next series',
    'slot:downloadProgress',
    'slot:requestedInSeerr',
    'Next airing: in 3 days',
    'slot:subtitles',
    'Seasons',
    'Season 1',
    'Details',
    'History',
    'Links',
  ];
  for (var i = 0; i < reading.length - 1; i++) {
    final above = reading[i];
    final below = reading[i + 1];
    testWidgets('$above comes above $below', (tester) async {
      await _open(tester);

      final upper = above == '<actions>'
          ? tester.getRect(find.byType(SonarrActions)).bottom
          : _top(tester, find.text(above, skipOffstage: false));
      expect(
        upper,
        lessThanOrEqualTo(_top(tester, find.text(below, skipOffstage: false))),
      );
    });
  }

  testWidgets('a series without a synopsis has no empty Synopsis heading', (
    tester,
  ) async {
    await _open(tester, overview: null);

    expect(find.text('Synopsis'), findsNothing);
    expect(find.text('slot:watchProviders'), findsOneWidget);
    expect(find.text('Seasons'), findsOneWidget);
  });

  testWidgets('without slots the page has no gap where they would be', (
    tester,
  ) async {
    await _open(tester, slots: false);

    expect(find.byType(DetailSlot), findsWidgets);
    for (final element in find.byType(DetailSlot).evaluate()) {
      expect(element.size!.height, 0);
      Element? parent;
      element.visitAncestorElements((ancestor) {
        if (ancestor.renderObject == element.renderObject) return true;
        parent = ancestor;
        return false;
      });
      expect(parent!.size!.height, 0);
      _expectContentFollows(element);
    }
    expect(find.text('Synopsis'), findsOneWidget);
    expect(find.text('Seasons'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Links'), findsOneWidget);
  });

  testWidgets('every row that was on the page is still on it', (tester) async {
    await _open(tester);

    for (final label in [
      'Seasons',
      'Expand all',
      'Details',
      'Show more details',
      'History',
      'Links',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.textContaining('Alternate titles'), findsWidgets);
  });

  testWidgets('the screen reader meets the headings in reading order', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester);

    const expected = [
      'Synopsis',
      'slot:watchProviders',
      'slot:castAndTrailer',
      'slot:moreLikeThis',
      'slot:downloadProgress',
      'slot:requestedInSeerr',
      'slot:subtitles',
      'Seasons',
      'Details',
      'History',
    ];
    expect(_headings(tester).where(expected.contains).toList(), expected);
    handle.dispose();
  });

  group('large text', () {
    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fits 320 dp at ${scale * 100}% text in $name', (
          tester,
        ) async {
          await _open(
            tester,
            overview: _long,
            width: narrowWidth,
            textScale: scale,
            theme: theme,
          );
          if (find.text('More').evaluate().isNotEmpty) {
            await tester.tap(find.text('More'));
            await tester.pumpAndSettle();
          }

          final position = tester
              .state<ScrollableState>(find.byType(Scrollable).last)
              .position;
          final checked = <String>{};
          var at = 0.0;
          while (true) {
            position.jumpTo(at);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            for (final label in [
              'Synopsis',
              _long,
              'Seasons',
              'Details',
              'History',
            ]) {
              final finder = find.text(label);
              if (finder.evaluate().isEmpty) continue;
              checked.add(label);
              expectTextFits(finder);
              for (final element in finder.evaluate()) {
                final paragraph = element.renderObject! as RenderParagraph;
                expect(
                  paragraph.didExceedMaxLines,
                  isFalse,
                  reason: '"$label" is cut off',
                );
              }
            }
            if (at >= position.maxScrollExtent) break;
            at = (at + 1500).clamp(0.0, position.maxScrollExtent);
          }
          expect(checked, {'Synopsis', _long, 'Seasons', 'Details', 'History'});
        });
      }
    }
  });
}
