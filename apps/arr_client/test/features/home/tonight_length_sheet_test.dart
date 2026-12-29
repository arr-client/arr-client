library;

import 'dart:convert';
import 'dart:io';

import 'package:arr_client/features/home/tonight_length.dart';
import 'package:arr_client/features/home/tonight_sheet.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/src/models/movie_record.dart';
import 'package:sonarr/src/models/series_record.dart';
import 'package:ui/testing/accessibility.dart';

import '../../text_fits.dart';
import 'services_strip_test.dart' show noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.library,
};

const _radarr =
    '../../packages/modules/radarr/test/fixtures/7.0.3.10918/movie.json';

const _sonarr =
    '../../packages/modules/sonarr/test/fixtures/5.0.0.3041/series.json';

List<Object?> _jsonOf(String path) =>
    jsonDecode(File(path).readAsStringSync()) as List<Object?>;

JsonObject _withoutImages(Object? record) =>
    {...(record! as JsonObject)}..remove('images');

List<Movie> _movies(HomeHarness home) => [
  for (final record in _jsonOf(_radarr))
    readMovie(
      _withoutImages(record),
      instanceId: home.ids['Films']!,
      state: ItemState.downloaded,
    ),
];

List<Series> _shows(HomeHarness home) => [
  for (final record in _jsonOf(_sonarr))
    readSeries(
      _withoutImages(record),
      ItemRef(
        instanceId: home.ids['Shows']!,
        kind: MediaKind.series,
        remoteId: (record as JsonObject)['id']! as int,
      ),
      ItemState.downloaded,
    ),
];

Movie _film(
  HomeHarness home,
  int id, {
  Duration? runtime,
  List<String> genres = const [],
}) => Movie(
  ref: ItemRef(
    instanceId: home.ids['Films']!,
    kind: MediaKind.movie,
    remoteId: id,
  ),
  title: 'Film $id',
  sortTitle: 'Film $id',
  monitored: true,
  state: ItemState.downloaded,
  runtime: runtime,
  genres: genres,
);

void _saveFilms(HomeHarness home, List<LibraryItem> items) {
  home.server('Films').library.cached = Cached(items, fetchedAt: noon);
}

void _saveBoth(HomeHarness home) {
  _saveFilms(home, _movies(home));
  home.server('Shows').library.cached = Cached(_shows(home), fetchedAt: noon);
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  bool trueBlack = false,
  bool rtl = false,
  DateTime? day,
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
  );
  seed?.call(home);
  if (day != null) home.now = day;
  await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  await home.pump(tester, trueBlack: trueBlack, rtl: rtl);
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

Finder _pickButton() =>
    find.widgetWithText(OutlinedButton, 'Pick something from my library');

Finder _sheet() => find.byType(TonightSheet);

Finder _inSheet(Finder finder) =>
    find.descendant(of: _sheet(), matching: finder);

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

Finder _else() => find.widgetWithText(FilledButton, 'Something else');

Finder _sheetScroll() => _inSheet(find.byType(Scrollable)).first;

Finder _rows() => find.byWidgetPredicate(
  (widget) => switch (widget.key) {
    ValueKey(value: ('library', _, _)) => true,
    _ => false,
  },
  skipOffstage: false,
);

List<String> _shown(WidgetTester tester) => [
  for (final widget in tester.widgetList(_rows()))
    switch (widget.key) {
      ValueKey(value: (_, _, final ItemRef ref)) =>
        '${ref.kind.name}:${ref.remoteId}',
      _ => '?',
    },
];

List<String> _expected(
  HomeHarness home,
  List<LibraryItem> items, {
  TonightLength length = TonightLength.any,
  TonightKind kind = TonightKind.all,
  DateTime? day,
}) => [
  for (final candidate in tonightLibrary(
    [for (final item in items) (instanceId: item.ref.instanceId, item: item)],
    seed: tonightSeed(day ?? noon),
    kind: kind,
  ))
    if (tonightLengthAdmits(candidate.item, length))
      '${candidate.item.ref.kind.name}:${candidate.item.ref.remoteId}',
];

Future<void> _openLibrary(WidgetTester tester) async {
  await tester.tap(_pickButton());
  await tester.pumpAndSettle();
}

Future<void> _choose(WidgetTester tester, String label) async {
  await tester.tap(_chip(label));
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

Finder _lengthTexts() => _inSheet(
  find.byWidgetPredicate(
    (widget) =>
        widget is Text &&
        RegExp(r'^(\d+ h )?\d+ min').hasMatch(widget.data ?? ''),
  ),
);

Finder _factTexts() => _inSheet(
  find.byWidgetPredicate(
    (widget) =>
        widget is Text &&
        RegExp(r'^(\d+ h )?\d+ min( episodes)?(, |$)')
            .hasMatch(widget.data ?? ''),
  ),
);

const _any = 'Any length';
const _under = 'Under 1 h 40 min';
const _over = 'Over 2 h 10 min';
const _episodes = 'Short episodes, under 30 min';

void main() {
  group('the length row', () {
    testWidgets('offers Any length, Under 1 h 40 min, Over 2 h 10 min and '
        'Short episodes, under 30 min, with a heading', (tester) async {
      final home = await _open(tester, seed: _saveBoth);
      await _openLibrary(tester);

      expect(_inSheet(find.text('How long')), findsOneWidget);
      for (final label in [_any, _under, _over, _episodes]) {
        expect(_chip(label), findsOneWidget, reason: label);
      }
      await _finish(tester, home);
    });

    testWidgets('is the same first-day list when nothing is chosen', (
      tester,
    ) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _saveBoth(home);
          items = [..._movies(home), ..._shows(home)];
        },
      );
      await _openLibrary(tester);

      expect(_shown(tester), _expected(home, items).take(4).toList());
      await _finish(tester, home);
    });

    testWidgets('is hidden when no title has a length and nothing else '
        'changes', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, [
          for (var i = 1; i <= 3; i++) _film(home, i),
          _film(home, 4, runtime: Duration.zero),
        ]),
      );
      await _openLibrary(tester);

      expect(find.text('How long'), findsNothing);
      expect(_chip(_any), findsNothing);
      expect(_rows(), findsNWidgets(4));
      await _finish(tester, home);
    });

    testWidgets('is not on the New and coming list', (tester) async {
      final home = await _open(tester, seed: _saveBoth);
      await _openLibrary(tester);
      await tester.tap(_chip('New and coming'));
      await tester.pumpAndSettle();

      expect(find.text('How long'), findsNothing);
      expect(_chip(_under), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('goes back to Any length when the source is changed and '
        'changed back', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester, seed: _saveBoth);
      await _openLibrary(tester);
      await _choose(tester, _under);
      await _choose(tester, 'New and coming');
      await _choose(tester, 'From my library');

      expect(
        tester.getSemantics(_chip(_any)),
        isSemantics(isSelected: true, hasTapAction: true),
      );
      expect(_shown(tester), hasLength(4));
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('offers only what the titles can answer', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, _movies(home)),
      );
      await _openLibrary(tester);

      expect(_chip(_under), findsOneWidget);
      expect(_chip(_over), findsOneWidget);
      expect(_chip(_episodes), findsNothing);
      await _finish(tester, home);
    });
  });

  group('choosing a length', () {
    testWidgets('Under keeps the five short films, in the day order, and '
        'leaves out the long one and the one with no length', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          items = _movies(home);
          _saveFilms(home, items);
        },
      );
      await _openLibrary(tester);
      await _choose(tester, _under);

      final order = _expected(home, items, length: TonightLength.short);
      expect(order..sort(), [
        'movie:1',
        'movie:2',
        'movie:3',
        'movie:6',
        'movie:7',
      ]);
      expect(
        _shown(tester),
        _expected(home, items, length: TonightLength.short).take(4).toList(),
      );
      expect(_shown(tester), isNot(contains('movie:4')));
      expect(_shown(tester), isNot(contains('movie:5')));
      await _finish(tester, home);
    });

    testWidgets('Over keeps only the film of 2 h 28 min', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, _movies(home)),
      );
      await _openLibrary(tester);
      await _choose(tester, _over);

      expect(_shown(tester), ['movie:4']);
      expect(_else(), findsNothing);
      expect(find.text('2 h 28 min, redacted-112'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('Short episodes keeps the series of 25 and 27 minutes and '
        'not the one of 30', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _saveBoth(home);
          items = [..._movies(home), ..._shows(home)];
        },
      );
      await _openLibrary(tester);
      await _choose(tester, _episodes);

      expect(
        _shown(tester),
        _expected(home, items, length: TonightLength.episodes),
      );
      expect(_shown(tester)..sort(), ['series:1', 'series:4']);
      await _finish(tester, home);
    });

    testWidgets('with Any chosen again the whole day order returns', (
      tester,
    ) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _saveBoth(home);
          items = [..._movies(home), ..._shows(home)];
        },
      );
      await _openLibrary(tester);
      await _choose(tester, _under);
      await _choose(tester, _any);

      expect(_shown(tester), _expected(home, items).take(4).toList());
      expect(
        tester.getSemantics(_chip(_any)),
        isSemantics(isSelected: true, hasTapAction: true),
      );
      await _finish(tester, home);
    });

    testWidgets('a length with the kind: films and the length together', (
      tester,
    ) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          _saveBoth(home);
          items = [..._movies(home), ..._shows(home)];
        },
      );
      await _openLibrary(tester);
      await _choose(tester, _under);

      expect(
        _shown(tester),
        _expected(home, items, length: TonightLength.short).take(4).toList(),
      );
      expect(_shown(tester).every((row) => row.startsWith('movie:')), isTrue);
      await _finish(tester, home);
    });

    testWidgets('choosing a kind clears the length, and Series offers only '
        'Any length and Short episodes', (tester) async {
      final home = await _open(tester, seed: _saveBoth);
      await _openLibrary(tester);
      await _choose(tester, _under);

      await _choose(tester, 'Series');

      expect(_chip(_under), findsNothing);
      expect(_chip(_over), findsNothing);
      expect(_chip(_episodes), findsOneWidget);
      expect(
        tester.getSemantics(_chip(_any)),
        isSemantics(isSelected: true, hasTapAction: true),
      );
      expect(_shown(tester), hasLength(4));
      expect(_shown(tester).every((row) => row.startsWith('series:')), isTrue);

      await _choose(tester, 'Movies');
      expect(_chip(_episodes), findsNothing);
      expect(_chip(_under), findsOneWidget);
      await _choose(tester, 'Both');
      expect(
        tester.getSemantics(_chip(_any)),
        isSemantics(isSelected: true, hasTapAction: true),
      );
      expect(_shown(tester), hasLength(4));
      await _finish(tester, home);
    });

    testWidgets('Something else walks through the filtered films only and '
        'wraps', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          items = _movies(home);
          _saveFilms(home, items);
        },
      );
      await _openLibrary(tester);
      await _choose(tester, _under);
      final order = _expected(home, items, length: TonightLength.short);

      expect(order, hasLength(5));
      expect(_shown(tester), order.sublist(0, 4));
      await tester.tap(_else());
      await tester.pumpAndSettle();
      expect(_shown(tester), [order[4], order[0], order[1], order[2]]);
      await tester.tap(_else());
      await tester.pumpAndSettle();
      expect(_shown(tester), order.sublist(3, 5) + order.sublist(0, 2));
      await _finish(tester, home);
    });

    testWidgets('choosing a length starts again from the first titles', (
      tester,
    ) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          items = _movies(home);
          _saveFilms(home, items);
        },
      );
      await _openLibrary(tester);
      await tester.tap(_else());
      await tester.pumpAndSettle();
      await _choose(tester, _under);

      expect(
        _shown(tester),
        _expected(home, items, length: TonightLength.short).take(4).toList(),
      );
      await _finish(tester, home);
    });

    testWidgets('the count line says how many of the filtered titles', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, _movies(home)),
      );
      await _openLibrary(tester);
      expect(find.text('4 of 7 downloaded titles'), findsOneWidget);
      await _choose(tester, _under);

      expect(find.text('4 of 5 downloaded titles'), findsOneWidget);
      await _choose(tester, _over);
      expect(find.text('1 of 1 downloaded titles'), findsOneWidget);
      await _finish(tester, home);
    });
  });

  group('the pick all day', () {
    testWidgets('with a length is the same however often the sheet is '
        'opened and another list the next day', (tester) async {
      late List<LibraryItem> items;
      final first = await _open(
        tester,
        seed: (home) {
          items = [
            for (var i = 1; i <= 30; i++)
              _film(home, i, runtime: Duration(minutes: 40 + i * 3)),
          ];
          _saveFilms(home, items);
        },
      );
      await _openLibrary(tester);
      await _choose(tester, _under);
      final today = _shown(tester);
      expect(
        today,
        _expected(first, items, length: TonightLength.short).take(4).toList(),
      );
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await _openLibrary(tester);
      await _choose(tester, _under);
      expect(_shown(tester), today);
      await _finish(tester, first);

      final second = await _open(
        tester,
        day: DateTime(2026, 11, 27, 12),
        seed: (home) {
          items = [
            for (var i = 1; i <= 30; i++)
              _film(home, i, runtime: Duration(minutes: 40 + i * 3)),
          ];
          _saveFilms(home, items);
        },
      );
      await _openLibrary(tester);
      await _choose(tester, _under);

      expect(
        _shown(tester),
        _expected(
          second,
          items,
          length: TonightLength.short,
          day: DateTime(2026, 11, 27, 12),
        ).take(4).toList(),
      );
      expect(_shown(tester), isNot(today));
      await _finish(tester, second);
    });

    testWidgets('the filtered list is the day order with the other titles '
        'taken out, never a new shuffle', (tester) async {
      late List<LibraryItem> items;
      final home = await _open(
        tester,
        seed: (home) {
          items = _movies(home);
          _saveFilms(home, items);
        },
      );
      await _openLibrary(tester);
      final all = _expected(home, items);
      await _choose(tester, _under);
      final filtered = _expected(home, items, length: TonightLength.short);

      expect(filtered, [
        for (final row in all)
          if (filtered.contains(row)) row,
      ]);
      expect(_shown(tester), filtered.take(4).toList());
      await _finish(tester, home);
    });
  });

  group('what a pick says', () {
    testWidgets('the length and the first genre, once, under the reason', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, [_movies(home)[2]]),
      );
      await _openLibrary(tester);

      expect(find.text('1 h 36 min, redacted-80'), findsOneWidget);
      expect(find.textContaining('redacted-112'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'1 h 36 min, redacted-80$')),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('short films read in minutes and a film with one genre '
        'shows only the first of the others', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, [_movies(home)[0]]),
      );
      await _openLibrary(tester);

      expect(find.text('8 min, redacted-20'), findsOneWidget);
      expect(find.textContaining('redacted-21'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a film with a genre and no length says only the genre', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, [_movies(home)[4]]),
      );
      await _openLibrary(tester);

      expect(find.text('redacted-81'), findsOneWidget);
      expect(_lengthTexts(), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a film with a length and no genre says only the length', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, [
          _film(home, 1, runtime: const Duration(minutes: 94)),
        ]),
      );
      await _openLibrary(tester);

      expect(find.text('1 h 34 min'), findsOneWidget);
      expect(_factTexts(), findsOneWidget);
      expect(find.textContaining('min, '), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a film with neither says nothing more than before', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, [_film(home, 1)]),
      );
      await _openLibrary(tester);

      expect(find.text('In your library'), findsOneWidget);
      expect(find.bySemanticsLabel('Film 1, In your library'), findsOne);
      expect(_factTexts(), findsNothing);
      expect(
        find.descendant(
          of: _rows(),
          matching: find.byWidgetPredicate(
            (widget) => widget is Text && widget.data == 'Film 1',
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('a series says the length of its episodes', (tester) async {
      final home = await _open(
        tester,
        seed: (home) {
          _saveBoth(home);
        },
      );
      await _openLibrary(tester);
      await _choose(tester, _episodes);

      expect(find.text('25 min episodes, redacted-306'), findsOneWidget);
      expect(find.text('27 min episodes, redacted-31'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('a series reads the minutes of one episode, not a season '
        'total', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, [_shows(home)[1]]),
      );
      await _openLibrary(tester);

      expect(find.text('48 min episodes, redacted-307'), findsOneWidget);
      await _finish(tester, home);
    });
  });

  group('when nothing is that length', () {
    testWidgets('says so plainly and Show everything brings the titles '
        'back', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, _movies(home).take(3).toList()),
      );
      await _openLibrary(tester);
      await _choose(tester, _over);

      expect(_rows(), findsNothing);
      expect(find.text('No downloaded title of that length'), findsOneWidget);
      expect(
        find.text(
          'Titles whose length is not known are left out when a length '
          'is chosen.',
        ),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(_chip(_over)),
        isSemantics(isSelected: true, hasTapAction: true),
      );
      expect(_chip(_under), findsOneWidget);
      final clear = find.widgetWithText(TextButton, 'Show everything');
      expect(tester.getSize(clear).height, greaterThanOrEqualTo(48));

      await tester.tap(clear);
      await tester.pumpAndSettle();

      expect(_rows(), findsNWidgets(3));
      expect(find.text('No downloaded title of that length'), findsNothing);
      expect(
        tester.getSemantics(_chip(_any)),
        isSemantics(isSelected: true, hasTapAction: true),
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('Both leaves the Downloaded only switch of New and coming '
        'as it was', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, _movies(home)),
      );
      await _openLibrary(tester);
      await _choose(tester, 'Series');
      await tester.tap(find.widgetWithText(TextButton, 'Both'));
      await tester.pumpAndSettle();
      await _choose(tester, 'New and coming');

      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        true,
      );
      await _finish(tester, home);
    });

    testWidgets('Show everything leaves the Downloaded only switch of New '
        'and coming as it was', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, _movies(home).take(3).toList()),
      );
      await _openLibrary(tester);
      await _choose(tester, _over);
      await tester.tap(find.widgetWithText(TextButton, 'Show everything'));
      await tester.pumpAndSettle();
      await _choose(tester, 'New and coming');

      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        true,
      );
      await _finish(tester, home);
    });

    testWidgets('Show everything also clears the kind', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        seed: (home) {
          _saveFilms(home, _movies(home).take(3).toList());
          home.server('Shows').library.cached = Cached(
            _shows(home),
            fetchedAt: noon,
          );
        },
      );
      await _openLibrary(tester);
      await _choose(tester, 'Movies');
      await _choose(tester, _over);
      expect(_rows(), findsNothing);

      await tester.tap(find.widgetWithText(TextButton, 'Show everything'));
      await tester.pumpAndSettle();

      expect(_rows(), findsNWidgets(4));
      expect(
        tester.getSemantics(_chip('Both')),
        isSemantics(isSelected: true, hasTapAction: true),
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('a kind with nothing downloaded still offers Both and not '
        'Show everything', (tester) async {
      final home = await _open(
        tester,
        seed: (home) => _saveFilms(home, _movies(home)),
      );
      await _openLibrary(tester);
      await _choose(tester, 'Series');

      expect(find.text('No downloaded titles in this choice'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Both'), findsOneWidget);
      expect(find.widgetWithText(TextButton, 'Show everything'), findsNothing);
      await _finish(tester, home);
    });
  });

  group('the chips', () {
    testWidgets('say which one is chosen and are 48 dp', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester, seed: _saveBoth);
      await _openLibrary(tester);
      await _choose(tester, _under);

      expect(
        tester.getSemantics(_chip(_under)),
        isSemantics(isSelected: true, hasTapAction: true, label: _under),
      );
      for (final label in [_any, _over, _episodes]) {
        expect(
          tester.getSemantics(_chip(label)),
          isSemantics(isSelected: false, hasTapAction: true, label: label),
        );
      }
      for (final label in [_any, _under, _over, _episodes]) {
        final size = tester.getSize(_chip(label));
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
        expect(size.width, greaterThanOrEqualTo(48), reason: label);
      }
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('read as a heading before the chips', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester, seed: _saveBoth);
      await _openLibrary(tester);

      expect(
        tester.getSemantics(_inSheet(find.text('How long'))),
        isSemantics(isHeader: true, label: 'How long'),
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('sit in the reading order of a right to left screen', (
      tester,
    ) async {
      final home = await _open(tester, rtl: true, seed: _saveBoth);
      await _openLibrary(tester);

      expect(
        tester.getTopLeft(_chip(_any)).dx,
        greaterThan(tester.getTopLeft(_chip(_under)).dx),
      );
      expect(tester.takeException(), isNull);
      await _finish(tester, home);
    });
  });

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
          final size = tester.getSize(target());
          expect(size.height, greaterThanOrEqualTo(48));
          expect(size.width, greaterThanOrEqualTo(48));
        }
      }
      await expectAccessibleThroughout(tester, scrollable: _sheetScroll());
      semantics.dispose();
      await _finish(tester, home);
    }

    testWidgets('the length row and the facts fit 320 dp from 100% to 300% '
        'text, $name', (tester) async {
      await sweep(
        tester,
        seed: _saveBoth,
        open: _openLibrary,
        texts: [
          () => _inSheet(find.text('How long')),
          () => _inSheet(find.text(_any)),
          () => _inSheet(find.text(_under)),
          () => _inSheet(find.text(_over)),
          () => _inSheet(find.text(_episodes)),
          () => _inSheet(find.textContaining(' min')),
        ],
        targets: [
          () => _chip(_any),
          () => _chip(_under),
          () => _chip(_over),
          () => _chip(_episodes),
        ],
      );
    });

    testWidgets('the facts of a short episode fit 320 dp from 100% to 300% '
        'text, $name', (tester) async {
      await sweep(
        tester,
        seed: _saveBoth,
        open: (tester) async {
          await _openLibrary(tester);
          await _choose(tester, _episodes);
        },
        texts: [
          () => _inSheet(find.text('25 min episodes, redacted-306')),
          () => _inSheet(find.text('27 min episodes, redacted-31')),
          () => _inSheet(find.text(_episodes)),
        ],
        targets: [() => _chip(_episodes)],
      );
    });

    testWidgets('the nothing of that length line and Show everything fit '
        '320 dp from 100% to 300% text, $name', (tester) async {
      await sweep(
        tester,
        seed: (home) => _saveFilms(home, _movies(home).take(3).toList()),
        open: (tester) async {
          await _openLibrary(tester);
          await _choose(tester, _over);
        },
        texts: [
          () => find.text('No downloaded title of that length'),
          () => find.textContaining('Titles whose length is not known'),
          () => find.widgetWithText(TextButton, 'Show everything'),
        ],
        targets: [() => find.widgetWithText(TextButton, 'Show everything')],
      );
    });
  }
}
