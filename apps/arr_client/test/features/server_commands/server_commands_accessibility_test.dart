library;

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

Future<void> _run(WidgetTester tester, String label, String confirm) async {
  final tile = find.widgetWithText(ListTile, label);
  await tester.ensureVisible(tile);
  await tester.pumpAndSettle();
  await tester.tap(tile);
  await tester.pumpAndSettle();
  final button = find.widgetWithText(FilledButton, confirm);
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
      .clearSnackBars();
  await tester.pumpAndSettle();
}

void main() {
  for (final (width, scale) in [(320.0, 2.0), (400.0, 1.0)]) {
    for (final trueBlack in [false, true]) {
      final setting =
          '${width.round()} dp, text ${scale}x'
          '${trueBlack ? ', true black' : ''}';

      testWidgets('running, failed and done are readable at $setting', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final harness = await CommandsHarness.start(
          tester,
          size: Size(width, 640),
        );
        harness.commands.running[LibraryCommand.refreshAll] = serverTask(
          7,
          LibraryCommand.refreshAll,
        );
        await harness.pump(tester, textScale: scale, trueBlack: trueBlack);
        harness.commands.startFailure = const Forbidden();
        await _run(tester, 'RSS sync', 'Run RSS sync');
        harness.commands.startFailure = null;
        harness.commands.status = (id) => Command(
          id: id,
          name: 'MissingEpisodeSearch',
          status: CommandStatus.completed,
          result: CommandResult.successful,
        );
        await _run(tester, 'Search all missing', 'Search all missing');
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.text('Running'), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);
        await expectAccessibleThroughout(tester, pages: 160);
        semantics.dispose();
        await harness.stop(tester);
      });

      testWidgets('queued and unknown are readable at $setting', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final harness = await CommandsHarness.start(
          tester,
          size: Size(width, 640),
        );
        harness.commands.running[LibraryCommand.refreshAll] = serverTask(
          7,
          LibraryCommand.refreshAll,
          status: CommandStatus.queued,
        );
        await harness.pump(tester, textScale: scale, trueBlack: trueBlack);
        harness.commands.startFailure = const OutcomeUnknown();
        await _run(tester, 'RSS sync', 'Run RSS sync');

        expect(find.text('Queued'), findsOneWidget);
        expect(find.text('Outcome unknown'), findsOneWidget);
        await expectAccessibleThroughout(tester, pages: 160);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }

  testWidgets('each tile reads as one sentence and is a button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await CommandsHarness.start(tester);
    harness.commands.running[LibraryCommand.rssSync] = serverTask(
      7,
      LibraryCommand.rssSync,
    );
    await harness.pump(tester);

    final update = tester.getSemantics(
      find.widgetWithText(ListTile, 'Update all'),
    );
    expect(update.label, contains('Update all'));
    expect(update.label, contains('Refresh every series'));
    expect(update.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    final held = tester.getSemantics(find.widgetWithText(ListTile, 'RSS sync'));
    expect(held.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    expect(find.bySemanticsLabel(RegExp('^Running. RSS sync')), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });
}
