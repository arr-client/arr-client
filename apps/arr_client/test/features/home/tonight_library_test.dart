library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/home/tonight_sheet.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../text_fits.dart';
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

class _SavedLibrary extends FakeLibrary {
  _SavedLibrary() : super(items: <LibraryItem>[]);

  var saved = 0;

  ServiceFailure? savedFailure;

  @override
  ServiceResult<Cached<List<LibraryItem>>?> cachedList() async {
    saved++;
    await gate?.future;
    final failure = savedFailure;
    if (failure != null) return Err(failure);
    return super.cachedList();
  }
}

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Movie _movie(
  String instance,
  int id, {
  String? title,
  ItemState state = ItemState.downloaded,
  int? year,
  DateTime? addedAt,
  List<MediaImage> images = const [],
}) => Movie(
  ref: ItemRef(instanceId: instance, kind: MediaKind.movie, remoteId: id),
  title: title ?? 'Film $id',
  sortTitle: title ?? 'Film $id',
  monitored: true,
  state: state,
  year: year,
  addedAt: addedAt,
  images: images,
);

Series _series(String instance, int id, {String? title}) => Series(
  ref: ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id),
  title: title ?? 'Show $id',
  sortTitle: title ?? 'Show $id',
  monitored: true,
  state: ItemState.downloaded,
);

Album _album(String instance, int id) => Album(
  ref: ItemRef(instanceId: instance, kind: MediaKind.album, remoteId: id),
  title: 'Album $id',
  sortTitle: 'Album $id',
  monitored: true,
  state: ItemState.downloaded,
);

void _save(HomeHarness home, List<LibraryItem> items, {DateTime? readAt}) {
  home.server('Films').library.cached = Cached(
    items,
    fetchedAt: readAt ?? noon,
  );
}

List<LibraryItem> _many(HomeHarness home, int count) => [
  for (var i = 1; i <= count; i++) _movie(home.ids['Films']!, i),
];

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  Completer<void>? hold,
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
  );
  seed?.call(home);
  home.server('Films').held = hold;
  home.server('Shows').held = hold;
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(tester, trueBlack: trueBlack, overrides: [?spy?.override]);
  if (hold == null) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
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

Finder _pickButton() =>
    find.widgetWithText(OutlinedButton, 'Pick something from my library');

Finder _more() => find.widgetWithText(TextButton, 'More picks');

Finder _sheet() => find.byType(TonightSheet);

Finder _inSheet(Finder finder) =>
    find.descendant(of: _sheet(), matching: finder);

Finder _source(String label) => find.widgetWithText(ChoiceChip, label);

Finder _else() => find.widgetWithText(FilledButton, 'Something else');

Finder _rows() => find.byWidgetPredicate(
  (widget) => switch (widget.key) {
    ValueKey(value: ('library', _, _)) => true,
    _ => false,
  },
  skipOffstage: false,
);

List<int> _shown(WidgetTester tester) => [
  for (final widget in tester.widgetList(_rows()))
    switch (widget.key) {
      ValueKey(value: (_, _, final ItemRef ref)) => ref.remoteId,
      _ => -1,
    },
];

List<int> _expected(
  HomeHarness home,
  List<LibraryItem> items, {
  TonightKind kind = TonightKind.all,
  DateTime? day,
}) => [
  for (final candidate in tonightLibrary(
    [for (final item in items) (instanceId: home.ids['Films']!, item: item)],
    seed: tonightSeed(day ?? noon),
    kind: kind,
  ))
    candidate.item.ref.remoteId,
];

Future<void> _openLibrary(WidgetTester tester) async {
  await tester.tap(_pickButton());
  await tester.pumpAndSettle();
}

Future<void> _openFromHero(WidgetTester tester) async {
  await tester.tap(_more());
  await tester.pumpAndSettle();
  await tester.tap(_source('From my library'));
  await tester.pumpAndSettle();
}

void _expectNotCut(Finder text) {
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '"${paragraph.text.toPlainText()}" is cut off by a line limit',
    );
  }
}

Finder _sheetScroll() => _inSheet(find.byType(Scrollable)).first;

void _hero(HomeHarness home) =>
    home.imported('Films', 'Fresh Film', DateTime(2026, 11, 26, 9), id: 903);

void main() {
  group('when nothing is new', () {
    testWidgets('Home offers to pick from the library and the sheet opens on '
        'it, from the saved list and no request', (tester) async {
      final semantics = tester.ensureSemantics();
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          items = [
            ..._many(home, 10),
            _movie(home.ids['Films']!, 50, state: ItemState.missing),
            _album(home.ids['Films']!, 51),
          ];
          _save(home, items);
          home.server('Films').failure = const Unreachable();
        },
      );

      expect(_more(), findsNothing);
      expect(tester.getSize(_pickButton()).height, greaterThanOrEqualTo(48));
      await _openLibrary(tester);

      expect(_sheet(), findsOneWidget);
      expect(
        tester.getSemantics(_source('From my library')),
        isSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(_source('New and coming')),
        isSemantics(isSelected: false),
      );
      expect(_shown(tester), _expected(home, items).take(4).toList());
      expect(_shown(tester), hasLength(4));
      expect(find.text('4 of 10 downloaded titles'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('4 of 10 downloaded titles')),
        isSemantics(isLiveRegion: true),
      );
      expect(home.server('Films').library.listed, 0);
      expect(find.textContaining('Recommended'), findsNothing);
      expect(find.textContaining('watched'), findsNothing);
      expect(find.textContaining('seen'), findsNothing);
      expect(find.text('Album 51'), findsNothing);
      expect(find.text('Film 50'), findsNothing);
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('no button when the profile has no library service', (
      tester,
    ) async {
      final home = await HomeHarness.start(
        tester,
        now: noon,
        size: const Size(400, 3600),
        offers: const {CapabilityKind.calendar, CapabilityKind.health},
      );
      await home.pump(tester);
      await tester.pumpAndSettle();

      expect(_pickButton(), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('no button while the rails are still being read, then it '
        'comes', (tester) async {
      final hold = Completer<void>();
      final home = await _open(
        tester,
        hold: hold,
        seed: (home) => _save(home, _many(home, 5)),
      );

      expect(_pickButton(), findsNothing);
      hold.complete();
      await tester.pumpAndSettle();
      expect(_pickButton(), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('a source that is not the library is the first choice when '
        'there is a hero, and More picks leaves that as it was', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) {
          _hero(home);
          _save(home, _many(home, 6));
        },
      );

      expect(_pickButton(), findsNothing);
      await tester.tap(_more());
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(_source('New and coming')),
        isSemantics(isSelected: true),
      );
      expect(_inSheet(find.text('Fresh Film')), findsOneWidget);
      expect(_rows(), findsNothing);
      expect(find.byType(SwitchListTile), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Music'), findsOneWidget);
      await _finish(tester, home);
    });
  });

  group('the two sources', () {
    testWidgets('the library choice shows owned titles and Both, Movies and '
        'Series, and New and coming returns to the arrivals', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _hero(home);
          items = _many(home, 6);
          _save(home, items);
        },
      );

      await _openFromHero(tester);

      expect(_shown(tester), _expected(home, items).take(4).toList());
      expect(_inSheet(find.text('Fresh Film')), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Both'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Movies'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Series'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Music'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Books'), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'All'), findsNothing);

      await tester.tap(_source('New and coming'));
      await tester.pumpAndSettle();

      expect(_inSheet(find.text('Fresh Film')), findsOneWidget);
      expect(_rows(), findsNothing);
      expect(find.widgetWithText(ChoiceChip, 'Music'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'All'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('leaving Music for the library falls back to Both', (
      tester,
    ) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _hero(home);
          items = _many(home, 6);
          _save(home, items);
        },
      );

      await tester.tap(_more());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Music'));
      await tester.pumpAndSettle();
      await tester.tap(_source('From my library'));
      await tester.pumpAndSettle();

      expect(_shown(tester), _expected(home, items).take(4).toList());
      expect(
        tester.getSemantics(find.widgetWithText(ChoiceChip, 'Both')),
        isSemantics(isSelected: true),
      );
      await _finish(tester, home);
    });

    testWidgets('an empty New and coming offers From my library first, 48 dp '
        'tall, and it opens the library list', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _hero(home);
          items = _many(home, 5);
          _save(home, items);
        },
      );

      await tester.tap(_more());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
      await tester.pumpAndSettle();

      expect(find.text('Nothing new arrived this week'), findsOneWidget);
      final offer = find.widgetWithText(FilledButton, 'From my library');
      expect(offer, findsOneWidget);
      expect(tester.getSize(offer).height, greaterThanOrEqualTo(48));
      final clear = tester.getTopLeft(
        find.widgetWithText(TextButton, 'Show everything'),
      );
      final lead = tester.getTopLeft(offer);
      expect(lead.dy < clear.dy || lead.dx < clear.dx, isTrue);
      await tester.tap(offer);
      await tester.pumpAndSettle();

      expect(_shown(tester), _expected(home, items).take(4).toList());
      await _finish(tester, home);
    });
  });

  group('the pick', () {
    testWidgets('is the same all day however often the sheet is opened and '
        'is another list the next day', (tester) async {
      late List<LibraryItem> items;
      final first = await _open(
        tester,
        seed: (home) {
          items = _many(home, 40);
          _save(home, items);
        },
      );
      await _openLibrary(tester);
      final today = _shown(tester);
      expect(today, _expected(first, items).take(4).toList());

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(_sheet(), findsNothing);
      await _openLibrary(tester);
      expect(_shown(tester), today);
      await _finish(tester, first);

      final second = await _open(
        tester,
        seed: (home) {
          items = _many(home, 40);
          _save(home, items);
          home.now = DateTime(2026, 11, 27, 12);
        },
      );
      await _openLibrary(tester);
      final tomorrow = _shown(tester);

      expect(
        tomorrow,
        _expected(second, items, day: DateTime(2026, 11, 27, 12)).take(4),
      );
      expect(tomorrow, isNot(today));
      await _finish(tester, second);
    });

    testWidgets('Something else steps through the same shuffle, four at a '
        'time, and wraps', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          items = _many(home, 9);
          _save(home, items);
        },
      );
      await _openLibrary(tester);
      final order = _expected(home, items);

      expect(_shown(tester), order.sublist(0, 4));
      expect(tester.getSize(_else()).height, greaterThanOrEqualTo(48));
      await tester.tap(_else());
      await tester.pumpAndSettle();
      expect(_shown(tester), order.sublist(4, 8));
      await tester.tap(_else());
      await tester.pumpAndSettle();
      expect(_shown(tester), [order[8], order[0], order[1], order[2]]);
      await _finish(tester, home);
    });

    testWidgets('there is no Something else for four titles or fewer', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) => _save(home, _many(home, 4)),
      );
      await _openLibrary(tester);

      expect(_rows(), findsNWidgets(4));
      expect(_else(), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('only films and series that are held, by the kind chosen', (
      tester,
    ) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          final id = home.ids['Films']!;
          items = [
            _movie(id, 1),
            _movie(id, 2, state: ItemState.partial),
            _movie(id, 3, state: ItemState.missing),
            _movie(id, 4, state: ItemState.downloading),
            _series(id, 5),
            _series(id, 6),
            _album(id, 7),
          ];
          _save(home, items);
        },
      );
      await _openLibrary(tester);

      expect(_shown(tester)..sort(), [1, 2, 5, 6]);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Movies'));
      await tester.pumpAndSettle();
      expect(_shown(tester), _expected(home, items, kind: TonightKind.movies));
      expect(_shown(tester)..sort(), [1, 2]);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
      await tester.pumpAndSettle();
      expect(_shown(tester)..sort(), [5, 6]);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Both'));
      await tester.pumpAndSettle();
      expect(_shown(tester)..sort(), [1, 2, 5, 6]);
      await _finish(tester, home);
    });

    testWidgets('a row shows the poster, title, year and only the true '
        'reason', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        seed: (home) {
          final id = home.ids['Films']!;
          _save(home, [
            _movie(
              id,
              1,
              title: 'Dated Film',
              year: 2019,
              addedAt: DateTime(2026, 11, 23, 8),
              images: _poster('dated'),
            ),
            _movie(id, 2, title: 'Today Film', addedAt: DateTime(2026, 11, 26)),
            _movie(id, 3, title: 'Undated Film'),
          ]);
        },
      );
      await _openLibrary(tester);

      expect(_inSheet(find.byType(ArtworkPoster)), findsNWidgets(3));
      expect(find.text('2019'), findsOneWidget);
      expect(find.text('In your library, added 3 days ago'), findsOneWidget);
      expect(find.text('In your library, added today'), findsOneWidget);
      expect(find.text('In your library'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Dated Film, 2019, In your library, added 3 days ago',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Undated Film, In your library'), findsOne);
      expect(find.text('Downloaded'), findsNothing);
      expect(find.text('Not downloaded yet'), findsNothing);
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('a row opens its title', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _save(home, _many(home, 3)),
      );
      await _openLibrary(tester);

      await tester.tap(_rows().first);
      await tester.pumpAndSettle();

      expect(location(tester), '/instances/${home.ids['Films']}/item');
      expect(_sheet(), findsNothing);
      await _finish(tester, home);
    });
  });

  group('the saved library', () {
    testWidgets('never opened says so quietly and opens Library', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester);
      await _openLibrary(tester);

      expect(_rows(), findsNothing);
      expect(
        find.text('Your library is not saved on this phone yet'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(
          find.text('Your library is not saved on this phone yet'),
        ),
        isSemantics(isHeader: true),
      );
      expect(find.textContaining('nothing to watch'), findsNothing);
      expect(find.textContaining('Nothing to watch'), findsNothing);
      final open = find.widgetWithText(TextButton, 'Open Library');
      expect(tester.getSize(open).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(open).width, greaterThanOrEqualTo(48));
      expect(home.server('Films').library.listed, 0);

      await tester.tap(open);
      await tester.pumpAndSettle();

      expect(_sheet(), findsNothing);
      expect(location(tester), '/library');
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('with nothing downloaded in the choice says so and Both '
        'brings the rest back', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _save(home, [
          ..._many(home, 3),
          _movie(home.ids['Films']!, 9, state: ItemState.missing),
        ]),
      );
      await _openLibrary(tester);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
      await tester.pumpAndSettle();

      expect(_rows(), findsNothing);
      expect(find.text('No downloaded titles in this choice'), findsOne);
      expect(
        find.text('Your library is not saved on this phone yet'),
        findsNothing,
      );
      final both = find.widgetWithText(TextButton, 'Both');
      expect(tester.getSize(both).height, greaterThanOrEqualTo(48));
      await tester.tap(both);
      await tester.pumpAndSettle();
      expect(_rows(), findsNWidgets(3));
      await _finish(tester, home);
    });

    testWidgets('reads again whenever From my library is chosen after the '
        'first time', (tester) async {
      final counting = _SavedLibrary();
      final home = await _open(
        tester,
        seed: (home) {
          _hero(home);
          home.server('Films').library = counting;
          _save(home, _many(home, 6));
        },
      );

      await tester.tap(_more());
      await tester.pumpAndSettle();
      await tester.tap(_source('From my library'));
      await tester.pumpAndSettle();
      final first = counting.saved;
      expect(first, greaterThan(0));

      await tester.tap(_source('New and coming'));
      await tester.pumpAndSettle();
      expect(counting.saved, first);
      await tester.tap(_source('From my library'));
      await tester.pumpAndSettle();

      expect(counting.saved, greaterThan(first));
      expect(counting.listed, 0);
      await _finish(tester, home);
    });

    testWidgets('opening the sheet on the library again reads what Library '
        'saved since', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          items = _many(home, 6);
          _save(home, items);
        },
      );
      await _openLibrary(tester);
      expect(find.text('4 of 6 downloaded titles'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      _save(home, [
        ...items,
        for (var i = 7; i <= 9; i++) _movie(home.ids['Films']!, i),
      ]);
      await tester.tap(_pickButton());
      await tester.pumpAndSettle();

      expect(find.text('4 of 9 downloaded titles'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('and a pull to refresh reads the saved list again, so the '
        'next opening shows what changed', (tester) async {
      final counting = _SavedLibrary();
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          home.server('Films').library = counting;
          items = _many(home, 6);
          _save(home, items);
        },
      );
      await _openLibrary(tester);
      final before = counting.saved;
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      final more = [
        ...items,
        for (var i = 7; i <= 12; i++) _movie(home.ids['Films']!, i),
      ];
      _save(home, more);
      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();
      expect(counting.saved, greaterThan(before));

      await tester.tap(_pickButton());
      await tester.pumpAndSettle();
      expect(find.text('4 of 12 downloaded titles'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('while it is read says so in a live region, then shows', (
      tester,
    ) async {
      final slow = _SavedLibrary()..gate = Completer<void>();
      final home = await _open(
        tester,
        seed: (home) {
          home.server('Films').library = slow;
          _save(home, _many(home, 5));
        },
      );
      await tester.tap(_pickButton());
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Looking through your library'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Looking through your library')),
        isSemantics(isLiveRegion: true),
      );
      expect(_rows(), findsNothing);
      expect(
        find.text('Your library is not saved on this phone yet'),
        findsNothing,
      );

      slow.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Looking through your library'), findsNothing);
      expect(_rows(), findsNWidgets(4));
      await _finish(tester, home);
    });

    testWidgets('that could not be read is a quiet line with Retry, never a '
        'banner, and Retry reads it again', (tester) async {
      final broken = _SavedLibrary()..savedFailure = const Unreachable();
      final home = await _open(
        tester,
        seed: (home) {
          home.server('Films').library = broken;
          _save(home, _many(home, 5));
        },
      );
      await _openLibrary(tester);

      expect(
        find.textContaining('The saved library could not be read just now.'),
        findsOneWidget,
      );
      expect(find.byType(MaterialBanner), findsNothing);
      expect(find.byIcon(Icons.cloud_off), findsWidgets);
      expect(_rows(), findsNothing);
      expect(
        find.text('Your library is not saved on this phone yet'),
        findsNothing,
      );
      final retry = _inSheet(find.widgetWithText(TextButton, 'Retry'));
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
      final before = broken.saved;

      broken.savedFailure = null;
      await tester.tap(retry);
      await tester.pumpAndSettle();

      expect(broken.saved, greaterThan(before));
      expect(_rows(), findsNWidgets(4));
      expect(find.textContaining('could not be read'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('that fails after it was read keeps the titles with the quiet '
        'line, Retry and the read time', (tester) async {
      final flaky = _SavedLibrary();
      final home = await _open(
        tester,
        seed: (home) {
          _hero(home);
          home.server('Films').library = flaky;
          _save(home, _many(home, 6));
        },
      );
      await tester.tap(_more());
      await tester.pumpAndSettle();
      await tester.tap(_source('From my library'));
      await tester.pumpAndSettle();
      expect(_rows(), findsNWidgets(4));

      flaky.savedFailure = const Unreachable();
      await tester.tap(_source('New and coming'));
      await tester.pumpAndSettle();
      await tester.tap(_source('From my library'));
      await tester.pumpAndSettle();

      expect(_rows(), findsNWidgets(4));
      expect(
        find.textContaining('The saved library could not be read just now.'),
        findsOneWidget,
      );
      expect(_inSheet(find.widgetWithText(TextButton, 'Retry')), findsOne);
      expect(_inSheet(find.textContaining('Read at')), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('always says when the list was read, today or days ago', (
      tester,
    ) async {
      final fresh = await _open(
        tester,
        seed: (home) => _save(home, _many(home, 5)),
      );
      await _openLibrary(tester);
      expect(_inSheet(find.textContaining('Read at')), findsOneWidget);
      await _finish(tester, fresh);

      final old = await _open(
        tester,
        seed: (home) =>
            _save(home, _many(home, 5), readAt: DateTime(2026, 11, 22, 20, 4)),
      );
      await _openLibrary(tester);
      expect(_inSheet(find.textContaining('Read at')), findsOneWidget);
      expect(_rows(), findsNWidgets(4));
      await _finish(tester, old);
    });
  });

  group('edges', () {
    testWidgets('five titles already need Something else, four do not', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) => _save(home, _many(home, 5)),
      );
      await _openLibrary(tester);

      expect(_rows(), findsNWidgets(4));
      expect(_else(), findsOneWidget);
      await tester.tap(_else());
      await tester.pumpAndSettle();
      expect(_rows(), findsNWidgets(4));
      await _finish(tester, home);
    });

    testWidgets('the read time is the oldest of the services', (tester) async {
      final home = await _open(
        tester,
        seed: (home) {
          _save(home, _many(home, 3), readAt: DateTime(2026, 11, 26, 9, 5));
          home.server('Shows').library.cached = Cached([
            _movie(home.ids['Shows']!, 1),
            _movie(home.ids['Shows']!, 2),
          ], fetchedAt: DateTime(2026, 11, 26, 11, 40));
        },
      );
      await _openLibrary(tester);

      final stamp = find.descendant(
        of: _sheet(),
        matching: find.byType(ReadStamp),
      );
      expect(stamp, findsOneWidget);
      expect(
        tester.widget<ReadStamp>(stamp).readAt,
        DateTime(2026, 11, 26, 9, 5),
      );
      await _finish(tester, home);
    });

    testWidgets('the oldest read wins whichever service holds it', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) {
          _save(home, _many(home, 3), readAt: DateTime(2026, 11, 26, 11, 40));
          home.server('Shows').library.cached = Cached([
            _movie(home.ids['Shows']!, 1),
          ], fetchedAt: DateTime(2026, 11, 26, 9, 5));
        },
      );
      await _openLibrary(tester);

      final stamp = find.descendant(
        of: _sheet(),
        matching: find.byType(ReadStamp),
      );
      expect(
        tester.widget<ReadStamp>(stamp).readAt,
        DateTime(2026, 11, 26, 9, 5),
      );
      await _finish(tester, home);
    });

    testWidgets('Something else starts again from the first four when the '
        'kind changes', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          items = _many(home, 9);
          _save(home, items);
        },
      );
      await _openLibrary(tester);
      await tester.tap(_else());
      await tester.pumpAndSettle();
      expect(_shown(tester), _expected(home, items).sublist(4, 8));

      await tester.tap(find.widgetWithText(ChoiceChip, 'Movies'));
      await tester.pumpAndSettle();

      expect(
        _shown(tester),
        _expected(home, items, kind: TonightKind.movies).take(4).toList(),
      );
      await _finish(tester, home);
    });

    testWidgets('Something else starts again from the first four when the '
        'source changes', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _hero(home);
          items = _many(home, 9);
          _save(home, items);
        },
      );
      await _openFromHero(tester);
      await tester.tap(_else());
      await tester.pumpAndSettle();
      expect(_shown(tester), _expected(home, items).sublist(4, 8));

      await tester.tap(_source('New and coming'));
      await tester.pumpAndSettle();
      await tester.tap(_source('From my library'));
      await tester.pumpAndSettle();

      expect(_shown(tester), _expected(home, items).take(4).toList());
      await _finish(tester, home);
    });

    testWidgets('a choice with nothing downloaded offers Both only when Both '
        'is not already chosen', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _save(home, [
          for (var i = 1; i <= 3; i++)
            _movie(home.ids['Films']!, i, state: ItemState.missing),
        ]),
      );
      await _openLibrary(tester);

      expect(find.text('No downloaded titles in this choice'), findsOne);
      expect(find.widgetWithText(TextButton, 'Both'), findsNothing);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Movies'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextButton, 'Both'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('Books chosen before the library falls back to Both', (
      tester,
    ) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _hero(home);
          items = _many(home, 6);
          _save(home, items);
        },
      );
      await tester.tap(_more());
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Books'));
      await tester.pumpAndSettle();
      await tester.tap(_source('From my library'));
      await tester.pumpAndSettle();

      expect(_shown(tester), _expected(home, items).take(4).toList());
      await _finish(tester, home);
    });

    testWidgets('Open Library closes the sheet and it is not there when '
        'Home is back', (tester) async {
      final home = await _open(tester);
      await _openLibrary(tester);

      await tester.tap(find.widgetWithText(TextButton, 'Open Library'));
      await tester.pumpAndSettle();
      expect(location(tester), '/library');
      expect(_sheet(), findsNothing);

      await tester.tap(find.text('Home').last);
      await tester.pumpAndSettle();
      expect(location(tester), '/');
      expect(_sheet(), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('no pick button for a profile whose libraries hold music or '
        'books only', (tester) async {
      final home = await _open(
        tester,
        seed: (home) {
          home.server('Films').library = FakeLibrary(
            itemKind: MediaKind.album,
            items: <LibraryItem>[],
          );
          home.server('Shows').library = FakeLibrary(
            itemKind: MediaKind.book,
            items: <LibraryItem>[],
          );
        },
      );

      expect(_pickButton(), findsNothing);
      await _finish(tester, home);
    });
  });

  group('artwork', () {
    testWidgets('off asks for no picture and makes no request', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        spy: spy,
        seed: (home) => _save(home, [
          for (var i = 1; i <= 5; i++)
            _movie(home.ids['Films']!, i, images: _poster('p$i')),
        ]),
      );
      await _openLibrary(tester);

      expect(_rows(), findsNWidgets(4));
      expect(_inSheet(find.byType(Image, skipOffstage: false)), findsNothing);
      expect(
        find.byWidgetPredicate((widget) {
          if (widget is! Image) return false;
          var provider = widget.image;
          while (provider is ResizeImage) {
            provider = provider.imageProvider;
          }
          return provider is! AssetImage;
        }, skipOffstage: false),
        findsNothing,
      );
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      await _finish(tester, home);
    });

    testWidgets('on shows the posters of the rows', (tester) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        spy: spy,
        seed: (home) => _save(home, [
          for (var i = 1; i <= 5; i++)
            _movie(home.ids['Films']!, i, images: _poster('p$i')),
        ]),
      );
      await _openLibrary(tester);

      expect(spy.served, isNotEmpty);
      expect(_inSheet(find.byType(Image, skipOffstage: false)), findsWidgets);
      await _finish(tester, home);
    });
  });

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    testWidgets('the library sheet fits 320 dp from 100% to 300% text and is '
        'accessible, $name', (tester) async {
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
        seed: (home) => _save(home, [
          for (var i = 1; i <= 9; i++)
            _movie(
              home.ids['Films']!,
              i,
              title: 'A Very Long Film Title That Must Wrap Over Many Lines $i',
              year: 2001,
              addedAt: DateTime(2026, 11, 20),
            ),
        ], readAt: DateTime(2026, 11, 20, 8)),
      );
      await tester.tap(_pickButton());
      await tester.pumpAndSettle();

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(_inSheet(find.text('From my library')));
        expectTextFits(_inSheet(find.text('New and coming')));
        expectTextFits(_inSheet(find.text('Both')));
        expectTextFits(
          _inSheet(
            find.textContaining('downloaded titles', skipOffstage: false),
          ),
        );
        expectTextFits(
          _inSheet(
            find.textContaining('A Very Long Film Title', skipOffstage: false),
          ),
        );
        expect(
          tester.getSize(_source('From my library')).height,
          greaterThanOrEqualTo(48),
        );
      }
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      await tester.pump();
      await tester.scrollUntilVisible(_else(), 100, scrollable: _sheetScroll());
      expect(tester.getSize(_else()).height, greaterThanOrEqualTo(48));
      expect(tester.getRect(_else()).bottom, lessThanOrEqualTo(640));
      await expectAccessibleThroughout(tester, scrollable: _sheetScroll());
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('the quiet lines of the library sheet fit 320 dp from 100% to '
        '300% text, $name', (tester) async {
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
      );
      await tester.tap(_pickButton());
      await tester.pumpAndSettle();

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.text(
            'Your library is not saved on this phone yet',
            skipOffstage: false,
          ),
        );
        expectTextFits(
          find.textContaining('Open Library once', skipOffstage: false),
        );
        expectTextFits(find.text('Open Library', skipOffstage: false));
        expect(
          tester
              .getSize(find.widgetWithText(TextButton, 'Open Library'))
              .height,
          greaterThanOrEqualTo(48),
        );
      }
      await expectAccessibleThroughout(tester, scrollable: _sheetScroll());
      semantics.dispose();
      await _finish(tester, home);
    });
  }

  for (final (name, dark, black) in [
    ('light', false, false),
    ('dark', true, false),
    ('true black', true, true),
  ]) {
    Future<void> sweep(
      WidgetTester tester, {
      required void Function(HomeHarness home) seed,
      required Future<void> Function(WidgetTester tester) open,
      required List<Finder Function()> texts,
      required List<Finder Function()> targets,
    }) async {
      tester.platformDispatcher.platformBrightnessTestValue = dark
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(320, 3600),
        trueBlack: black,
        seed: seed,
      );
      await open(tester);
      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        for (final text in texts) {
          expectTextFits(text());
          _expectNotCut(text());
        }
        for (final target in targets) {
          expect(tester.getSize(target()).height, greaterThanOrEqualTo(48));
        }
      }
      await expectAccessibleThroughout(tester, scrollable: _sheetScroll());
      semantics.dispose();
      await _finish(tester, home);
    }

    testWidgets('the failed read line and Retry fit 320 dp from 100% to 300% '
        'text, $name', (tester) async {
      final broken = _SavedLibrary()..savedFailure = const Unreachable();
      await sweep(
        tester,
        seed: (home) {
          home.server('Films').library = broken;
          _save(home, _many(home, 5));
        },
        open: _openLibrary,
        texts: [
          () => find.textContaining('The saved library could not be read'),
          () => _inSheet(find.text('Retry')),
        ],
        targets: [() => _inSheet(find.widgetWithText(TextButton, 'Retry'))],
      );
    });

    testWidgets('the no downloaded titles line and Both fit 320 dp from 100% '
        'to 300% text, $name', (tester) async {
      await sweep(
        tester,
        seed: (home) => _save(home, _many(home, 5)),
        open: (tester) async {
          await _openLibrary(tester);
          await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
          await tester.pumpAndSettle();
        },
        texts: [
          () => find.text('No downloaded titles in this choice'),
          () => find.textContaining('Only films and series'),
          () => find.widgetWithText(TextButton, 'Both'),
        ],
        targets: [() => find.widgetWithText(TextButton, 'Both')],
      );
    });

    testWidgets('the empty New and coming offer fits 320 dp from 100% to '
        '300% text, $name', (tester) async {
      await sweep(
        tester,
        seed: (home) {
          _hero(home);
          _save(home, _many(home, 5));
        },
        open: (tester) async {
          await tester.tap(_more());
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(ChoiceChip, 'Series'));
          await tester.pumpAndSettle();
        },
        texts: [
          () => find.text('Nothing new arrived this week'),
          () => find.textContaining('Titles that air today'),
          () => _inSheet(find.text('From my library')).last,
          () => find.text('Show everything'),
        ],
        targets: [
          () => find.widgetWithText(FilledButton, 'From my library'),
          () => find.widgetWithText(TextButton, 'Show everything'),
        ],
      );
    });
  }

  testWidgets('the button on Home fits 320 dp at 300% text and is 48 dp', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final home = await _open(
      tester,
      size: const Size(320, 640),
      seed: (home) => _save(home, _many(home, 5)),
    );

    for (var scale = 1.0; scale <= 3.0; scale += 0.5) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expectTextFits(find.text('Pick something from my library'));
      expect(tester.getSize(_pickButton()).height, greaterThanOrEqualTo(48));
    }
    await _finish(tester, home);
  });
}
