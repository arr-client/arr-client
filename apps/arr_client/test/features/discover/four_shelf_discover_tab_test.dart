library;

import 'dart:ui' show Tristate;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/library_discover_tab.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/fake_library.dart';
import '../../app/support.dart';
import '../../text_fits.dart';
import 'books_discover_tab_mix_test.dart' show BooksModule;
import 'music_support.dart';
import 'support.dart' show FakeSonarrLookup;
import 'tab_support.dart';

class _ImportLists extends FakeSonarrLookup implements ImportListMovies {
  _ImportLists() {
    kinds = const {MediaKind.movie};
  }

  @override
  ServiceResult<ImportListMovieShelf> importListMovies() async =>
      const Ok(ImportListMovieShelf(movies: [], inLibrary: 0));
}

class _Films extends FakeModule {
  _Films()
    : super(
        'radarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.movies,
        itemKind: MediaKind.movie,
      );

  final lookup = _ImportLists();
  final films = FakeLibrary(itemKind: MediaKind.movie);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) => lookup,
      const (LibraryProvider) => films,
      _ => null,
    };
    return found as T?;
  }
}

class _Shows extends FakeModule {
  _Shows()
    : super(
        'sonarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.series,
        itemKind: MediaKind.series,
      );

  final shows = FakeLibrary(itemKind: MediaKind.series);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) =>
        FakeSonarrLookup()..kinds = const {MediaKind.series},
      const (LibraryProvider) => shows,
      _ => null,
    };
    return found as T?;
  }
}

class _Songs extends FakeModule {
  _Songs()
    : super(
        'lidarr',
        offers: const {CapabilityKind.library, CapabilityKind.lookup},
        category: ModuleCategory.music,
        itemKind: MediaKind.artist,
      );

  final libraries = <String, MusicDiscoverLibrary>{};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final library = libraries.putIfAbsent(
      context.instance.name,
      MusicDiscoverLibrary.new,
    );
    final Capability? found = switch (T) {
      const (LibraryProvider) => library,
      _ => null,
    };
    return found as T?;
  }
}

const _labels = ['Movies', 'Series', 'Music', 'Books'];

const _markers = {
  'Movies': 'From your import lists',
  'Series': 'Want trending shows and movies too?',
  'Music': 'Search for an artist to add',
  'Books': 'Next in your series',
};

Future<TabHarness> _open(
  WidgetTester tester, {
  required Set<String> shelves,
  Size size = const Size(400, 3200),
  double textScale = 1,
  bool trueBlack = false,
}) async {
  final films = _Films();
  final shows = _Shows();
  final songs = _Songs();
  final books = BooksModule();
  final home = await TabHarness.start(
    tester,
    permissions: const {},
    size: size,
    extra: [films, shows, songs, books],
  );
  await home.app.services.profiles.deleteInstance(home.instanceId);
  if (shelves.contains('Movies')) await home.app.add(films, 'Films');
  if (shelves.contains('Series')) await home.app.add(shows, 'Shows');
  if (shelves.contains('Music')) await home.app.add(songs, 'Songs');
  if (shelves.contains('Books')) await home.app.add(books, 'Reads');
  await home.pump(tester, textScale: textScale, trueBlack: trueBlack);
  return home;
}

Finder get _chips => find.byWidgetPredicate(
  (widget) =>
      widget is ChoiceChip &&
      widget.label is Text &&
      _labels.contains((widget.label as Text).data),
);

Finder _chip(String label) =>
    find.descendant(of: _chips, matching: find.text(label));

bool _isSelected(WidgetTester tester, String label) =>
    tester
        .getSemantics(_chip(label))
        .getSemanticsData()
        .flagsCollection
        .isSelected ==
    Tristate.isTrue;

Finder get _scrollable => find
    .descendant(
      of: find.byType(DiscoverBrowse),
      matching: find.byType(Scrollable),
    )
    .first;

Future<void> _settle(WidgetTester tester, TabHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.stop(tester);
}

void _expectOnly(String shelf) {
  for (final entry in _markers.entries) {
    expect(
      find.text(entry.value),
      entry.key == shelf ? findsOneWidget : findsNothing,
      reason: entry.key,
    );
  }
}

void main() {
  testWidgets('four shelves give a Movies, Series, Music and Books choice that '
      'opens on Movies', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, shelves: _labels.toSet());

    expect(_chips, findsNWidgets(4));
    expect(
      find.byWidgetPredicate((widget) => widget is SegmentedButton),
      findsNothing,
    );
    _expectOnly('Movies');
    for (final label in _labels) {
      expect(_isSelected(tester, label), label == 'Movies', reason: label);
    }
    expect(find.byIcon(Icons.check), findsOneWidget);
    semantics.dispose();
    await _settle(tester, home);
  });

  testWidgets('each chip shows its own shelf and says it is selected', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, shelves: _labels.toSet());

    for (final label in ['Series', 'Music', 'Books', 'Movies', 'Books']) {
      await tester.tap(_chip(label));
      await tester.pumpAndSettle();
      _expectOnly(label);
      for (final other in _labels) {
        expect(_isSelected(tester, other), other == label, reason: other);
      }
      expect(find.byIcon(Icons.check), findsOneWidget);
    }
    semantics.dispose();
    await _settle(tester, home);
  });

  testWidgets('Series and Books alone open on Series, the first that applies', (
    tester,
  ) async {
    final home = await _open(tester, shelves: {'Series', 'Books'});

    expect(_chips, findsNWidgets(2));
    expect(_chip('Movies'), findsNothing);
    expect(_chip('Music'), findsNothing);
    _expectOnly('Series');
    expect(_isSelected(tester, 'Series'), isTrue);
    await tester.tap(_chip('Books'));
    await tester.pumpAndSettle();
    _expectOnly('Books');
    await _settle(tester, home);
  });

  testWidgets('Series and Music alone open on Series', (tester) async {
    final home = await _open(tester, shelves: {'Series', 'Music'});

    expect(_chips, findsNWidgets(2));
    _expectOnly('Series');
    await _settle(tester, home);
  });

  testWidgets('Music and Books alone open on Music', (tester) async {
    final home = await _open(tester, shelves: {'Music', 'Books'});

    expect(_chips, findsNWidgets(2));
    _expectOnly('Music');
    await _settle(tester, home);
  });

  testWidgets('the four-way choice starts again on Movies when the profile '
      'changes', (tester) async {
    final home = await _open(tester, shelves: _labels.toSet());
    await tester.tap(_chip('Books'));
    await tester.pumpAndSettle();
    _expectOnly('Books');

    final lidarr = home.app.services.registry.scope!
        .providers(CapabilityKind.library)
        .map((entry) => entry.$1)
        .firstWhere(
          (active) => active.module.descriptor.category == ModuleCategory.music,
        );
    await home.app.services.profiles.deleteInstance(lidarr.instance.id);
    await tester.pumpAndSettle();

    expect(_chips, findsNWidgets(3));
    expect(_isSelected(tester, 'Movies'), isTrue);
    expect(_isSelected(tester, 'Books'), isFalse);
    _expectOnly('Movies');
    await _settle(tester, home);
  });

  testWidgets('a picked shelf that goes away under the same key falls back to '
      'the first shelf offered', (tester) async {
    final home = await _open(tester, shelves: _labels.toSet());
    final ids = <ModuleCategory, String>{
      for (final (active, _) in home.app.services.registry.scope!.providers(
        CapabilityKind.library,
      ))
        active.module.descriptor.category: active.instance.id,
    };
    Widget host({String? shows}) => ProviderScope(
      overrides: [appServicesProvider.overrideWithValue(home.app.services)],
      child: MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: LibraryDiscoverTab(
            key: const ValueKey('same'),
            moviesId: ids[ModuleCategory.movies],
            showsId: shows,
            musicId: ids[ModuleCategory.music],
            booksId: ids[ModuleCategory.books],
          ),
        ),
      ),
    );

    await tester.pumpWidget(host(shows: ids[ModuleCategory.series]));
    await tester.pumpAndSettle();
    await tester.tap(_chip('Series'));
    await tester.pumpAndSettle();
    _expectOnly('Series');

    await tester.pumpWidget(host());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(_chip('Series'), findsNothing);
    expect(_isSelected(tester, 'Movies'), isTrue);
    _expectOnly('Movies');
    await _settle(tester, home);
  });

  testWidgets('one shelf has no choice', (tester) async {
    final home = await _open(tester, shelves: {'Series'});

    expect(_chips, findsNothing);
    _expectOnly('Series');
    await _settle(tester, home);
  });

  testWidgets('the choice starts again on the first shelf when the shelf '
      'picked goes away', (tester) async {
    final home = await _open(tester, shelves: _labels.toSet());
    await tester.tap(_chip('Series'));
    await tester.pumpAndSettle();
    _expectOnly('Series');

    final sonarr = home.app.services.registry.scope!
        .providers(CapabilityKind.library)
        .map((entry) => entry.$1)
        .firstWhere(
          (active) =>
              active.module.descriptor.category == ModuleCategory.series,
        );
    await home.app.services.profiles.deleteInstance(sonarr.instance.id);
    await tester.pumpAndSettle();

    expect(_chips, findsNWidgets(3));
    expect(_chip('Series'), findsNothing);
    expect(_isSelected(tester, 'Movies'), isTrue);
    _expectOnly('Movies');
    await _settle(tester, home);
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the four-way choice fits 320 x 640 from 100% to 300% text, '
        'wraps and each shelf is accessible, $name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        shelves: _labels.toSet(),
        size: const Size(320, 640),
        trueBlack: black,
      );

      var wrapped = false;
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        await home.pump(tester, textScale: scale, trueBlack: black);
        expect(tester.takeException(), isNull);
        final tops = <double>{};
        for (final label in _labels) {
          final rect = tester.getRect(
            find.ancestor(of: _chip(label), matching: find.byType(ChoiceChip)),
          );
          expect(rect.left, greaterThanOrEqualTo(0), reason: label);
          expect(rect.right, lessThanOrEqualTo(320), reason: label);
          expect(rect.height, greaterThanOrEqualTo(48), reason: label);
          expectTextFits(_chip(label));
          tops.add(rect.top);
        }
        if (tops.length > 1) wrapped = true;
      }
      expect(wrapped, isTrue);

      await home.pump(tester, trueBlack: black);
      for (final label in _labels) {
        await tester.tap(_chip(label));
        await tester.pumpAndSettle();
        await expectAccessibleThroughout(
          tester,
          scrollable: _scrollable,
          bothThemes: false,
        );
      }
      semantics.dispose();
      await _settle(tester, home);
    });
  }
}
