library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

Finder _tile(String label) => find.widgetWithText(ListTile, label);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(_tile(label));
  await tester.pumpAndSettle();
}

Future<void> _confirm(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a movie service says movies, never series or episodes', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    await harness.pump(tester);

    expect(find.text('Update all'), findsOneWidget);
    expect(
      find.text(
        'Refresh every movie from its metadata source and scan its '
        'folder.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Search for every missing monitored movie.'),
      findsOneWidget,
    );
    expect(find.textContaining('series'), findsNothing);
    expect(find.textContaining('episode'), findsNothing);
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('Update all asks about movies and sends RefreshAll once', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    await harness.pump(tester);

    await _tap(tester, 'Update all');

    expect(find.text('Update all movies?'), findsOneWidget);
    expect(find.textContaining('every movie'), findsWidgets);
    expect(find.textContaining('series'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(harness.commands.started, isEmpty);

    await _tap(tester, 'Update all');
    await _confirm(tester, 'Update all');
    expect(harness.commands.started, [LibraryCommand.refreshAll]);
    expect(find.text('Update all started on Films.'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('RSS sync names wanted movies and its cost', (tester) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    await harness.pump(tester);

    await _tap(tester, 'RSS sync');

    expect(find.text('Run an RSS sync?'), findsOneWidget);
    expect(find.textContaining('a wanted movie'), findsOneWidget);
    expect(find.textContaining('episode'), findsNothing);
    await _confirm(tester, 'Run RSS sync');
    expect(harness.commands.started, [LibraryCommand.rssSync]);
    await harness.stop(tester);
  });

  testWidgets('Search all missing says how many movies and the cost', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    harness.commands.missing = 312;
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(find.text('Search all missing movies?'), findsOneWidget);
    expect(
      find.textContaining('each of the 312 missing monitored movies'),
      findsOneWidget,
    );
    expect(find.textContaining('daily search and grab limits'), findsOneWidget);
    expect(find.textContaining('episode'), findsNothing);
    expect(harness.commands.started, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('Search all missing says one movie in the singular', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    harness.commands.missing = 1;
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(
      find.textContaining('the 1 missing monitored movie '),
      findsOneWidget,
    );
    await harness.stop(tester);
  });

  testWidgets('Search all missing says so when the number is not known', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    harness.commands.missingFailure = const Unreachable();
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(find.textContaining('could not be read'), findsOneWidget);
    expect(find.textContaining('every missing monitored movie'), findsWidgets);
    await _confirm(tester, 'Search all missing');
    expect(harness.commands.started, [LibraryCommand.searchMissing]);
    await harness.stop(tester);
  });

  testWidgets('Search all missing with nothing missing asks nothing', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    harness.commands.missing = 0;
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');

    expect(
      find.text(
        'Films has no missing monitored movies, so there is nothing '
        'to search for.',
      ),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsNothing);
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('a confirmed bulk search holds the button and is sent once', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    await harness.pump(tester);

    await _tap(tester, 'Search all missing');
    await _confirm(tester, 'Search all missing');

    expect(harness.commands.started, [LibraryCommand.searchMissing]);
    expect(
      tester.widget<ListTile>(_tile('Search all missing')).enabled,
      isFalse,
    );
    expect(find.text('Queued'), findsOneWidget);
    await tester.tap(_tile('Search all missing'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(harness.commands.started, hasLength(1));
    await harness.stop(tester);
  });

  testWidgets('a command the server already runs is not started again', (
    tester,
  ) async {
    final harness = await CommandsHarness.start(tester, movies: true);
    harness.commands.running[LibraryCommand.searchMissing] = serverTask(
      9,
      LibraryCommand.searchMissing,
    );
    await harness.pump(tester);

    expect(
      tester.widget<ListTile>(_tile('Search all missing')).enabled,
      isFalse,
    );
    expect(harness.commands.started, isEmpty);
    await harness.stop(tester);
  });

  for (final (width, scale) in [(320.0, 2.0), (400.0, 1.0)]) {
    for (final trueBlack in [false, true]) {
      testWidgets('the movie commands are accessible at ${width.round()} dp, '
          'text ${scale}x${trueBlack ? ', true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await CommandsHarness.start(
          tester,
          size: Size(width, 640),
          movies: true,
        );
        harness.commands.running[LibraryCommand.refreshAll] = serverTask(
          7,
          LibraryCommand.refreshAll,
        );
        await harness.pump(tester, textScale: scale, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, pages: 8);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }

  for (final trueBlack in [false, true]) {
    testWidgets('the long search confirmation is accessible at 320 dp and '
        '200% text${trueBlack ? ', in true black' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await CommandsHarness.start(
        tester,
        size: const Size(320, 640),
        movies: true,
      );
      await harness.pump(tester, textScale: 2, trueBlack: trueBlack);
      await tester.ensureVisible(_tile('Search all missing'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Search all missing');

      expect(
        find.textContaining('daily search and grab limits'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester, pages: 30);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(harness.commands.started, isEmpty);
      semantics.dispose();
      await harness.stop(tester);
    });
  }
}
