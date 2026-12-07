library;

import 'dart:async';

import 'package:arr_client/features/import_existing/import_controller.dart';
import 'package:arr_client/features/import_existing/import_pick_screen.dart';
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

Finder _inDialog(String text) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

Finder _choice(String title) => find
    .descendant(
      of: find.descendant(
        of: find.byType(ChooseMatchScreen),
        matching: find.byType(InkWell),
      ),
      matching: find.text(title),
    )
    .first;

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
  final server = MusicImportServer();
  seed?.call(server);
  final harness = await ImportHarness.start(tester, size: size, server: server);
  await harness.pump(tester, textScale: textScale, trueBlack: trueBlack);
  return harness;
}

void main() {
  testWidgets('says artists, and lists the unmapped folders', (tester) async {
    final harness = await _open(tester);

    expect(find.text('Import existing artists'), findsOneWidget);
    expect(find.textContaining('Lidarr has no artist'), findsOneWidget);
    expect(find.text('Options for every artist you add'), findsOneWidget);
    expect(find.text('6 folders in /data/music'), findsOneWidget);
    expect(find.text('Import existing series'), findsNothing);
    expect(find.text('Import existing movies'), findsNothing);
    expect(find.text('Matched'), findsNWidgets(2));
    expect(find.text('Metadata profile'), findsOneWidget);
    expect(harness.server.searched, hasLength(6));
    await harness.stop(tester);
  });

  testWidgets('only artists are matched, never an album of the same name', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(_checked(tester, 'Portishead'), isTrue);
    expect(_checked(tester, 'Radiohead'), isTrue);
    expect(find.text('No match'), findsOneWidget);
    expect(_checkbox('Zzqx Band'), findsOneWidget);
    expect(tester.widget<Checkbox>(_checkbox('Zzqx Band')).onChanged, isNull);
    await harness.stop(tester);
  });

  testWidgets('several artists of one name are never ticked', (tester) async {
    final harness = await _open(tester);

    expect(_checked(tester, 'Nirvana'), isFalse);
    expect(_checked(tester, 'Portishead Live'), isFalse);
    expect(find.text('Check this match'), findsNWidgets(2));
    expect(
      find.text(
        'Several artists could match. Use Change match to choose the right '
        'one before it can be added.',
      ),
      findsNWidgets(2),
    );
    expect(find.text('Add 2 artists'), findsOneWidget);

    await _tap(tester, find.text('Select matched'));

    expect(_checked(tester, 'Nirvana'), isFalse);
    expect(find.text('Add 2 artists'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a folder can be settled by choosing an artist', (tester) async {
    final harness = await _open(tester);

    await _tap(tester, find.bySemanticsLabel('Change match for Nirvana'));
    expect(find.text('Choose an artist'), findsOneWidget);
    expect(find.text('Search for an artist'), findsOneWidget);
    await _tap(tester, _choice('Nirvana'));

    expect(find.text('Your choice'), findsOneWidget);
    expect(_checked(tester, 'Nirvana'), isTrue);
    expect(find.text('Add 3 artists'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a search by hand lists artists only', (tester) async {
    final harness = await _open(tester);
    harness.server.lookups['Portishead'] = [
      album('Portishead', mbid: 'album-1'),
      artist('Portishead', mbid: 'artist-1'),
    ];

    await _tap(tester, find.bySemanticsLabel('Change match for Zzqx Band'));
    await tester.enterText(find.byType(TextField), 'Portishead');
    await _tap(tester, find.text('Search').last);

    expect(find.text('Somebody'), findsNothing);
    expect(find.text('Portishead'), findsWidgets);
    expect(harness.server.searched.last, 'Portishead');
    await harness.stop(tester);
  });

  testWidgets('an artist the library has cannot be ticked', (tester) async {
    final harness = await _open(tester);

    expect(_checkbox('Massive Attack'), findsOneWidget);
    expect(
      tester.widget<Checkbox>(_checkbox('Massive Attack')).onChanged,
      isNull,
    );
    expect(find.text('Already in library'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('writes nothing until the count is confirmed', (tester) async {
    final harness = await _open(tester);

    await _tap(tester, find.text('Add 2 artists'));

    expect(find.text('Add 2 artists?'), findsOneWidget);
    expect(
      find.textContaining('Nothing is moved, copied, renamed or deleted'),
      findsOneWidget,
    );
    expect(find.textContaining('Lidarr will scan each folder'), findsOneWidget);
    expect(harness.server.added, isEmpty);
    await _tap(tester, find.text('Cancel'));
    expect(harness.server.added, isEmpty);
    await harness.stop(tester);
  });

  testWidgets('adds each confirmed folder as an artist pointing at it', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _tap(tester, find.text('Add 2 artists'));
    await _tap(tester, _inDialog('Add 2 artists'));

    final added = harness.server.added;
    expect(added.map((a) => a.$3.path), [
      '/data/music/Portishead',
      '/data/music/Radiohead',
    ]);
    expect(added.map((a) => a.$1.externalIds.musicBrainzId), [
      'artist-1',
      'artist-3',
    ]);
    for (final (candidate, choices, _) in added) {
      expect(candidate.kind, MediaKind.artist);
      expect(choices.rootFolderId, 1);
      expect(choices.qualityProfileId, 3);
      expect(choices.metadataProfileId, 5);
      expect(choices.monitorOptionId, 'all');
      expect(choices.monitorNewItemsId, 'all');
      expect(choices.searchNow, isFalse);
    }
    expect(find.text('Added'), findsNWidgets(2));
    expect(find.text('2 added, 0 not added'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('the choices of the form apply to every artist', (tester) async {
    final harness = await _open(tester);
    await _tap(tester, find.text('Search for it now'));

    await _tap(tester, find.text('Add 2 artists'));

    expect(
      find.textContaining('Lidarr will also search for the missing albums'),
      findsOneWidget,
    );
    await _tap(tester, _inDialog('Add 2 artists'));
    expect(harness.server.added.every((a) => a.$2.searchNow), isTrue);
    await harness.stop(tester);
  });

  testWidgets('an artist chosen for two folders is added once', (tester) async {
    final harness = await _open(tester);
    await _tap(
      tester,
      find.bySemanticsLabel('Change match for Portishead Live'),
    );
    await _tap(tester, _choice('Portishead'));

    expect(find.text('Same artist as another folder'), findsOneWidget);
    expect(find.text('Add 2 artists'), findsOneWidget);
    await _tap(tester, find.text('Add 2 artists'));
    await _tap(tester, _inDialog('Add 2 artists'));

    expect(harness.server.added.map((a) => a.$3.name), [
      'Portishead',
      'Radiohead',
    ]);
    await harness.stop(tester);
  });

  testWidgets('says how many were added and which failed, and why', (
    tester,
  ) async {
    final harness = await _open(
      tester,
      seed: (server) => server.addFailures['Radiohead'] = const Conflict(),
    );

    await _tap(tester, find.text('Add 2 artists'));
    await _tap(tester, _inDialog('Add 2 artists'));

    expect(find.text('1 added, 1 not added'), findsOneWidget);
    expect(find.text('Not added'), findsOneWidget);
    expect(
      find.text(
        'This artist is already in the library, or the folder is no longer '
        'free.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry 1 not added'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('an unknown outcome reads the folders again', (tester) async {
    final harness = await _open(
      tester,
      seed: (server) {
        server
          ..addFailures['Radiohead'] = const OutcomeUnknown()
          ..onAdd = (folder) {
            if (folder.name == 'Radiohead') {
              server.roots = [
                ImportRoot(
                  id: 1,
                  path: '/data/music',
                  accessible: true,
                  folders: [
                    for (final f in server.roots.first.folders)
                      if (f.name != folder.name) f,
                  ],
                ),
              ];
            }
          };
      },
    );
    final reads = harness.server.rootReads;

    await _tap(tester, find.text('Add 2 artists'));
    await _tap(tester, _inDialog('Add 2 artists'));

    expect(harness.server.rootReads, reads + 1);
    expect(find.text('Not listed any more'), findsOneWidget);
    expect(find.text('Added'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('a second add while one runs sends nothing more', (tester) async {
    final harness = await _open(tester);
    harness.server.addGate = Completer<void>();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ImportExistingScreen)),
    );
    final controller = container.read(importProvider(harness.id).notifier);

    final first = controller.addSelected(confirmedCount: 2);
    await tester.pump();
    final second = controller.addSelected(confirmedCount: 1);
    await tester.pump();
    harness.server.addGate!.complete();
    await first;
    await second;
    await tester.pumpAndSettle();

    expect(harness.server.added, hasLength(2));
    await harness.stop(tester);
  });

  testWidgets('a failed add is not sent again by itself', (tester) async {
    final harness = await _open(
      tester,
      seed: (server) => server.addFailures['Portishead'] = const Unreachable(),
    );

    await _tap(tester, find.text('Add 2 artists'));
    await _tap(tester, _inDialog('Add 2 artists'));
    await tester.pump(const Duration(seconds: 30));

    expect(
      harness.server.added.where((a) => a.$3.name == 'Portishead'),
      hasLength(1),
    );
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
          seed: (server) => server.addFailures['Radiohead'] = const Conflict(),
        );
        await expectAccessibleThroughout(tester, pages: 200);

        await _tap(tester, find.text('Add 2 artists').last);
        expect(find.byType(AlertDialog), findsOneWidget);
        await expectAccessible(tester);
        await _tap(tester, _inDialog('Add 2 artists'));
        await expectAccessibleThroughout(tester, pages: 200);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }
}
