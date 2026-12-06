library;

import 'package:arr_client/features/home/dashboard/movie_links_block.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'support.dart';

Finder _checkbox(String folder) => find.byWidgetPredicate(
  (widget) => widget is Checkbox && widget.semanticLabel == 'Add $folder',
);

bool _checked(WidgetTester tester, String folder) =>
    tester.widget<Checkbox>(_checkbox(folder)).value ?? false;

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
  final server = MovieImportServer();
  seed?.call(server);
  final harness = await ImportHarness.start(tester, size: size, server: server);
  await harness.pump(tester, textScale: textScale, trueBlack: trueBlack);
  return harness;
}

void _unknownOutcome(ImportServer server) {
  server
    ..addFailures['Sintel (2010)'] = const OutcomeUnknown()
    ..addFailures['Tears of Steel'] = const OutcomeUnknown()
    ..onAdd = (folder) {
      if (folder.name == 'Sintel (2010)') {
        server.roots = [
          ImportRoot(
            id: 1,
            path: '/data/movies',
            accessible: true,
            folders: [
              for (final f in server.roots.first.folders)
                if (f.name != folder.name) f,
            ],
          ),
        ];
      }
    };
}

void main() {
  testWidgets('says movies, not series, and lists the unmapped folders', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(find.text('Import existing movies'), findsOneWidget);
    expect(find.textContaining('Radarr has no movie'), findsOneWidget);
    expect(find.text('Options for every movie you add'), findsOneWidget);
    expect(find.text('6 folders in /data/movies'), findsOneWidget);
    expect(find.text('Matched'), findsNWidgets(2));
    expect(find.text('Check this match'), findsNWidgets(2));
    expect(find.text('No match'), findsOneWidget);
    expect(find.text('Already in library'), findsOneWidget);
    expect(find.textContaining('series'), findsNothing);
    expect(harness.server.searched, hasLength(6));
    await harness.stop(tester);
  });

  testWidgets('only a clear match is ticked; an ambiguous one never is', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(_checked(tester, 'Sintel (2010)'), isTrue);
    expect(_checked(tester, 'Tears of Steel'), isTrue);
    expect(_checked(tester, 'Big Buck Bunny'), isFalse);
    expect(_checked(tester, 'Sintel Copy'), isFalse);
    expect(find.text('Add 2 movies'), findsOneWidget);

    await _tap(tester, find.text('Select matched'));

    expect(_checked(tester, 'Big Buck Bunny'), isFalse);
    expect(find.text('Add 2 movies'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('an ambiguous folder can be settled by choosing a result', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _tap(
      tester,
      find.bySemanticsLabel('Change match for Big Buck Bunny'),
    );
    expect(find.text('Choose a movie'), findsOneWidget);
    expect(find.text('Search for a movie'), findsOneWidget);
    await _tap(tester, find.text('Big Buck Bunny (2008)').first);

    expect(find.text('Your choice'), findsOneWidget);
    expect(_checked(tester, 'Big Buck Bunny'), isTrue);
    expect(find.text('Add 3 movies'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a name with a year is told from a movie of the same name', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      seed: (server) => server.lookups['Big Buck Bunny'] = [
        movie('Big Buck Bunny', tmdbId: 1627969),
        movie('Big Buck Bunny', tmdbId: 10378, year: 2008),
      ],
    );

    expect(_checked(tester, 'Big Buck Bunny'), isFalse);
    expect(find.text('Matched'), findsNWidgets(2));
    await harness.stop(tester);
  });

  testWidgets('writes nothing until the count is confirmed', (tester) async {
    final harness = await _open(tester);

    await _tap(tester, find.text('Add 2 movies'));

    expect(find.text('Add 2 movies?'), findsOneWidget);
    expect(
      find.textContaining('Nothing is moved, copied or renamed'),
      findsWidgets,
    );
    expect(harness.server.added, isEmpty);
    await _tap(tester, find.text('Cancel'));
    expect(harness.server.added, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('adds each confirmed folder as a movie pointing at it', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _tap(tester, find.text('Add 2 movies'));
    await _tap(tester, _inDialog('Add 2 movies'));

    final added = harness.server.added;
    expect(added.map((a) => a.$3.path), [
      '/data/movies/Sintel (2010)',
      '/data/movies/Tears of Steel',
    ]);
    expect(added.map((a) => a.$1.externalIds.tmdbId), [45745, 133701]);
    for (final (_, choices, _) in added) {
      expect(choices.rootFolderId, 1);
      expect(choices.qualityProfileId, 3);
      expect(choices.monitorOptionId, 'movieOnly');
      expect(choices.searchNow, isFalse);
      expect(choices.minimumAvailability, MinimumAvailability.released);
    }
    expect(find.text('Added'), findsNWidgets(2));
    expect(find.text('2 added, 0 not added'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('does not search by default, and says so when it does', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _tap(tester, find.text('Search for it now'));

    await _tap(tester, find.text('Add 2 movies'));

    expect(find.textContaining('Radarr will also search'), findsOneWidget);
    await _tap(tester, _inDialog('Add 2 movies'));
    expect(harness.server.added.every((a) => a.$2.searchNow), isTrue);
    await harness.stop(tester);
  });

  testWidgets('a movie chosen for two folders is added once', (tester) async {
    final harness = await _open(tester);
    await _tap(tester, find.bySemanticsLabel('Change match for Sintel Copy'));
    await _tap(tester, find.text('Sintel (2010)').first);

    expect(find.text('Same movie as another folder'), findsOneWidget);
    expect(find.text('Add 2 movies'), findsOneWidget);
    await _tap(tester, find.text('Add 2 movies'));
    await _tap(tester, _inDialog('Add 2 movies'));

    expect(harness.server.added.map((a) => a.$3.name), [
      'Sintel (2010)',
      'Tears of Steel',
    ]);
    await harness.stop(tester);
  });

  testWidgets('a movie the library has cannot be ticked', (tester) async {
    final harness = await _open(tester);

    expect(_checkbox('Elephants Dream'), findsOneWidget);
    expect(
      tester.widget<Checkbox>(_checkbox('Elephants Dream')).onChanged,
      isNull,
    );
    await harness.stop(tester);
  });

  testWidgets('lists what was not added, and adds only those again', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      seed: (server) => server.addFailures['Tears of Steel'] = const Conflict(),
    );

    await _tap(tester, find.text('Add 2 movies'));
    await _tap(tester, _inDialog('Add 2 movies'));

    expect(find.text('Added'), findsOneWidget);
    expect(find.text('Not added'), findsOneWidget);
    expect(
      find.textContaining('This movie is already in the library'),
      findsOneWidget,
    );
    expect(find.text('1 added, 1 not added'), findsOneWidget);

    harness.server.addFailures.clear();
    await _tap(tester, find.text('Retry 1 not added'));
    expect(find.text('Add 1 movie?'), findsOneWidget);
    await _tap(tester, _inDialog('Add 1 movie'));

    expect(harness.server.added, hasLength(3));
    expect(harness.server.added.last.$3.name, 'Tears of Steel');
    expect(find.text('2 added, 0 not added'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('an unknown outcome reads the folders again', (tester) async {
    final harness = await _open(tester, seed: _unknownOutcome);
    final reads = harness.server.rootReads;

    await _tap(tester, find.text('Add 2 movies'));
    await _tap(tester, _inDialog('Add 2 movies'));

    expect(harness.server.rootReads, reads + 1);
    expect(harness.server.added, hasLength(2));
    expect(find.text('Added'), findsNothing);
    expect(find.text('Not listed any more'), findsOneWidget);
    expect(find.text('Not added'), findsOneWidget);
    expect(find.textContaining('0 added, 1 not added'), findsOneWidget);
    expect(
      find.textContaining('1 folder is not listed any more'),
      findsOneWidget,
    );
    expect(find.textContaining('It may have been added'), findsWidgets);
    expect(find.text('Retry 1 not added'), findsOneWidget);
    expect(
      tester.widget<Checkbox>(_checkbox('Sintel (2010)')).onChanged,
      isNull,
    );
    expect(
      find.bySemanticsLabel('Change match for Sintel (2010)'),
      findsNothing,
    );
    expect(
      find.bySemanticsLabel('Change match for Tears of Steel'),
      findsOneWidget,
    );
    await harness.stop(tester);
  });

  testWidgets('a guess cannot be ticked until a result is chosen', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(
      tester.widget<Checkbox>(_checkbox('Big Buck Bunny')).onChanged,
      isNull,
    );
    await tester.tap(_checkbox('Big Buck Bunny'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(_checked(tester, 'Big Buck Bunny'), isFalse);
    expect(find.text('Add 2 movies'), findsOneWidget);
    expect(find.textContaining('Use Change match to choose'), findsWidgets);
    await harness.stop(tester);
  });

  testWidgets('a failed add is not sent again by itself', (tester) async {
    final harness = await _open(
      tester,
      seed: (server) =>
          server.addFailures['Sintel (2010)'] = const OutcomeUnknown(),
    );

    await _tap(tester, find.text('Add 2 movies'));
    await _tap(tester, _inDialog('Add 2 movies'));
    await harness.settleAll(tester);

    expect(
      harness.server.added.where((a) => a.$3.name == 'Sintel (2010)'),
      hasLength(1),
    );
    await harness.stop(tester);
  });

  testWidgets('the Radarr page offers the import, worded for movies', (
    tester,
  ) async {
    final harness = await ImportHarness.start(
      tester,
      server: MovieImportServer(),
    );
    await harness.pump(
      tester,
      home: (id) => Scaffold(
        body: CustomScrollView(slivers: [MovieLinksBlock(instanceId: id)]),
      ),
    );

    expect(find.text('Import existing movies'), findsOneWidget);
    expect(find.text('Import existing series'), findsNothing);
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
          seed: (server) =>
              server.addFailures['Tears of Steel'] = const Conflict(),
        );
        await expectAccessibleThroughout(tester, pages: 200);

        await _tap(tester, find.text('Add 2 movies').last);
        expect(find.byType(AlertDialog), findsOneWidget);
        await expectAccessible(tester);
        await _tap(tester, _inDialog('Add 2 movies'));
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }

  for (final trueBlack in [false, true]) {
    testWidgets('a result that was not confirmed is accessible at 320 dp'
        '${trueBlack ? ', in true black' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await _open(
        tester,
        size: const Size(320, 640),
        textScale: 2,
        trueBlack: trueBlack,
        seed: _unknownOutcome,
      );
      await _tap(tester, find.text('Add 2 movies').last);
      await _tap(tester, _inDialog('Add 2 movies'));
      expect(harness.server.added, hasLength(2));

      await expectAccessibleThroughout(tester, pages: 200);
      semantics.dispose();
      await harness.stop(tester);
    });
  }
}
