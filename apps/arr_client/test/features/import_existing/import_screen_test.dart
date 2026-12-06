library;

import 'dart:async';

import 'package:arr_client/features/home/dashboard/links_block.dart';
import 'package:arr_client/features/import_existing/import_controller.dart';
import 'package:arr_client/features/import_existing/import_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

Finder _checkbox(String folder) => find.byWidgetPredicate(
  (widget) => widget is Checkbox && widget.semanticLabel == 'Add $folder',
);

bool _checked(WidgetTester tester, String folder) =>
    tester.widget<Checkbox>(_checkbox(folder)).value ?? false;

Finder _change(String folder) =>
    find.bySemanticsLabel('Change match for $folder');

Finder _inDialog(String text) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 400,
    );
  }
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<ImportHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 5000),
  void Function(ImportServer server)? seed,
  double textScale = 1,
  bool trueBlack = false,
}) async {
  final harness = await ImportHarness.start(tester, size: size);
  harness.server.lookupFailures['Lookup Trouble'] = const Unreachable();
  seed?.call(harness.server);
  await harness.pump(tester, textScale: textScale, trueBlack: trueBlack);
  return harness;
}

void main() {
  testWidgets('lists the unmapped folders with their best match and state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester);

    expect(find.text('5 folders in /data/tv'), findsOneWidget);
    expect(find.text('Andor (2022, Disney+)'), findsOneWidget);
    expect(find.text('Severance (2022)'), findsOneWidget);
    expect(find.text('Matched'), findsNWidgets(2));
    expect(find.text('No match'), findsOneWidget);
    expect(find.text('Already in library'), findsOneWidget);
    expect(find.text('Could not look up'), findsOneWidget);
    expect(
      find.text(
        'Nothing matched this folder name. Use Change match to search by hand.',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Andor (2022). Matched. Andor (2022, Disney+)'),
      findsOneWidget,
    );
    expect(harness.server.searched.toSet(), {
      'Andor (2022)',
      'Lookup Trouble',
      'Severance',
      'Slow Horses',
      'Zzqx Show',
    });
    expect(harness.server.added, isEmpty);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('selects what matched, and nothing that cannot be added', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(_checked(tester, 'Andor (2022)'), isTrue);
    expect(_checked(tester, 'Severance'), isTrue);
    expect(_checked(tester, 'Zzqx Show'), isFalse);
    expect(_checked(tester, 'Slow Horses'), isFalse);
    expect(_checked(tester, 'Lookup Trouble'), isFalse);
    expect(tester.widget<Checkbox>(_checkbox('Slow Horses')).onChanged, isNull);
    expect(find.text('Add 2 series'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a guess is not selected until the person says so', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      seed: (server) =>
          server.lookups['Zzqx Show'] = [series('Other Show', tvdbId: 8)],
    );

    expect(find.text('Check this match'), findsOneWidget);
    expect(_checked(tester, 'Zzqx Show'), isFalse);

    await _tap(tester, _checkbox('Zzqx Show'));

    expect(_checked(tester, 'Zzqx Show'), isTrue);
    expect(find.text('Add 3 series'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('writes nothing until the count is confirmed', (tester) async {
    final harness = await _open(tester);

    await _tap(tester, find.text('Add 2 series'));

    expect(find.text('Add 2 series?'), findsOneWidget);
    expect(
      find.textContaining('2 series will be added to Shows'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Nothing is moved, copied or renamed'),
      findsWidgets,
    );
    expect(harness.server.added, isEmpty);

    await _tap(tester, find.text('Cancel'));

    expect(find.byType(AlertDialog), findsNothing);
    expect(harness.server.added, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('adds each confirmed folder as a series pointing at it', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _tap(tester, find.text('Add 2 series'));
    await _tap(tester, _inDialog('Add 2 series'));

    final added = harness.server.added;
    expect(added.map((a) => a.$3.path), [
      '/data/tv/Andor (2022)',
      '/data/tv/Severance',
    ]);
    expect(added.map((a) => a.$1.externalIds.tvdbId), [1, 22]);
    for (final (_, choices, _) in added) {
      expect(choices.rootFolderId, 1);
      expect(choices.qualityProfileId, 3);
      expect(choices.monitorOptionId, 'all');
      expect(choices.searchNow, isFalse);
      expect(choices.searchForCutoffUnmet, isFalse);
    }
    expect(find.text('Added'), findsNWidgets(2));
    expect(find.text('2 added, 0 not added'), findsOneWidget);
    expect(_checked(tester, 'Andor (2022)'), isFalse);
    await harness.stop(tester);
  });

  testWidgets('does not search for missing episodes by default', (
    tester,
  ) async {
    final harness = await ImportHarness.start(
      tester,
      size: const Size(400, 5000),
    );
    await harness.app.services.preferences.saveLastAddChoices(
      harness.id,
      const AddChoices(
        rootFolderId: 1,
        qualityProfileId: 4,
        monitorOptionId: 'none',
        searchNow: true,
        searchForCutoffUnmet: true,
        seasonFolder: false,
        tagIds: {7},
      ),
    );
    await harness.pump(tester);

    await _tap(tester, find.text('Add 3 series'));
    await _tap(tester, _inDialog('Add 3 series'));

    for (final (_, choices, _) in harness.server.added) {
      expect(choices.searchNow, isFalse);
      expect(choices.searchForCutoffUnmet, isFalse);
      expect(choices.qualityProfileId, 4);
      expect(choices.monitorOptionId, 'none');
      expect(choices.seasonFolder, isFalse);
      expect(choices.tagIds, {7});
    }
    await harness.stop(tester);
  });

  testWidgets('says when searching is on, in the confirmation', (tester) async {
    final harness = await _open(tester);
    await _tap(tester, find.text('Search for missing episodes'));

    await _tap(tester, find.text('Add 2 series'));

    expect(
      find.textContaining('also search for the missing episodes'),
      findsOneWidget,
    );
    await _tap(tester, _inDialog('Add 2 series'));
    expect(harness.server.added.every((a) => a.$2.searchNow), isTrue);
    await harness.stop(tester);
  });

  testWidgets('lists what was not added, and adds only those again', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      seed: (server) => server.addFailures['Severance'] = const Validation([
        'Path is already configured for another series',
      ]),
    );

    await _tap(tester, find.text('Add 2 series'));
    await _tap(tester, _inDialog('Add 2 series'));

    expect(find.text('Added'), findsOneWidget);
    expect(find.text('Not added'), findsOneWidget);
    expect(
      find.textContaining('Path is already configured for another series'),
      findsOneWidget,
    );
    expect(find.text('1 added, 1 not added'), findsOneWidget);
    expect(harness.server.added, hasLength(2));

    harness.server.addFailures.clear();
    await _tap(tester, find.text('Retry 1 not added'));

    expect(find.text('Add 1 series?'), findsOneWidget);
    expect(harness.server.added, hasLength(2));

    await _tap(tester, _inDialog('Add 1 series'));

    expect(harness.server.added, hasLength(3));
    expect(harness.server.added.last.$3.name, 'Severance');
    expect(find.text('Added'), findsNWidgets(2));
    expect(find.text('2 added, 0 not added'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a series the server already has is shown, not a crash', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      seed: (server) => server.addFailures['Andor (2022)'] = const Conflict(),
    );

    await _tap(tester, find.text('Add 2 series'));
    await _tap(tester, _inDialog('Add 2 series'));

    expect(
      find.text(
        'This series is already in the library, or the folder is no longer free.',
      ),
      findsOneWidget,
    );
    expect(find.text('1 added, 1 not added'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('one series chosen for two folders is added once', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      seed: (server) {
        server.roots = [
          ImportRoot(
            id: 1,
            path: '/data/tv',
            accessible: true,
            folders: [folder('Severance'), folder('Severance (copy)')],
          ),
        ];
        server.lookups['Severance (copy)'] = [
          series('Severance', tvdbId: 22, year: 2022),
        ];
      },
    );

    expect(find.text('Add 1 series'), findsOneWidget);
    await _tap(tester, _checkbox('Severance (copy)'));

    expect(find.text('Same series as another folder'), findsOneWidget);
    expect(find.text('Add 1 series'), findsOneWidget);

    await _tap(tester, find.text('Add 1 series'));
    await _tap(tester, _inDialog('Add 1 series'));

    expect(harness.server.added.map((a) => a.$3.name), ['Severance']);
    await harness.stop(tester);
  });

  testWidgets('a folder with no match can be searched for by hand', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester);

    await _tap(tester, _change('Zzqx Show'));

    expect(find.text('Choose a series'), findsOneWidget);
    expect(find.text('For the folder Zzqx Show'), findsOneWidget);
    expect(find.textContaining('Nothing found'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'tvdb:7');
    await _tap(tester, find.text('Search'));

    expect(harness.server.searched.last, 'tvdb:7');
    expect(find.text('Zzqx Found By Hand (2020)'), findsOneWidget);

    await _tap(tester, find.text('Zzqx Found By Hand (2020)'));

    expect(find.text('Choose a series'), findsNothing);
    expect(find.text('Your choice'), findsOneWidget);
    expect(_checked(tester, 'Zzqx Show'), isTrue);
    expect(find.text('Add 3 series'), findsOneWidget);

    await _tap(tester, find.text('Add 3 series'));
    await _tap(tester, _inDialog('Add 3 series'));

    final byHand = harness.server.added.singleWhere(
      (a) => a.$3.name == 'Zzqx Show',
    );
    expect(byHand.$1.externalIds.tvdbId, 7);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('another match can be chosen from the lookup', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester);

    await _tap(tester, _change('Andor (2022)'));
    expect(find.text('Andor Extra (2023)'), findsOneWidget);

    await _tap(tester, find.text('Andor Extra (2023)'));

    expect(find.text('Your choice'), findsOneWidget);
    expect(find.text('Andor Extra (2023)'), findsOneWidget);
    await _tap(tester, find.text('Add 2 series'));
    await _tap(tester, _inDialog('Add 2 series'));
    expect(
      harness.server.added.map((a) => a.$1.externalIds.tvdbId),
      containsAll([11, 22]),
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a result that is already in the library cannot be chosen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await _open(tester);

    await _tap(tester, _change('Slow Horses'));
    await tester.tap(find.text('Slow Horses (2022)'));
    await tester.pumpAndSettle();

    expect(find.text('Choose a series'), findsOneWidget);
    expect(find.text('Already in library'), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a lookup that failed can be asked again', (tester) async {
    final harness = await _open(tester);
    harness.server.lookupFailures.clear();
    final asked = harness.server.searched.length;

    await _tap(tester, find.bySemanticsLabel('Look up Lookup Trouble again'));

    expect(harness.server.searched.length, asked + 1);
    expect(find.text('Could not look up'), findsNothing);
    expect(find.text('Matched'), findsNWidgets(3));
    await harness.stop(tester);
  });

  testWidgets('another root folder lists its own folders', (tester) async {
    final harness = await _open(tester);

    await _tap(tester, find.byType(DropdownButton<int>).first);
    await _tap(tester, find.text('/data/anime').last);

    expect(find.text('1 folder in /data/anime'), findsOneWidget);
    expect(find.text('Frieren (2023)'), findsOneWidget);
    expect(find.text('Andor (2022, Disney+)'), findsNothing);
    await _tap(tester, find.text('Add 1 series'));
    await _tap(tester, _inDialog('Add 1 series'));
    final (_, choices, folder) = harness.server.added.single;
    expect(choices.rootFolderId, 2);
    expect(folder.path, '/data/anime/Frieren');
    await harness.stop(tester);
  });

  testWidgets('says so when every folder belongs to a series', (tester) async {
    final harness = await _open(
      tester,
      seed: (server) => server.roots = [
        const ImportRoot(
          id: 1,
          path: '/data/tv',
          accessible: true,
          folders: [],
        ),
      ],
    );

    expect(
      find.text(
        'Nothing to import: every folder in /data/tv already belongs to a series.',
      ),
      findsOneWidget,
    );
    expect(find.text('Add series'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.ancestor(
              of: find.text('Add series'),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed,
      isNull,
    );
    await harness.stop(tester);
  });

  testWidgets('a server with no root folder has nothing to scan', (
    tester,
  ) async {
    final harness = await _open(tester, seed: (server) => server.roots = []);

    expect(
      find.text('This server has no root folder to scan. Add one in Sonarr.'),
      findsOneWidget,
    );
    await harness.stop(tester);
  });

  testWidgets('a failed read can be tried again', (tester) async {
    final harness = await _open(
      tester,
      seed: (server) => server.rootFailure = const Unreachable(),
    );

    expect(find.text('The folders could not be read.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    harness.server.rootFailure = null;
    await _tap(tester, find.text('Retry'));

    expect(find.text('5 folders in /data/tv'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets(
    'the Sonarr page offers the import, and a plain service does not',
    (tester) async {
      final harness = await ImportHarness.start(tester);
      await harness.pump(
        tester,
        home: (id) => Scaffold(
          body: CustomScrollView(slivers: [LinksBlock(instanceId: id)]),
        ),
      );

      expect(find.text('Import existing series'), findsOneWidget);
      await harness.stop(tester);
    },
  );

  testWidgets('a count that no longer matches the selection sends nothing', (
    tester,
  ) async {
    final harness = await _open(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ImportExistingScreen)),
    );
    final notifier = container.read(importProvider(harness.id).notifier);

    await notifier.addSelected(confirmedCount: 3);
    await tester.pumpAndSettle();

    expect(harness.server.added, isEmpty);
    expect(
      find.text(
        'The selection changed while you were confirming. Nothing was added. Check it and try again.',
      ),
      findsOneWidget,
    );

    await notifier.addSelected(confirmedCount: 1);
    expect(harness.server.added, isEmpty);

    await notifier.addSelected(confirmedCount: 2);
    await tester.pumpAndSettle();
    expect(harness.server.added, hasLength(2));
    expect(
      find.text(
        'The selection changed while you were confirming. Nothing was added. Check it and try again.',
      ),
      findsNothing,
    );
    await harness.stop(tester);
  });

  testWidgets('unticking a folder while the dialog is open sends nothing', (
    tester,
  ) async {
    final harness = await _open(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ImportExistingScreen)),
    );

    await _tap(tester, find.text('Add 2 series'));
    expect(find.text('Add 2 series?'), findsOneWidget);
    container
        .read(importProvider(harness.id).notifier)
        .toggle('/data/tv/Severance', selected: false);
    await tester.pump();
    await _tap(tester, _inDialog('Add 2 series'));

    expect(harness.server.added, isEmpty);
    expect(find.textContaining('The selection changed'), findsOneWidget);
    expect(find.text('Add 1 series'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the lookups can be stopped and a folder looked up later', (
    tester,
  ) async {
    final gate = Completer<void>();
    final harness = await ImportHarness.start(tester);
    harness.server.gate = gate;
    await harness.pump(tester);

    expect(find.text('Stop looking up'), findsOneWidget);
    await _tap(tester, find.text('Stop looking up'));

    expect(find.text('Stop looking up'), findsNothing);
    expect(find.text('Not looked up'), findsNWidgets(5));
    gate.complete();
    await harness.settleAll(tester);
    expect(harness.server.searched, hasLength(1));
    expect(find.text('Not looked up'), findsNWidgets(5));

    await _tap(tester, find.bySemanticsLabel('Look up Severance again'));

    expect(harness.server.searched, hasLength(2));
    expect(find.text('Not looked up'), findsNWidgets(4));
    await harness.stop(tester);
  });

  testWidgets('an answer to a lookup begun before the root folder changed is '
      'dropped', (tester) async {
    final held = Completer<void>();
    final harness = await ImportHarness.start(tester);
    harness.server.once['Andor (2022)'] = held;
    await harness.pump(tester);

    harness.server.lookups['Andor (2022)'] = [
      series('Andor', tvdbId: 1, year: 2022, network: 'Hulu'),
    ];
    await _tap(tester, find.byType(DropdownButton<int>).first);
    await _tap(tester, find.text('/data/anime').last);
    await _tap(tester, find.byType(DropdownButton<int>).first);
    await _tap(tester, find.textContaining('/data/tv').last);
    expect(find.text('Andor (2022, Hulu)'), findsOneWidget);

    held.complete();
    await harness.settleAll(tester);

    expect(find.text('Andor (2022, Hulu)'), findsOneWidget);
    expect(find.text('Andor (2022, Disney+)'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('closing the screen ends the lookups', (tester) async {
    final held = Completer<void>();
    final harness = await ImportHarness.start(tester);
    harness.server.gate = held;
    await harness.pump(tester);
    expect(harness.server.searched, hasLength(1));

    await harness.pump(tester, home: (_) => const SizedBox());
    held.complete();
    await harness.settleAll(tester);

    expect(harness.server.searched, hasLength(1));
    expect(tester.takeException(), isNull);
    await harness.stop(tester);
  });

  for (final width in [320.0, 400.0]) {
    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at ${width.round()} dp and 200% text'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _open(
          tester,
          size: Size(width, 640),
          textScale: 2,
          trueBlack: trueBlack,
          seed: (server) {
            server.addFailures['Severance'] = const Validation([
              'Path is taken',
            ]);
            server.lookups['Zzqx Show'] = [series('Other Show', tvdbId: 8)];
          },
        );
        await expectAccessibleThroughout(tester, pages: 200);

        await _tap(tester, find.text('Add 2 series').last);
        expect(find.byType(AlertDialog), findsOneWidget);
        await expectAccessible(tester);
        await _tap(tester, find.text('Cancel'));
        semantics.dispose();
        await harness.stop(tester);
      });

      testWidgets('is accessible after a partial failure at ${width.round()} dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _open(
          tester,
          size: Size(width, 640),
          textScale: 2,
          trueBlack: trueBlack,
          seed: (server) => server.addFailures['Severance'] = const Validation([
            'Path is taken',
          ]),
        );
        await _tap(tester, find.text('Add 2 series').last);
        await _tap(tester, _inDialog('Add 2 series'));
        expect(harness.server.added, hasLength(2));

        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });

      testWidgets('the choice of a series is accessible at ${width.round()} dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await _open(
          tester,
          size: Size(width, 640),
          textScale: 2,
          trueBlack: trueBlack,
        );
        await tester.scrollUntilVisible(
          find.text('Andor (2022)'),
          200,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 400,
        );
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Change match').first);
        await tester.pumpAndSettle();
        expect(find.text('Choose a series'), findsOneWidget);

        await expectAccessibleThroughout(tester, pages: 60);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }
}
