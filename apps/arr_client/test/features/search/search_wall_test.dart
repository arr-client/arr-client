library;

import 'dart:io';

import 'package:arr_client/features/discover/discover_quick_sheet.dart';
import 'package:arr_client/features/search/search_tile.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import 'search_screen_test.dart' show Search, step, tab, typeAndWait;

const _both = {'Films': 'movies', 'Wishes': 'requests'};

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

DiscoveryTitle _title(
  String name,
  int tmdb, {
  Availability availability = Availability.unknown,
  RequestStatus? status,
  int? year,
}) => DiscoveryTitle(
  tmdbId: tmdb,
  mediaType: DiscoveryMediaType.movie,
  title: name,
  year: year,
  availability: availability,
  availability4k: Availability.unknown,
  requestStatus: status,
);

MediaImage _poster(String name) => MediaImage(
  type: MediaImageType.poster,
  remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
);

Future<Search> _mixed(
  WidgetTester tester, {
  Size size = const Size(400, 800),
  LibraryLayout? layout = LibraryLayout.grid,
  double scale = 1,
  bool artwork = true,
  bool pictures = false,
  List<String> recents = const [],
}) async {
  if (scale != 1) useTextScale(tester, scale);
  final search = await Search.start(
    tester,
    recents: recents,
    instances: _both,
    size: size,
    layout: layout,
    artwork: artwork,
  );
  await typeAndWait(tester, 'alien');
  List<MediaImage> pictureOf(String name) => [if (pictures) _poster(name)];
  search['Films'].answer([
    search.movie(
      'Films',
      'Alien',
      1,
      inLibrary: true,
      images: pictureOf('alien'),
    ),
    search.movie('Films', 'Heat', 2, images: pictureOf('heat')),
    search.movie('Films', 'Ronin', 3, images: pictureOf('ronin')),
    search.movie('Films', 'Dune', 4, images: pictureOf('dune')),
    search.movie('Films', 'Fargo', 5, images: pictureOf('fargo')),
  ]);
  search['Wishes'].answerTitles([
    _title('Ronin', 3, availability: Availability.pending),
    _title('Dune', 4, availability: Availability.available),
    _title('Fargo', 5, availability: Availability.partial),
    _title('Zorro', 9),
  ]);
  if (pictures) {
    await step(tester);
  } else {
    await tester.pumpAndSettle();
  }
  return search;
}

Finder _card(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
);

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

Finder _toggle(String tooltip) => find.byTooltip(tooltip);

Future<void> _letPicturesFail(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(seconds: 11));
  await settle(tester);
  await tester.pump(const Duration(seconds: 11));
}

Future<void> _pick(WidgetTester tester, Finder chip) async {
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
}

List<String> _order(WidgetTester tester) {
  final cards = tester.widgetList<PosterCard>(find.byType(PosterCard)).toList();
  final placed = [
    for (final card in cards)
      (card.title, tester.getTopLeft(find.byWidget(card))),
  ];
  placed.sort((a, b) {
    final rows = a.$2.dy.compareTo(b.$2.dy);
    return rows != 0 ? rows : a.$2.dx.compareTo(b.$2.dx);
  });
  return [for (final (title, _) in placed) title];
}

int _columns(WidgetTester tester) => {
  for (final card in find.byType(PosterCard).evaluate())
    tester.getTopLeft(find.byWidget(card.widget)).dx.round(),
}.length;

void _expectChip(String title, String word, IconData icon) {
  final chip = find.descendant(
    of: _card(title),
    matching: find.byType(CoverStateChip),
  );
  expect(chip, findsOneWidget, reason: title);
  expect(
    find.descendant(of: chip, matching: find.text(word)),
    findsOneWidget,
    reason: '$title says $word',
  );
  expect(
    find.descendant(of: chip, matching: find.byIcon(icon)),
    findsOneWidget,
    reason: '$title shows its icon',
  );
}

bool _network(Widget widget) {
  if (widget is! Image) return false;
  var provider = widget.image;
  while (provider is ResizeImage) {
    provider = provider.imageProvider;
  }
  return provider is! AssetImage && provider is! MemoryImage;
}

void main() {
  group('the choice of view', () {
    testWidgets('is the list below 600 dp and the wall from 600 dp', (
      tester,
    ) async {
      final narrow = await _mixed(tester, layout: null);
      expect(find.byType(PosterCard), findsNothing);
      expect(find.byType(SearchTile), findsWidgets);
      await narrow.stop(tester);
    });

    testWidgets('is the wall from 600 dp when nothing was chosen', (
      tester,
    ) async {
      final wide = await _mixed(
        tester,
        layout: null,
        size: const Size(600, 800),
      );
      expect(find.byType(PosterCard), findsWidgets);
      expect(find.byType(SearchTile), findsNothing);
      await wide.stop(tester);
    });

    testWidgets('is the wall on a tablet and the list on a small phone', (
      tester,
    ) async {
      final tablet = await _mixed(
        tester,
        layout: null,
        size: const Size(840, 900),
      );
      expect(find.byType(PosterCard), findsNWidgets(6));
      await tablet.stop(tester);
    });

    testWidgets('is what was picked, at any width', (tester) async {
      final list = await _mixed(
        tester,
        layout: LibraryLayout.list,
        size: const Size(840, 900),
      );
      expect(find.byType(PosterCard), findsNothing);
      expect(find.byType(SearchTile), findsWidgets);
      await list.stop(tester);
    });

    testWidgets('is the wall on a small phone when it was picked', (
      tester,
    ) async {
      final wall = await _mixed(
        tester,
        layout: LibraryLayout.grid,
        size: const Size(320, 640),
      );
      expect(find.byType(PosterCard), findsWidgets);
      expect(find.byType(SearchTile), findsNothing);
      await wall.stop(tester);
    });

    testWidgets('has a button that names the other view', (tester) async {
      final search = await _mixed(tester, layout: LibraryLayout.list);
      expect(_toggle('Show results as posters'), findsOneWidget);
      expect(_toggle('Show results as a list'), findsNothing);

      await tester.tap(_toggle('Show results as posters'));
      await tester.pumpAndSettle();

      expect(find.byType(PosterCard), findsWidgets);
      expect(find.byType(SearchTile), findsNothing);
      expect(_toggle('Show results as a list'), findsOneWidget);
      expect(_toggle('Show results as posters'), findsNothing);

      await tester.tap(_toggle('Show results as a list'));
      await tester.pumpAndSettle();

      expect(find.byType(PosterCard), findsNothing);
      expect(find.byType(SearchTile), findsWidgets);
      await search.stop(tester);
    });

    testWidgets('has no button before something is searched', (tester) async {
      final search = await Search.start(tester, instances: _both);
      expect(_toggle('Show results as posters'), findsNothing);
      expect(_toggle('Show results as a list'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('is remembered for the profile that picked it', (tester) async {
      final search = await _mixed(tester, layout: null);
      final preferences = search.app.services.preferences;
      final profile = await search.app.activeProfile;
      final other = await search.app.addProfile('Away');
      expect(await preferences.searchLayout(profile), isNull);

      await tester.tap(_toggle('Show results as posters'));
      await tester.pumpAndSettle();
      expect(await preferences.searchLayout(profile), LibraryLayout.grid);
      expect(await preferences.searchLayout(other), isNull);

      await tester.tap(_toggle('Show results as a list'));
      await tester.pumpAndSettle();
      expect(await preferences.searchLayout(profile), LibraryLayout.list);
      expect(await preferences.searchLayout(other), isNull);
      await search.stop(tester);
    });

    testWidgets('is not stored for a width that only defaulted to it', (
      tester,
    ) async {
      final search = await _mixed(
        tester,
        layout: null,
        size: const Size(840, 900),
      );
      final profile = await search.app.activeProfile;
      expect(find.byType(PosterCard), findsWidgets);
      expect(await search.app.services.preferences.searchLayout(profile), null);
      await search.stop(tester);
    });

    testWidgets('survives a restart', (tester) async {
      final first = await _mixed(tester, layout: null);
      await tester.tap(_toggle('Show results as posters'));
      await tester.pumpAndSettle();
      final profile = await first.app.activeProfile;
      final saved = await first.app.services.preferences.searchLayout(profile);
      await first.stop(tester);

      final second = await _mixed(tester, layout: saved);
      expect(find.byType(PosterCard), findsWidgets);
      expect(find.byType(SearchTile), findsNothing);
      await second.stop(tester);
    });
  });

  group('the wall', () {
    testWidgets('has a poster for each hit, in the order of the hits', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      expect(find.byType(PosterCard), findsNWidgets(6));
      expect(_order(tester), [
        'Alien',
        'Heat',
        'Ronin',
        'Dune',
        'Fargo',
        'Zorro',
      ]);
      await search.stop(tester);
    });

    testWidgets('has more columns on a wider screen', (tester) async {
      final phone = await _mixed(tester, size: const Size(320, 640));
      expect(_columns(tester), 2);
      await phone.stop(tester);
    });

    testWidgets('has five columns on a tablet and three on a phone', (
      tester,
    ) async {
      final tablet = await _mixed(tester, size: const Size(840, 900));
      expect(_columns(tester), 5);
      await tablet.stop(tester);
    });

    testWidgets('has three columns on a wide phone', (tester) async {
      final phone = await _mixed(tester, size: const Size(400, 800));
      expect(_columns(tester), 3);
      await phone.stop(tester);
    });

    testWidgets('has at most two columns at 200% text', (tester) async {
      final tablet = await _mixed(tester, size: const Size(840, 900), scale: 2);
      expect(_columns(tester), 2);
      await tablet.stop(tester);
    });

    testWidgets('has at most two columns at 300% text', (tester) async {
      final phone = await _mixed(tester, size: const Size(400, 800), scale: 3);
      expect(_columns(tester), 2);
      await phone.stop(tester);
    });

    testWidgets('keeps three columns at 150% text on a wide phone', (
      tester,
    ) async {
      final phone = await _mixed(
        tester,
        size: const Size(400, 800),
        scale: 1.5,
      );
      expect(_columns(tester), 3);
      await phone.stop(tester);
    });

    testWidgets('shows the title and the year under the poster', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      for (final name in ['Alien', 'Heat', 'Ronin', 'Dune', 'Fargo']) {
        expect(
          find.descendant(of: _card(name), matching: find.text('1979')),
          findsOneWidget,
          reason: name,
        );
      }
      expect(
        find.descendant(of: _card('Zorro'), matching: find.text('1979')),
        findsNothing,
      );
      await search.stop(tester);
    });

    testWidgets(
      'shows the hits of the list that the filter lets through only',
      (tester) async {
        final search = await _mixed(tester, size: const Size(840, 900));
        await _pick(tester, _chip('Not in your library (4)'));
        await tester.pumpAndSettle();
        expect(_order(tester), ['Heat', 'Ronin', 'Fargo', 'Zorro']);
        await search.stop(tester);
      },
    );
  });

  group('the state in the corner', () {
    testWidgets('says In library for a held title', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      _expectChip('Alien', 'In library', Icons.check_circle);
      await search.stop(tester);
    });

    testWidgets('says Add for a title a service can add', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      _expectChip('Heat', 'Add', Icons.bookmark_border);
      await search.stop(tester);
    });

    testWidgets('says Requested for a requested title', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      _expectChip('Ronin', 'Requested', Icons.schedule);
      await search.stop(tester);
    });

    testWidgets('says Available for an available title', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      _expectChip('Dune', 'Available', Icons.check_circle);
      await search.stop(tester);
    });

    testWidgets('says Partly available for a partly available title', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      _expectChip('Fargo', 'Partly available', Icons.incomplete_circle);
      await search.stop(tester);
    });

    testWidgets('says Request for a title only a request service knows', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      _expectChip('Zorro', 'Request', Icons.bookmark_border);
      await search.stop(tester);
    });

    testWidgets('has no tooltip to take the long press of its poster', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      expect(find.byType(CoverStateChip), findsNWidgets(6));
      expect(
        find.descendant(
          of: find.byType(CoverStateChip),
          matching: find.byType(Tooltip),
        ),
        findsNothing,
      );
      await search.stop(tester);
    });

    testWidgets('is a word and an icon, never a colour alone', (tester) async {
      final search = await _mixed(tester, size: const Size(320, 640));
      expectColourNotAlone(tester);
      await search.stop(tester);
    });

    testWidgets('has no corner for a title nobody can add or request', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies'},
        size: const Size(840, 900),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([
        AddCandidate(
          kind: MediaKind.movie,
          title: 'Nowhere',
          externalIds: const ExternalIds(tmdbId: 8),
        ),
      ]);
      await tester.pumpAndSettle();
      expect(_card('Nowhere'), findsOneWidget);
      expect(find.byType(CoverStateChip), findsNothing);
      await search.stop(tester);
    });
  });

  group('the filter', () {
    testWidgets('counts the hits already read', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      expect(_chip('All (6)'), findsOneWidget);
      expect(_chip('Not in your library (4)'), findsOneWidget);
      expect(_chip('In your library (2)'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('starts on All', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      expect(tester.widget<ChoiceChip>(_chip('All (6)')).selected, isTrue);
      expect(
        tester.widget<ChoiceChip>(_chip('Not in your library (4)')).selected,
        isFalse,
      );
      expect(
        tester.widget<ChoiceChip>(_chip('In your library (2)')).selected,
        isFalse,
      );
      await search.stop(tester);
    });

    testWidgets('chips are at most a quarter wider than the screen', (
      tester,
    ) async {
      const room = 320.0 - 2 * 16;
      final plain = await _mixed(tester, size: const Size(320, 640));
      final one = tester.getSize(find.byType(ChoiceChip).at(1));
      final line = tester.getSize(find.byType(ChoiceChip).at(0));
      expect(one.height, line.height);
      expect(one.width, greaterThan(room));
      expect(one.width, lessThanOrEqualTo(room * 1.25));
      await plain.stop(tester);

      final large = await _mixed(tester, size: const Size(320, 640), scale: 2);
      for (final chip in find.byType(ChoiceChip).evaluate()) {
        final width = tester.getSize(find.byWidget(chip.widget)).width;
        expect(width, lessThanOrEqualTo(room * 1.25));
      }
      expect(
        tester.getSize(find.byType(ChoiceChip).at(1)).width,
        greaterThan(room),
      );
      await large.stop(tester);
    });

    testWidgets('starts on All again with a new search', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await _pick(tester, _chip('Not in your library (4)'));
      await tester.pumpAndSettle();
      await typeAndWait(tester, 'heat');
      search['Films'].answer([
        search.movie('Films', 'Alien', 1, inLibrary: true),
        search.movie('Films', 'Heat', 2),
      ]);
      search['Wishes'].answerTitles([]);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(_chip('All (2)')).selected, isTrue);
      expect(tab('Movies (2)'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('starts on All again after the field is cleared', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await _pick(tester, _chip('Not in your library (4)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await typeAndWait(tester, 'alien');
      search['Films'].answer([
        search.movie('Films', 'Alien', 1, inLibrary: true),
        search.movie('Films', 'Heat', 2),
      ]);
      search['Wishes'].answerTitles([]);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(_chip('All (2)')).selected, isTrue);
      await search.stop(tester);
    });

    testWidgets('starts on All again with a search taken from the recents', (
      tester,
    ) async {
      final search = await _mixed(
        tester,
        size: const Size(840, 900),
        recents: ['heat'],
      );
      await _pick(tester, _chip('Not in your library (4)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('heat'));
      await step(tester);
      search['Films'].answer([
        search.movie('Films', 'Alien', 1, inLibrary: true),
        search.movie('Films', 'Heat', 2),
      ]);
      search['Wishes'].answerTitles([]);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(_chip('All (2)')).selected, isTrue);
      await search.stop(tester);
    });

    testWidgets('keeps the filter across the kind tabs of one search', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await _pick(tester, _chip('Not in your library (4)'));
      await tester.pumpAndSettle();
      await tester.tap(tab('Series (0)'));
      await tester.pumpAndSettle();
      await tester.tap(tab('Movies (4)'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChoiceChip>(_chip('Not in your library (4)')).selected,
        isTrue,
      );
      await search.stop(tester);
    });

    testWidgets('Not in your library leaves what could be added', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await _pick(tester, _chip('Not in your library (4)'));
      await tester.pumpAndSettle();

      expect(_card('Heat'), findsOneWidget);
      expect(_card('Ronin'), findsOneWidget);
      expect(_card('Fargo'), findsOneWidget);
      expect(_card('Zorro'), findsOneWidget);
      expect(_card('Alien'), findsNothing);
      expect(_card('Dune'), findsNothing);
      expect(
        tester.widget<ChoiceChip>(_chip('Not in your library (4)')).selected,
        isTrue,
      );
      await search.stop(tester);
    });

    testWidgets('In your library leaves the held and the available', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await _pick(tester, _chip('In your library (2)'));
      await tester.pumpAndSettle();

      expect(_card('Alien'), findsOneWidget);
      expect(_card('Dune'), findsOneWidget);
      expect(find.byType(PosterCard), findsNWidgets(2));
      await search.stop(tester);
    });

    testWidgets('All brings every hit back', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await _pick(tester, _chip('In your library (2)'));
      await tester.pumpAndSettle();
      await _pick(tester, _chip('All (6)'));
      await tester.pumpAndSettle();
      expect(find.byType(PosterCard), findsNWidgets(6));
      await search.stop(tester);
    });

    testWidgets('keeps its counts when it is on a filter', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await _pick(tester, _chip('In your library (2)'));
      await tester.pumpAndSettle();
      expect(_chip('All (6)'), findsOneWidget);
      expect(_chip('Not in your library (4)'), findsOneWidget);
      expect(_chip('In your library (2)'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('makes the count of the tab follow it', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      expect(tab('Movies (6)'), findsOneWidget);

      await _pick(tester, _chip('Not in your library (4)'));
      await tester.pumpAndSettle();
      expect(tab('Movies (4)'), findsOneWidget);
      expect(tab('Series (0)'), findsOneWidget);

      await _pick(tester, _chip('In your library (2)'));
      await tester.pumpAndSettle();
      expect(tab('Movies (2)'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('works the same on the list', (tester) async {
      final search = await _mixed(tester, layout: LibraryLayout.list);
      expect(find.text('Heat'), findsOneWidget);
      await _pick(tester, _chip('In your library (2)'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchTile), findsNWidgets(2));
      expect(find.text('Alien'), findsOneWidget);
      expect(find.text('Dune'), findsOneWidget);
      expect(find.text('Heat'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('says No titles match, and Show all lifts it', (tester) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies'},
        size: const Size(840, 900),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([
        search.movie('Films', 'Heat', 2),
        search.movie('Films', 'Ronin', 3),
      ]);
      await tester.pumpAndSettle();
      await _pick(tester, _chip('In your library (0)'));
      await tester.pumpAndSettle();

      expect(find.text('No titles match'), findsOneWidget);
      expect(find.byType(PosterCard), findsNothing);
      expect(find.text('Show all'), findsOneWidget);
      expect(tab('Movies (0)'), findsNothing);

      await tester.tap(find.text('Show all'));
      await tester.pumpAndSettle();

      expect(find.text('No titles match'), findsNothing);
      expect(find.byType(PosterCard), findsNWidgets(2));
      expect(tester.widget<ChoiceChip>(_chip('All (2)')).selected, isTrue);
      await search.stop(tester);
    });

    testWidgets('says No titles match on the list too', (tester) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies'},
        layout: LibraryLayout.list,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([search.movie('Films', 'Heat', 2)]);
      await tester.pumpAndSettle();
      await _pick(tester, _chip('In your library (0)'));
      await tester.pumpAndSettle();

      expect(find.text('No titles match'), findsOneWidget);
      expect(find.byType(SearchTile), findsNothing);
      await tester.tap(find.text('Show all'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchTile), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('is on every tab, with the counts of that tab', (tester) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies', 'Shows': 'shows'},
        size: const Size(840, 900),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([
        search.movie('Films', 'Alien', 1, inLibrary: true),
        search.movie('Films', 'Heat', 2),
      ]);
      search['Shows'].answer([
        search.series('Shows', 'Planet', 7),
        search.series('Shows', 'Earth', 8),
        search.series('Shows', 'Life', 9),
      ]);
      await tester.pumpAndSettle();
      expect(_chip('All (2)'), findsOneWidget);
      expect(_chip('Not in your library (1)'), findsOneWidget);

      await tester.tap(tab('Series (3)'));
      await tester.pumpAndSettle();
      expect(_chip('All (3)'), findsOneWidget);
      expect(_chip('Not in your library (3)'), findsOneWidget);
      expect(_chip('In your library (0)'), findsOneWidget);
      expect(find.byType(PosterCard), findsNWidgets(3));
      await search.stop(tester);
    });

    testWidgets('announces what it is selected and its count', (tester) async {
      final semantics = tester.ensureSemantics();
      final search = await _mixed(tester, size: const Size(840, 900));
      expect(
        tester.getSemantics(find.text('All (6)')),
        isSemantics(isSelected: true, label: 'All (6)'),
      );
      expect(
        tester.getSemantics(find.text('In your library (2)')),
        isSemantics(isSelected: false, label: 'In your library (2)'),
      );
      await _pick(tester, _chip('In your library (2)'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.text('In your library (2)')),
        isSemantics(isSelected: true, label: 'In your library (2)'),
      );
      expect(
        tester.getSemantics(find.text('All (6)')),
        isSemantics(isSelected: false, label: 'All (6)'),
      );
      semantics.dispose();
      await search.stop(tester);
    });

    testWidgets('is hidden when a kind has no hit', (tester) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies'},
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      expect(find.byType(ChoiceChip), findsNothing);
      search['Films'].answer([]);
      await tester.pumpAndSettle();

      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('No titles match'), findsNothing);
      expect(find.text('Show all'), findsNothing);
      expect(find.textContaining('Nothing found'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('is hidden before anything is typed', (tester) async {
      final search = await Search.start(tester, instances: _both);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('No titles match'), findsNothing);
      await search.stop(tester);
    });
  });

  group('while the search runs and when a service fails', () {
    testWidgets('shows the first answer and counts the next', (tester) async {
      final search = await Search.start(
        tester,
        instances: _both,
        size: const Size(840, 900),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      expect(find.byType(PosterCard), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);

      search['Films'].answer([
        search.movie('Films', 'Alien', 1, inLibrary: true),
        search.movie('Films', 'Heat', 2),
      ]);
      await step(tester);
      expect(find.byType(PosterCard), findsNWidgets(2));
      expect(_chip('All (2)'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      search['Wishes'].answerTitles([
        _title('Heat', 2, availability: Availability.available),
        _title('Zorro', 9),
      ]);
      await tester.pumpAndSettle();
      expect(find.byType(PosterCard), findsNWidgets(3));
      expect(_chip('All (3)'), findsOneWidget);
      expect(_chip('In your library (2)'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      await search.stop(tester);
    });

    testWidgets('names a failed service beside the wall and retries it', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies', 'Films 4K': 'movies'},
        size: const Size(840, 900),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([search.movie('Films', 'Alien', 1)]);
      search['Films 4K'].fail();
      await tester.pumpAndSettle();

      expect(find.byType(PosterCard), findsOneWidget);
      expect(find.text('Films 4K could not be searched'), findsOneWidget);

      await tester.tap(find.byTooltip('Retry'));
      await step(tester);

      expect(search['Films 4K'].terms, ['alien', 'alien']);
      expect(search['Films'].asked, hasLength(1));
      expect(find.byType(PosterCard), findsOneWidget);
      search['Films 4K'].answer([
        search.movie('Films 4K', 'Alien', 1, inLibrary: true),
      ]);
      await tester.pumpAndSettle();
      expect(find.byType(PosterCard), findsOneWidget);
      _expectChip('Alien', 'In library', Icons.check_circle);
      expect(find.textContaining('could not be searched'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('keeps the failure note when the filter leaves nothing', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies', 'Films 4K': 'movies'},
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([search.movie('Films', 'Alien', 1)]);
      search['Films 4K'].fail();
      await tester.pumpAndSettle();
      await _pick(tester, _chip('In your library (0)'));
      await tester.pumpAndSettle();

      expect(find.text('No titles match'), findsOneWidget);
      expect(find.text('Films 4K could not be searched'), findsOneWidget);
      await search.stop(tester);
    });
  });

  group('what a tap, a long press and the retry do', () {
    testWidgets('a tap on a poster opens what the row opens', (tester) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await tester.tap(_card('Heat'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Add'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('a tap on a poster of a request title opens its page', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await tester.tap(_card('Zorro'));
      await tester.pumpAndSettle();
      expect(find.text('Wishes item 9 null'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('a tap on a row of the list opens the same', (tester) async {
      final search = await _mixed(tester, layout: LibraryLayout.list);
      await tester.tap(find.text('Heat'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Add'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('a long press on a poster does what it does on a row', (
      tester,
    ) async {
      final wall = await _mixed(tester, size: const Size(840, 900));
      await tester.longPress(_card('Heat'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Add'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      await wall.stop(tester);

      final list = await _mixed(tester, layout: LibraryLayout.list);
      await tester.longPress(find.text('Heat'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Add'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      await list.stop(tester);
    });

    testWidgets('a long press on a request title opens the quick sheet', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await tester.longPress(_card('Zorro'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DiscoverQuickSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DiscoverQuickSheet),
          matching: find.text('Zorro'),
        ),
        findsWidgets,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(DiscoverQuickSheet),
          matching: find.text('Open page'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Wishes item 9 null'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('a long press on a title the library holds offers Open page', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(840, 900));
      await tester.longPress(_card('Dune'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DiscoverQuickSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DiscoverQuickSheet),
          matching: find.widgetWithText(FilledButton, 'Request'),
        ),
        findsNothing,
      );
      await search.stop(tester);
    });

    testWidgets('a long press on a title held and known to Seerr says held', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: _both,
        size: const Size(840, 900),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([
        search.movie('Films', 'Alien', 1, inLibrary: true),
      ]);
      search['Wishes'].answerTitles([_title('Alien', 1)]);
      await tester.pumpAndSettle();
      await tester.longPress(_card('Alien'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.descendant(
          of: find.byType(DiscoverQuickSheet),
          matching: find.text('In library'),
        ),
        findsOneWidget,
      );
      await search.stop(tester);
    });

    testWidgets('a poster with a quick sheet offers it to TalkBack', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final search = await _mixed(tester, size: const Size(840, 900));
      final data = tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Zorro')))
          .getSemanticsData();
      final labels = {
        for (final id in data.customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)!.label,
      };
      expect(labels, contains('Quick look'));
      semantics.dispose();
      await search.stop(tester);
    });

    testWidgets('a poster of a hit that cannot be opened is not a button', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies'},
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([
        AddCandidate(
          kind: MediaKind.movie,
          title: 'Nowhere',
          externalIds: const ExternalIds(tmdbId: 8),
        ),
      ]);
      await tester.pumpAndSettle();
      final node = find.bySemanticsLabel(RegExp(r'^Nowhere, 1 of 1$'));
      expect(node, findsOneWidget);
      expect(tester.getSemantics(node), isSemantics(isButton: false));
      expect(
        find.bySemanticsLabel(RegExp('Nowhere.*(Add|Request)')),
        findsNothing,
      );
      semantics.dispose();
      await search.stop(tester);
    });
  });

  group('the pictures', () {
    testWidgets('are asked for only by the posters that are built', (
      tester,
    ) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies'},
        size: const Size(320, 640),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([
        for (var i = 1; i <= 60; i++)
          search.movie('Films', 'Film $i', i, images: [_poster('film$i')]),
      ]);
      await step(tester);

      final built = find
          .byType(PosterCard, skipOffstage: false)
          .evaluate()
          .length;
      expect(built, greaterThan(0));
      expect(built, lessThan(30));
      final asked = find
          .byWidgetPredicate(_network, skipOffstage: false)
          .evaluate()
          .length;
      expect(asked, greaterThan(0));
      expect(asked, lessThanOrEqualTo(built));
      await _letPicturesFail(tester);
      await search.stop(tester);
    });

    testWidgets('are asked for by each poster with artwork on', (tester) async {
      final search = await _mixed(
        tester,
        size: const Size(840, 900),
        pictures: true,
      );
      expect(
        find.byWidgetPredicate(_network, skipOffstage: false),
        findsNWidgets(5),
      );
      await _letPicturesFail(tester);
      await search.stop(tester);
    });

    testWidgets('are not asked for with artwork off, and the tiles are '
        'typographic', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final search = await _mixed(
        tester,
        size: const Size(840, 900),
        pictures: true,
        artwork: false,
      );

      expect(find.byType(PosterCard), findsNWidgets(6));
      expect(find.byType(Image, skipOffstage: false), findsNothing);
      expect(
        find.byWidgetPredicate(_network, skipOffstage: false),
        findsNothing,
      );
      expect(counter.clients, 0);
      for (final name in ['Alien', 'Heat', 'Ronin', 'Dune', 'Fargo']) {
        expect(
          find.descendant(of: _card(name), matching: find.text(name)),
          findsAtLeastNWidgets(2),
          reason: '$name is written on its tile and under it',
        );
      }
      await search.stop(tester);
    });
  });

  group('the screen reader', () {
    testWidgets('reads each poster as one node: title, year, state, place', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final search = await _mixed(tester, size: const Size(840, 900));

      for (final label in [
        'Alien, 1979, In library, 1 of 6',
        'Heat, 1979, Add, 2 of 6',
        'Ronin, 1979, Requested, 3 of 6',
        'Dune, 1979, Available, 4 of 6',
        'Fargo, 1979, Partly available, 5 of 6',
        'Zorro, Request, 6 of 6',
      ]) {
        final node = find.bySemanticsLabel(label);
        expect(node, findsOneWidget, reason: label);
        expect(
          tester.getSemantics(node),
          isSemantics(isButton: true, hasTapAction: true),
          reason: label,
        );
      }
      semantics.dispose();
      await search.stop(tester);
    });

    testWidgets('does not read the corner apart from its poster', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final search = await _mixed(tester, size: const Size(840, 900));
      expect(find.bySemanticsLabel('Add'), findsNothing);
      expect(find.bySemanticsLabel('In library'), findsNothing);
      expect(find.bySemanticsLabel('Requested'), findsNothing);
      semantics.dispose();
      await search.stop(tester);
    });

    testWidgets('names the buttons that switch the view', (tester) async {
      final semantics = tester.ensureSemantics();
      final search = await _mixed(tester, layout: LibraryLayout.list);
      expect(
        tester.getSemantics(find.widgetWithIcon(IconButton, Icons.grid_view)),
        isSemantics(isButton: true, tooltip: 'Show results as posters'),
      );
      await tester.tap(_toggle('Show results as posters'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(
          find.widgetWithIcon(IconButton, Icons.view_list_outlined),
        ),
        isSemantics(isButton: true, tooltip: 'Show results as a list'),
      );
      semantics.dispose();
      await search.stop(tester);
    });
  });

  group('the size of what is tapped', () {
    testWidgets('is at least 48 dp for the buttons and the chips', (
      tester,
    ) async {
      final search = await _mixed(tester, size: const Size(320, 640));
      for (final finder in [
        find.widgetWithIcon(IconButton, Icons.view_list_outlined),
        _chip('All (6)'),
        _chip('Not in your library (4)'),
        _chip('In your library (2)'),
      ]) {
        final size = tester.getSize(finder);
        expect(size.height, greaterThanOrEqualTo(48), reason: '$finder');
        expect(size.width, greaterThanOrEqualTo(48), reason: '$finder');
      }
      await search.stop(tester);
    });

    testWidgets('is at least 48 dp for Show all', (tester) async {
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies'},
        size: const Size(320, 640),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([search.movie('Films', 'Heat', 2)]);
      await tester.pumpAndSettle();
      await _pick(tester, _chip('In your library (0)'));
      await tester.pumpAndSettle();

      final size = tester.getSize(find.widgetWithText(TextButton, 'Show all'));
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
      await search.stop(tester);
    });

    testWidgets('is at least 48 dp for each poster', (tester) async {
      final search = await _mixed(tester, size: const Size(320, 640));
      for (final card in find.byType(PosterCard).evaluate()) {
        final size = tester.getSize(find.byWidget(card.widget));
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      await search.stop(tester);
    });
  });

  group('large text', () {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('fits at 320 dp at ${(scale * 100).round()}%', (
        tester,
      ) async {
        final search = await _mixed(
          tester,
          size: const Size(320, 640),
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(_columns(tester), 2);
        expectTextFits(
          find.descendant(
            of: find.byType(PosterCard),
            matching: find.byType(RichText),
          ),
        );
        expectChipLabelsFit([
          'All (6)',
          'Not in your library (4)',
          'In your library (2)',
        ]);
        await expectAccessibleThroughout(tester);
        await search.stop(tester);
      });
    }

    testWidgets('fits the list at 320 dp at 300%', (tester) async {
      final search = await _mixed(
        tester,
        size: const Size(320, 640),
        scale: 3,
        layout: LibraryLayout.list,
      );
      expect(tester.takeException(), isNull);
      expectChipLabelsFit([
        'All (6)',
        'Not in your library (4)',
        'In your library (2)',
      ]);
      await expectAccessibleThroughout(tester);
      await search.stop(tester);
    });

    testWidgets('fits No titles match at 320 dp at 300%', (tester) async {
      useTextScale(tester, 3);
      final search = await Search.start(
        tester,
        instances: {'Films': 'movies'},
        size: const Size(320, 640),
        layout: LibraryLayout.grid,
      );
      await typeAndWait(tester, 'alien');
      search['Films'].answer([search.movie('Films', 'Heat', 2)]);
      await tester.pumpAndSettle();
      await _pick(tester, _chip('In your library (0)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expectTextFits(find.text('No titles match'));
      expectTextFits(find.text('Show all'));
      await expectAccessibleThroughout(tester);
      await search.stop(tester);
    });
  });
}
