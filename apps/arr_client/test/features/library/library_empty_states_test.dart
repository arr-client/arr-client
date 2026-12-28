library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/empty_state_checks.dart'
    hide buttonLabelled, expectButtonAtLeast48;
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';
import '../../text_fits.dart';
import 'empty_support.dart';
import 'library_screen_test.dart' show movie;

class _Spec {
  const _Spec({
    required this.name,
    required this.kind,
    required this.category,
    required this.empty,
    required this.stale,
    required this.add,
    required this.discover,
    required this.icon,
    this.importLabel,
    this.importKinds,
  });

  final String name;
  final MediaKind kind;
  final ModuleCategory category;
  final String empty;
  final String stale;
  final String add;
  final String discover;
  final IconData icon;
  final String? importLabel;
  final Set<MediaKind>? importKinds;

  bool get book => kind == MediaKind.book;

  MediaKind get moduleKind => book ? MediaKind.author : kind;

  List<String> get buttons => [add, ?importLabel, discover];
}

const _specs = [
  _Spec(
    name: 'series',
    kind: MediaKind.series,
    category: ModuleCategory.series,
    empty: 'Your series library is empty.',
    stale: 'Your series library was empty when it was last read.',
    add: 'Add a series',
    discover: 'Discover shows',
    icon: Icons.tv_outlined,
    importLabel: 'Import existing series',
    importKinds: {MediaKind.series},
  ),
  _Spec(
    name: 'movies',
    kind: MediaKind.movie,
    category: ModuleCategory.movies,
    empty: 'Your movie library is empty.',
    stale: 'Your movie library was empty when it was last read.',
    add: 'Add a movie',
    discover: 'Discover movies',
    icon: Icons.movie_outlined,
    importLabel: 'Import existing movies',
    importKinds: {MediaKind.movie},
  ),
  _Spec(
    name: 'artists',
    kind: MediaKind.artist,
    category: ModuleCategory.music,
    empty: 'Your music library is empty.',
    stale: 'Your music library was empty when it was last read.',
    add: 'Add an artist',
    discover: 'Discover music',
    icon: Icons.library_music_outlined,
    importLabel: 'Import existing artists',
    importKinds: {MediaKind.artist},
  ),
  _Spec(
    name: 'authors',
    kind: MediaKind.author,
    category: ModuleCategory.books,
    empty: 'Your author library is empty.',
    stale: 'Your author library was empty when it was last read.',
    add: 'Add an author',
    discover: 'Discover books',
    icon: Icons.person_outline,
  ),
  _Spec(
    name: 'books',
    kind: MediaKind.book,
    category: ModuleCategory.books,
    empty: 'Your book library is empty.',
    stale: 'Your book library was empty when it was last read.',
    add: 'Add a book',
    discover: 'Discover books',
    icon: Icons.menu_book_outlined,
  ),
];

const _note = 'Nothing is wrong.';

late FakeLibrary _library;
late FakeLibrary _shelf;

class _Scene {
  _Scene(this.app, this.id);

  final TestApp app;
  final String id;
}

Set<CapabilityKind> _offers({
  bool lookup = true,
  bool calendar = true,
  bool discovery = false,
}) => {
  CapabilityKind.library,
  if (calendar) CapabilityKind.calendar,
  if (lookup) CapabilityKind.lookup,
  if (discovery) CapabilityKind.discovery,
};

Future<_Scene> _start(
  WidgetTester tester,
  _Spec spec, {
  Size size = const Size(400, 900),
  bool lookup = true,
  bool calendar = true,
  bool discovery = false,
  bool shelved = true,
  bool seerr = true,
  bool importing = true,
  Cached<List<LibraryItem>>? cached,
  ServiceFailure? failure,
  Completer<void>? gate,
  bool open = true,
}) async {
  usePhone(tester, size);
  _shelf = FakeLibrary(itemKind: MediaKind.book);
  _library = spec.moduleKind == MediaKind.author && shelved
      ? Shelved(_shelf, itemKind: MediaKind.author)
      : FakeLibrary(itemKind: spec.kind);
  final target = spec.book ? _shelf : _library;
  target
    ..cached = cached
    ..failure = failure
    ..gate = gate;
  final module = ImportingModule(
    'lib-${spec.name}',
    offers: _offers(lookup: lookup, calendar: calendar, discovery: discovery),
    itemKind: spec.moduleKind,
    category: spec.category,
    library: (_) => _library,
    importKinds: importing ? spec.importKinds : null,
  );
  final other = seerrModule();
  final app = await TestApp.start(tester, modules: [module, other]);
  final id = await app.add(module, 'Home');
  if (seerr) await app.add(other, 'Seerr');
  if (open) {
    await app.pump(tester);
    await _show(tester, spec);
  }
  return _Scene(app, id);
}

Future<void> _show(WidgetTester tester, _Spec spec) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text('Library'),
    ),
  );
  await tester.pumpAndSettle();
  if (spec.book) {
    await tester.tap(find.widgetWithText(ChoiceChip, 'Books'));
    await tester.pumpAndSettle();
  }
}

Future<void> _again(WidgetTester tester, _Scene scene) async {
  await tester.tap(find.byTooltip('Refresh'));
  await tester.pumpAndSettle();
}

void main() {
  for (final spec in _specs) {
    group('an empty ${spec.name} library', () {
      testWidgets('says it is empty, that nothing is wrong, and offers steps', (
        tester,
      ) async {
        final scene = await _start(tester, spec);

        expect(find.text(spec.empty), findsOneWidget);
        expect(find.text(_note), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(EmptyStateBody),
            matching: find.byIcon(spec.icon),
          ),
          findsOneWidget,
        );
        expect(find.byType(StateMessage), findsNothing);
        for (final label in spec.buttons) {
          expect(buttonLabelled(label), findsOneWidget, reason: label);
        }
        expect(
          find.byType(FilledButton),
          findsOneWidget,
          reason: 'one primary action',
        );
        expect(
          tester.widget(buttonLabelled(spec.add)),
          isA<FilledButton>(),
          reason: 'adding comes first',
        );
        expectColourNotAlone(tester);
        for (final (label, icon) in [
          (spec.add, Icons.add_circle_outline),
          if (spec.importLabel case final label?)
            (label, Icons.playlist_add_outlined),
          (spec.discover, Icons.explore_outlined),
        ]) {
          expect(
            find.descendant(
              of: buttonLabelled(label),
              matching: find.byIcon(icon),
            ),
            findsOneWidget,
            reason: label,
          );
        }
        await scene.app.stop(tester);
      });

      testWidgets('the buttons are below the words and in order at 1.0', (
        tester,
      ) async {
        final scene = await _start(tester, spec);

        expectButtonsBelowWords(tester, spec.empty, spec.buttons);
        expectInOrder(tester, [
          find.text(spec.empty),
          find.text(_note),
          for (final label in spec.buttons) buttonLabelled(label),
        ]);
        await scene.app.stop(tester);
      });

      testWidgets('the buttons come before the words above 1.0 text', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.05;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final scene = await _start(tester, spec, size: const Size(400, 1600));

        expectButtonsAboveWords(tester, spec.empty, spec.buttons);
        expectInOrder(tester, [
          for (final label in spec.buttons) buttonLabelled(label),
          find.text(spec.empty),
          find.text(_note),
        ]);
        await scene.app.stop(tester);
      });

      testWidgets('every button is a real button of at least 48 dp', (
        tester,
      ) async {
        final scene = await _start(tester, spec);

        for (final label in spec.buttons) {
          expectButtonAtLeast48(tester, label);
        }
        await scene.app.stop(tester);
      });

      testWidgets('offers only what the service offers', (tester) async {
        final scene = await _start(
          tester,
          spec,
          lookup: false,
          calendar: false,
          seerr: false,
          importing: false,
        );

        expect(find.text(spec.empty), findsOneWidget);
        expect(find.text(_note), findsOneWidget);
        expect(buttonLabelled(spec.add), findsNothing);
        expect(buttonLabelled(spec.discover), findsNothing);
        if (spec.importLabel case final label?) {
          expect(buttonLabelled(label), findsNothing);
        }
        await scene.app.stop(tester);
      });

      testWidgets('a service that only discovers still offers Add', (
        tester,
      ) async {
        final scene = await _start(
          tester,
          spec,
          lookup: false,
          discovery: true,
          seerr: false,
          importing: false,
        );

        expect(buttonLabelled(spec.add), findsOneWidget);
        await scene.app.stop(tester);
      });

      testWidgets('Discover needs a Seerr for shows and movies only', (
        tester,
      ) async {
        final scene = await _start(tester, spec, seerr: false);

        final needsSeerr =
            spec.kind == MediaKind.series || spec.kind == MediaKind.movie;
        expect(
          buttonLabelled(spec.discover),
          needsSeerr ? findsNothing : findsOneWidget,
        );
        expect(buttonLabelled(spec.add), findsOneWidget);
        await scene.app.stop(tester);
      });

      testWidgets('Add opens the search', (tester) async {
        final scene = await _start(tester, spec);

        await tester.tap(buttonLabelled(spec.add));
        await tester.pumpAndSettle();

        expect(locationOf(tester), '/search');
        await scene.app.stop(tester);
      });

      testWidgets('Discover opens the discovery of the service', (
        tester,
      ) async {
        final scene = await _start(tester, spec);

        await tester.tap(buttonLabelled(spec.discover));
        await tester.pumpAndSettle();

        expect(locationOf(tester), '/service/${scene.id}/discover');
        await scene.app.stop(tester);
      });

      if (spec.importLabel case final label?) {
        testWidgets('Import opens the import of the service', (tester) async {
          final scene = await _start(tester, spec);

          await tester.tap(buttonLabelled(label));
          await tester.pumpAndSettle();

          expect(locationOf(tester), '/services/${scene.id}/import');
          await scene.app.stop(tester);
        });
      }

      testWidgets('an old empty read says only that, with no invitation', (
        tester,
      ) async {
        final scene = await _start(
          tester,
          spec,
          cached: Cached(const <LibraryItem>[], fetchedAt: DateTime.utc(2026)),
          failure: const Unreachable(),
        );

        expect(find.text(spec.stale), findsOneWidget);
        expect(find.text(spec.empty), findsNothing);
        expect(find.text(_note), findsNothing);
        expect(find.textContaining('wrong'), findsNothing);
        for (final label in spec.buttons) {
          expect(buttonLabelled(label), findsNothing, reason: label);
        }
        await scene.app.stop(tester);
      });

      testWidgets('a saved empty list being read again is not yet fresh', (
        tester,
      ) async {
        final gate = Completer<void>();
        final scene = await _start(
          tester,
          spec,
          cached: Cached(const <LibraryItem>[], fetchedAt: DateTime.utc(2026)),
          gate: gate,
          open: false,
        );
        await scene.app.pump(tester);
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Library'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        if (spec.book) {
          await tester.tap(find.widgetWithText(ChoiceChip, 'Books'));
          await tester.pump(const Duration(milliseconds: 200));
        }
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text(spec.stale), findsOneWidget);
        expect(find.text(spec.empty), findsNothing);
        expect(find.text(_note), findsNothing);
        for (final label in spec.buttons) {
          expect(buttonLabelled(label), findsNothing, reason: label);
        }
        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text(spec.empty), findsOneWidget);
        expect(find.text(spec.stale), findsNothing);
        await scene.app.stop(tester);
      });

      testWidgets('a read that is loading is no empty state', (tester) async {
        final gate = Completer<void>();
        final scene = await _start(tester, spec, gate: gate, open: false);
        await scene.app.pump(tester);
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Library'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        if (spec.book) {
          await tester.tap(find.widgetWithText(ChoiceChip, 'Books'));
          await tester.pump(const Duration(milliseconds: 200));
        }

        expect(find.text(spec.empty), findsNothing);
        expect(find.text(spec.stale), findsNothing);
        expect(find.text(_note), findsNothing);
        for (final label in spec.buttons) {
          expect(buttonLabelled(label), findsNothing, reason: label);
        }
        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text(spec.empty), findsOneWidget);
        await scene.app.stop(tester);
      });

      testWidgets('a failed read is no empty state', (tester) async {
        final scene = await _start(tester, spec, failure: const Unreachable());

        expect(find.text(spec.empty), findsNothing);
        expect(find.text(spec.stale), findsNothing);
        expect(find.text(_note), findsNothing);
        for (final label in spec.buttons) {
          expect(buttonLabelled(label), findsNothing, reason: label);
        }
        expect(find.text('Retry'), findsWidgets);
        await scene.app.stop(tester);
      });

      testWidgets('a refresh that fails keeps no invitation', (tester) async {
        final scene = await _start(tester, spec);
        expect(find.text(spec.empty), findsOneWidget);

        (spec.book ? _shelf : _library).failure = const Unreachable();
        await _again(tester, scene);

        expect(find.text(spec.empty), findsNothing);
        expect(find.text(_note), findsNothing);
        for (final label in spec.buttons) {
          expect(buttonLabelled(label), findsNothing, reason: label);
        }
        await scene.app.stop(tester);
      });

      group('at 320 dp', () {
        for (final scale in emptyTextScales) {
          testWidgets('fits at $scale times text in every theme', (
            tester,
          ) async {
            final semantics = tester.ensureSemantics();
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            final scene = await _start(
              tester,
              spec,
              size: const Size(narrowWidth, 640),
            );

            expectTextFits(find.text(spec.empty));
            expectTextFits(find.text(_note));
            for (final label in spec.buttons) {
              await tester.ensureVisible(buttonLabelled(label));
              await tester.pumpAndSettle();
              expectButtonOnScreen(tester, label, const Size(narrowWidth, 640));
              expectButtonAtLeast48(tester, label);
              expectTextFits(find.text(label));
            }
            await expectAccessible(tester);
            semantics.dispose();
            await scene.app.stop(tester);
          });
        }
      });
    });
  }

  group('a library that has items', () {
    testWidgets('filtered to nothing is not the empty library', (tester) async {
      final spec = _specs[1];
      usePhone(tester);
      _library = FakeLibrary(items: [movie('Heat')]);
      final module = ImportingModule(
        'lib-movies',
        offers: _offers(),
        category: ModuleCategory.movies,
        library: (_) => _library,
      );
      final app = await TestApp.start(tester, modules: [module]);
      final id = await app.add(module, 'Home');
      _library.items = [movie('Heat', instance: id)];
      await app.pump(tester);
      await open(tester, 'Library');

      await tester.enterText(find.byType(TextField).first, 'zzzz');
      await tester.pumpAndSettle();

      expect(find.text('Nothing matches these filters.'), findsOneWidget);
      expect(find.text('Clear filters'), findsOneWidget);
      expect(find.text(spec.empty), findsNothing);
      expect(find.text(_note), findsNothing);
      expect(buttonLabelled(spec.add), findsNothing);

      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('Heat'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('two services, one still reading, are no empty library', (
      tester,
    ) async {
      usePhone(tester);
      final libraries = {
        'Alpha': FakeLibrary(),
        'Beta': FakeLibrary()..gate = Completer<void>(),
      };
      final module = ImportingModule(
        'lib-movies',
        offers: _offers(),
        category: ModuleCategory.movies,
        library: (context) => libraries[context.instance.name]!,
      );
      final app = await TestApp.start(tester, modules: [module]);
      await app.add(module, 'Alpha');
      await app.add(module, 'Beta');
      await app.pump(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Library'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Your movie library is empty.'), findsNothing);
      expect(find.text(_note), findsNothing);

      libraries['Beta']!.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Your movie library is empty.'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('the steps come from the first service that offers them', (
      tester,
    ) async {
      usePhone(tester);
      _library = FakeLibrary();
      final plain = ImportingModule(
        'lib-plain',
        offers: {CapabilityKind.library},
        category: ModuleCategory.movies,
        library: (_) => _library,
      );
      final rich = ImportingModule(
        'lib-rich',
        offers: _offers(),
        category: ModuleCategory.movies,
        library: (_) => _library,
        importKinds: {MediaKind.movie},
      );
      final other = seerrModule();
      final app = await TestApp.start(tester, modules: [plain, rich, other]);
      await app.add(plain, 'Alpha');
      final id = await app.add(rich, 'Beta');
      await app.add(other, 'Seerr');
      await app.pump(tester);
      await open(tester, 'Library');

      expect(buttonLabelled('Add a movie'), findsOneWidget);
      expect(buttonLabelled('Import existing movies'), findsOneWidget);
      expect(buttonLabelled('Discover movies'), findsOneWidget);
      await tester.tap(buttonLabelled('Import existing movies'));
      await tester.pumpAndSettle();
      expect(locationOf(tester), '/services/$id/import');
      await app.stop(tester);
    });

    testWidgets('authors without shelves are offered no Discover', (
      tester,
    ) async {
      final spec = _specs[3];
      final scene = await _start(tester, spec, shelved: false);

      expect(find.text(spec.empty), findsOneWidget);
      expect(buttonLabelled(spec.add), findsOneWidget);
      expect(buttonLabelled(spec.discover), findsNothing);
      await scene.app.stop(tester);
    });

    testWidgets('movies import lists offer Discover without a Seerr', (
      tester,
    ) async {
      usePhone(tester);
      _library = FakeLibrary();
      final module = ImportingModule(
        'lib-movies',
        offers: _offers(),
        category: ModuleCategory.movies,
        library: (_) => _library,
        importLists: true,
      );
      final app = await TestApp.start(tester, modules: [module]);
      final id = await app.add(module, 'Home');
      await app.pump(tester);
      await open(tester, 'Library');

      expect(buttonLabelled('Discover movies'), findsOneWidget);
      await tester.tap(buttonLabelled('Discover movies'));
      await tester.pumpAndSettle();
      expect(locationOf(tester), '/service/$id/discover');
      await app.stop(tester);
    });

    testWidgets('an empty library has no Clear filters button', (tester) async {
      final scene = await _start(tester, _specs[1]);

      expect(find.text('Clear filters'), findsNothing);
      expect(find.text('Nothing matches these filters.'), findsNothing);
      await scene.app.stop(tester);
    });
  });
}
