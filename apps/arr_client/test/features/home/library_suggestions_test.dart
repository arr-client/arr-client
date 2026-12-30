library;

import 'dart:async';

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/home/library_suggestions.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../app/navigation_test.dart' show usePhone;
import '../../app/support.dart';
import '../../text_fits.dart';
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Movie _movie(
  String instance,
  int id,
  String title, {
  ItemState state = ItemState.downloaded,
  List<MediaImage> images = const [],
}) => Movie(
  ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: state,
  images: images,
);

Album _album(String instance, int id, String title) => Album(
  ref: ItemRef(instanceId: instance, kind: MediaKind.album, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
);

Artist _artist(String instance, int id, String title) => Artist(
  ref: ItemRef(instanceId: instance, kind: MediaKind.artist, remoteId: id),
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.downloaded,
);

ServiceAnswer<SavedItem> _answer(
  String id,
  List<LibraryItem> items, {
  DateTime? readAt,
}) => ServiceAnswer(
  instanceId: id,
  name: id,
  loading: false,
  value: [for (final item in items) (item: item, readAt: readAt ?? noon)],
);

class _CountingLibrary extends FakeLibrary {
  _CountingLibrary() : super(items: <LibraryItem>[]);

  var saved = 0;

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() {
    saved++;
    return super.cachedList();
  }
}

List<String> _titles(LibrarySuggestions picks) => [
  for (final entry in picks.entries) entry.value.title,
];

void _held(
  HomeHarness home,
  int count, {
  List<MediaImage>? images,
  DateTime? readAt,
  bool saved = true,
  List<LibraryItem> extra = const [],
}) {
  final id = home.ids['Films']!;
  final items = [
    for (var i = 1; i <= count; i++)
      _movie(id, i, 'Held Film $i', images: images ?? const []),
    ...extra,
  ];
  final library = home.server('Films').library..items.addAll(items);
  if (saved) library.cached = Cached(items, fetchedAt: readAt ?? noon);
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  double? textScale,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  Set<CapabilityKind> offers = _offers,
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: offers,
  );
  seed?.call(home);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Finder _suggested() => find.byWidgetPredicate(
  (widget) =>
      widget is PosterCard &&
      widget.key is ValueKey &&
      (widget.key! as ValueKey).value is (String, String, ItemRef),
  skipOffstage: false,
);

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  group('logic', () {
    final many = [for (var i = 1; i <= 40; i++) _movie('a', i, 'Film $i')];

    test('is the same list for the same day however the answers come', () {
      final first = librarySuggestions([_answer('a', many)], 20600);
      final again = librarySuggestions([_answer('a', many)], 20600);
      final reversed = librarySuggestions([
        _answer('a', many.reversed.toList()),
      ], 20600);

      expect(_titles(first), _titles(again));
      expect(_titles(first), _titles(reversed));
    });

    test('is another list on another day', () {
      final today = librarySuggestions([_answer('a', many)], 20600);
      final tomorrow = librarySuggestions([_answer('a', many)], 20601);

      expect(_titles(today), isNot(_titles(tomorrow)));
    });

    test('is a shuffle, not the first titles in order', () {
      final picks = _titles(librarySuggestions([_answer('a', many)], 20600));

      expect(librarySuggestionLimit, 12);
      expect(picks, hasLength(12));
      expect(picks.toSet(), hasLength(12));
      expect(picks, isNot([for (var i = 1; i <= 12; i++) 'Film $i']));
    });

    test('keeps only what is held', () {
      final picks = librarySuggestions([
        _answer('a', [
          _movie('a', 1, 'Have'),
          _movie('a', 2, 'Part', state: ItemState.partial),
          _movie('a', 3, 'Missing', state: ItemState.missing),
          _movie('a', 4, 'Coming', state: ItemState.unreleased),
          _movie('a', 5, 'Loose', state: ItemState.unmonitored),
          _movie('a', 6, 'Busy', state: ItemState.downloading),
        ]),
      ], 1);

      expect(_titles(picks)..sort(), ['Have', 'Part']);
    });

    test('merges services and reads nothing from an unread one', () {
      final picks = librarySuggestions([
        _answer('a', [_movie('a', 1, 'One')]),
        _answer('b', [_movie('b', 1, 'Two')]),
        const ServiceAnswer<SavedItem>(
          instanceId: 'c',
          name: 'c',
          loading: false,
          failure: Unreachable(),
        ),
      ], 1);

      expect(_titles(picks)..sort(), ['One', 'Two']);
      expect({for (final e in picks.entries) e.instanceId}, {'a', 'b'});
    });

    test('has nothing before a read and for an empty library', () {
      expect(librarySuggestions(null, 1).entries, isEmpty);
      expect(librarySuggestions(const [], 1).entries, isEmpty);
      expect(librarySuggestions([_answer('a', const [])], 1).entries, isEmpty);
    });

    test('offers covers only when no poster title is held', () {
      final covers = librarySuggestions([
        _answer('a', [_album('a', 1, 'Moon'), _artist('a', 2, 'Band')]),
      ], 1);
      final both = librarySuggestions([
        _answer('a', [_album('a', 1, 'Moon'), _movie('a', 3, 'Film')]),
      ], 1);

      expect(covers.square, isTrue);
      expect(_titles(covers)..sort(), ['Band', 'Moon']);
      expect(both.square, isFalse);
      expect(_titles(both), ['Film']);
    });

    test('offers no seasons, episodes or authors', () {
      final picks = librarySuggestions([
        _answer('a', [
          Author(
            ref: const ItemRef(
              instanceId: 'a',
              kind: MediaKind.author,
              remoteId: 1,
            ),
            title: 'Writer',
            sortTitle: 'Writer',
            monitored: true,
            state: ItemState.downloaded,
          ),
        ]),
      ], 1);

      expect(picks.entries, isEmpty);
    });
  });

  group('Home on a quiet day', () {
    testWidgets('suggests held titles from the library, each a poster that '
        'opens its page', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        seed: (home) => _held(
          home,
          5,
          extra: [
            _movie(
              home.ids['Films']!,
              99,
              'Not Held',
              state: ItemState.missing,
            ),
          ],
        ),
      );

      expect(find.text('From your library'), findsOneWidget);
      expect(_suggested(), findsNWidgets(5));
      expect(find.text('Not Held', skipOffstage: false), findsNothing);
      expect(find.textContaining('Read at'), findsNothing);
      expect(
        home.server('Films').library.listed,
        0,
        reason: 'the library is not listed from the network for Home',
      );
      expect(find.text('A quiet day'), findsNothing);
      expect(find.textContaining('Recommended'), findsNothing);
      expect(find.textContaining('watched'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'^Held Film \d.*1 of 5$')),
        findsOneWidget,
      );

      await tester.tap(_suggested().first);
      await tester.pumpAndSettle();
      expect(location(tester), isNot('/'));
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('a suggestion carries the tag of its title page', (
      tester,
    ) async {
      final home = await _open(tester, seed: (home) => _held(home, 3));

      final cards = tester.widgetList<PosterCard>(_suggested()).toList();
      expect(cards, isNotEmpty);
      for (final card in cards) {
        final (_, _, ref) =
            (card.key! as ValueKey).value as (String, String, ItemRef);
        expect(card.heroTag, ('title-poster', ref));
      }
      expect(find.byType(Hero), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('keeps the calendar link beside the suggestions', (
      tester,
    ) async {
      final home = await _open(tester, seed: (home) => _held(home, 3));

      expect(find.widgetWithText(TextButton, 'Open calendar'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Open calendar'));
      await tester.pumpAndSettle();
      expect(location(tester), '/calendar');
      await _finish(tester, home);
    });

    testWidgets('the same day shows the same titles in the same order after '
        'a refresh', (tester) async {
      final home = await _open(tester, seed: (home) => _held(home, 30));
      List<String> shown() => [
        for (final card in tester.widgetList<PosterCard>(_suggested()))
          card.title,
      ];
      final before = shown();

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(before, hasLength(greaterThan(3)));
      expect(shown(), before);
      await _finish(tester, home);
    });

    testWidgets('another day shows other titles', (tester) async {
      final first = await _open(tester, seed: (home) => _held(home, 30));
      final today = [
        for (final card in tester.widgetList<PosterCard>(_suggested()))
          card.title,
      ];
      await _finish(tester, first);

      final second = await _open(
        tester,
        seed: (home) {
          _held(home, 30);
          home.now = DateTime(2026, 11, 27, 12);
        },
      );
      final tomorrow = [
        for (final card in tester.widgetList<PosterCard>(_suggested()))
          card.title,
      ];

      expect(tomorrow, isNot(today));
      await _finish(tester, second);
    });

    testWidgets('a rail with titles does not say nothing is here', (
      tester,
    ) async {
      final home = await _open(tester, seed: (home) => _held(home, 2));

      expect(find.text('A quiet day'), findsNothing);
      expect(find.textContaining('Nothing airs'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('with an empty library says so kindly, with no poster', (
      tester,
    ) async {
      final home = await _open(tester);

      expect(find.text('A quiet day'), findsOneWidget);
      expect(
        find.textContaining('The calendar shows what is coming.'),
        findsOneWidget,
      );
      expect(find.text('From your library'), findsNothing);
      expect(_suggested(), findsNothing);
      expect(find.widgetWithText(TextButton, 'Open calendar'), findsOneWidget);
      expect(find.text('Your services'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('with only unheld titles says the quiet day, not a rail', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) => _held(
          home,
          0,
          extra: [
            _movie(
              home.ids['Films']!,
              1,
              'Wanted Film',
              state: ItemState.missing,
            ),
          ],
        ),
      );

      expect(find.text('A quiet day'), findsOneWidget);
      expect(find.text('Wanted Film', skipOffstage: false), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('points at Discover when Discover is offered', (tester) async {
      final home = await _open(
        tester,
        offers: {..._offers, CapabilityKind.discovery},
        seed: (home) => _held(home, 3),
      );

      final button = find.widgetWithText(OutlinedButton, 'Look in Discover');
      expect(button, findsOneWidget);
      expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
      await _finish(tester, home);
    });

    testWidgets('names Discover in the line of an empty library when it is '
        'offered, and has no button when it is not', (tester) async {
      final offered = await _open(
        tester,
        offers: {..._offers, CapabilityKind.discovery},
      );
      expect(find.textContaining('Discover has something new'), findsOne);
      expect(find.widgetWithText(OutlinedButton, 'Look in Discover'), findsOne);
      await _finish(tester, offered);

      final absent = await _open(tester);
      expect(find.textContaining('Discover'), findsNothing);
      expect(
        find.widgetWithText(OutlinedButton, 'Look in Discover'),
        findsNothing,
      );
      await _finish(tester, absent);
    });

    testWidgets('does not suggest from the saved library while the rails have '
        'titles, reading it once for Explore, and suggests on a quiet '
        'day', (tester) async {
      final busy = _CountingLibrary();
      final home = await _open(
        tester,
        seed: (home) {
          home.server('Films').library = busy;
          _held(home, 3);
          home.imported('Films', 'Fresh Film', DateTime(2026, 11, 26, 9));
        },
      );

      expect(find.text('From your library'), findsNothing);
      expect(busy.saved, 1);
      expect(busy.listed, 0);
      await _finish(tester, home);

      final quiet = _CountingLibrary();
      final other = await _open(
        tester,
        seed: (home) {
          home.server('Films').library = quiet;
          _held(home, 3);
        },
      );
      expect(find.text('From your library'), findsOneWidget);
      expect(quiet.saved, greaterThan(0));
      await _finish(tester, other);
    });

    testWidgets('a library of albums shows square covers', (tester) async {
      final home = await _open(
        tester,
        seed: (home) {
          final id = home.ids['Films']!;
          home.server('Films').library.cached = Cached([
            _album(id, 1, 'Moon'),
            _album(id, 2, 'Sun'),
            _artist(id, 3, 'Band'),
          ], fetchedAt: noon);
        },
      );

      final cards = tester.widgetList<PosterCard>(_suggested()).toList();
      expect(cards, hasLength(3));
      expect(cards.every((card) => card.square), isTrue);
      expect(tester.widget<PosterRail>(find.byType(PosterRail)).square, isTrue);
      await _finish(tester, home);
    });

    testWidgets('a library of films shows tall posters', (tester) async {
      final home = await _open(tester, seed: (home) => _held(home, 3));

      final cards = tester.widgetList<PosterCard>(_suggested()).toList();
      expect(cards, hasLength(3));
      expect(cards.any((card) => card.square), isFalse);
      expect(
        tester.widget<PosterRail>(find.byType(PosterRail)).square,
        isFalse,
      );
      await _finish(tester, home);
    });

    testWidgets('hides Open calendar when no service is enabled', (
      tester,
    ) async {
      usePhone(tester, const Size(400, 3600));
      final app = await TestApp.start(tester);
      await app.add(movies, 'Films', enabled: false);
      await app.pump(tester);

      expect(find.text('A quiet day'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Open calendar'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a library read more than a day ago says when', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _held(home, 3, readAt: DateTime(2026, 11, 22, 20, 4)),
      );

      expect(find.text('From your library'), findsOneWidget);
      expect(find.textContaining('Read at'), findsOneWidget);
      expect(find.textContaining('could not read every service'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('artwork off asks for no image', (tester) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        spy: spy,
        artwork: false,
        seed: (home) => _held(home, 4, images: _poster('held')),
      );

      expect(_suggested(), findsNWidgets(4));
      expect(spy.served, isEmpty);
      expect(find.byType(Image, skipOffstage: false), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('artwork on shows the poster of a suggestion', (tester) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        spy: spy,
        seed: (home) => _held(home, 2, images: _poster('held')),
      );

      expect(
        spy.served,
        contains(Uri.parse('https://images.invalid/held.jpg')),
      );
      await _finish(tester, home);
    });
  });

  group('Home on a quiet day when a service did not answer', () {
    void down(HomeHarness home) {
      home.server('Films').failure = const Unreachable();
      home.server('Shows').failure = const Unreachable();
    }

    testWidgets('says it calmly with Retry and no alarm', (tester) async {
      final home = await _open(tester, seed: down);

      expect(
        find.textContaining('Home could not read every service just now.'),
        findsOneWidget,
      );
      expect(find.text('A service did not answer'), findsNothing);
      expect(find.textContaining('Could not read what to show'), findsNothing);
      expect(find.text('A quiet day'), findsNothing);
      expect(find.byType(MaterialBanner), findsNothing);
      expect(find.byIcon(Icons.cloud_off), findsWidgets);
      final retry = find.widgetWithText(TextButton, 'Retry');
      expect(retry, findsOneWidget);
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
      expect(find.text('From your library'), findsNothing);
      expect(find.widgetWithText(TextButton, 'Open calendar'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('Retry reads again and the quiet line goes when it works', (
      tester,
    ) async {
      final home = await _open(tester, seed: down);
      final reads = home.server('Films').eventReads;

      home.server('Films').failure = null;
      home.server('Shows').failure = null;
      await tester.tap(find.widgetWithText(TextButton, 'Retry'));
      await tester.pumpAndSettle();

      expect(home.server('Films').eventReads, greaterThan(reads));
      expect(find.textContaining('could not read every service'), findsNothing);
      expect(find.text('A quiet day'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('keeps the library titles it read before, and says when', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) {
          _held(home, 4);
          down(home);
        },
      );

      expect(_suggested(), findsNWidgets(4));
      expect(find.text('From your library'), findsOneWidget);
      expect(find.textContaining('Read at'), findsWidgets);
      expect(find.textContaining('could not read every service'), findsOne);
      expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
      expect(find.byType(MaterialBanner), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('Retry reads the saved library again', (tester) async {
      final counting = _CountingLibrary();
      final home = await _open(
        tester,
        seed: (home) {
          home.server('Films').library = counting;
          _held(home, 4);
          down(home);
        },
      );
      final before = counting.saved;
      expect(before, greaterThan(0));

      await tester.tap(find.widgetWithText(TextButton, 'Retry'));
      await tester.pumpAndSettle();

      expect(counting.saved, greaterThan(before));
      await _finish(tester, home);
    });

    testWidgets('pull to refresh reads the saved library again', (
      tester,
    ) async {
      final counting = _CountingLibrary();
      final home = await _open(
        tester,
        seed: (home) {
          home.server('Films').library = counting;
          _held(home, 4);
          down(home);
        },
      );
      final before = counting.saved;
      expect(before, greaterThan(0));

      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();

      expect(counting.saved, greaterThan(before));
      await _finish(tester, home);
    });

    testWidgets('has no rail when the library was never read', (tester) async {
      final home = await _open(
        tester,
        seed: (home) {
          _held(home, 4, saved: false);
          down(home);
        },
      );

      expect(_suggested(), findsNothing);
      expect(find.text('From your library'), findsNothing);
      expect(find.textContaining('Read at'), findsNothing);
      await _finish(tester, home);
    });
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('fits 320 dp from 100% to 300% text and is accessible, '
        '$name', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 640),
        trueBlack: black,
        offers: {..._offers, CapabilityKind.discovery},
        seed: (home) => _held(
          home,
          0,
          extra: [
            _movie(
              home.ids['Films']!,
              1,
              'A Very Long Title That Must Wrap Over Several Lines Of A Card',
            ),
          ],
        ),
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text('From your library'));
        expectTextFits(find.text('Look in Discover'));
        expectTextFits(find.text('Open calendar'));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('the quiet lines fit 320 dp from 100% to 300% text, $name', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 640),
        trueBlack: black,
        offers: {..._offers, CapabilityKind.discovery},
        seed: (home) {
          home.server('Films').failure = const Unreachable();
          home.server('Shows').failure = const Unreachable();
        },
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('could not read every service'));
        expectTextFits(find.text('Retry'));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }

  testWidgets('the first screen at 320 x 640 has the rail and the Discover '
      'button on it', (tester) async {
    final home = await _open(
      tester,
      size: const Size(320, 640),
      offers: {..._offers, CapabilityKind.discovery},
      seed: (home) => _held(home, 5),
    );

    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    for (final shown in [
      find.text('From your library'),
      find.byType(PosterCard).first,
      find.widgetWithText(OutlinedButton, 'Look in Discover'),
    ]) {
      expect(tester.getBottomLeft(shown).dy, lessThanOrEqualTo(screen.height));
    }
    await _finish(tester, home);
  });
}
