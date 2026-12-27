import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'app.dart';

Widget _card({Widget? corner, PosterChip? chip, double? rating}) => Align(
  alignment: Alignment.topLeft,
  child: PosterCard(
    kind: MediaKind.movie,
    images: const [],
    artwork: null,
    title: 'Heat',
    width: 104,
    corner: corner,
    chip: chip,
    rating: rating,
  ),
);

const _corner = CoverStateChip(
  state: ItemState.unmonitored,
  word: 'Add',
  limit: 96,
  tooltip: false,
);

void main() {
  testWidgets('a corner sits at the top end of the poster', (tester) async {
    await tester.pumpWidget(testApp(_card(corner: _corner)));
    final card = tester.getRect(find.byType(PosterCard));
    final chip = tester.getRect(find.byType(CoverStateChip));
    expect(find.text('Add'), findsOneWidget);
    expect(chip.width, lessThan(card.width / 2));
    expect(chip.right, closeTo(card.right - 4, 0.01));
    expect(chip.top, closeTo(card.top + 4, 0.01));
    expect(chip.left, greaterThan(card.center.dx));
  });

  testWidgets('a card without a corner has none', (tester) async {
    await tester.pumpWidget(testApp(_card()));
    expect(find.byType(CoverStateChip), findsNothing);
  });

  testWidgets('a chip takes the place of a corner', (tester) async {
    await tester.pumpWidget(
      testApp(
        _card(
          corner: _corner,
          chip: const PosterChip(icon: Icons.check_circle, label: 'Available'),
        ),
      ),
    );
    expect(find.byType(CoverStateChip), findsNothing);
    expect(find.text('Add'), findsNothing);
    expect(find.text('Available'), findsOneWidget);
  });

  testWidgets('a corner and a rating sit apart', (tester) async {
    await tester.pumpWidget(testApp(_card(corner: _corner, rating: 7.5)));
    final chip = tester.getRect(find.byType(CoverStateChip));
    final star = tester.getRect(find.byIcon(Icons.star));
    expect(chip.overlaps(star), isFalse);
  });

  testWidgets('a corner is not read apart from the poster', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(testApp(_card(corner: _corner)));
    expect(find.bySemanticsLabel('Add'), findsNothing);
    expect(find.bySemanticsLabel('Heat'), findsOneWidget);
    handle.dispose();
  });
}
