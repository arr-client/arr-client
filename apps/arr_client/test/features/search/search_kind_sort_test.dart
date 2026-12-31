library;

import 'dart:io';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/navigation/router.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/search/search_filter_row.dart';
import 'package:arr_client/features/search/search_kind_row.dart';
import 'package:arr_client/features/search/search_notifier.dart';
import 'package:arr_client/features/search/search_standing.dart';
import 'package:arr_client/features/search/search_tile.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import 'search_screen_test.dart' show Search, Server, step, tab, typeAndWait;

const _all = {'Films': 'movies', 'Wishes': 'requests', 'Shows': 'shows'};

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
  double? rating,
  DateTime? released,
}) => DiscoveryTitle(
  tmdbId: tmdb,
  mediaType: DiscoveryMediaType.movie,
  title: name,
  rating: rating,
  releaseDate: released,
  availability: Availability.unknown,
  availability4k: Availability.unknown,
);

PersonHit _person(Search search, int id, String name, {bool photo = false}) =>
    PersonHit(
      id: id,
      name: name,
      knownFor: 'Up',
      photo: photo
          ? MediaImage(
              type: MediaImageType.headshot,
              remoteUrl: Uri.parse('https://images.invalid/person-$id.jpg'),
            )
          : null,
      route: ModuleRoute(
        instanceId: search.ids['Wishes']!,
        path: 'requests/items/$id',
      ),
    );

Future<Search> _start(
  WidgetTester tester, {
  Size size = const Size(400, 2000),
  double scale = 1,
  bool artwork = true,
  bool photos = false,
  bool people = true,
  bool shows = true,
  String? sort,
  List<String> recents = const [],
  Brightness? brightness,
  bool trueBlack = false,
  bool rtl = false,
}) async {
  if (scale != 1) useTextScale(tester, scale);
  if (brightness != null) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }
  final wishes = Server()..searchesPeople = true;
  final search = await Search.start(
    tester,
    instances: _all,
    size: size,
    artwork: artwork,
    layout: LibraryLayout.list,
    sort: sort,
    recents: recents,
    served: {'Wishes': wishes},
  );
  if (trueBlack) {
    await search.app.services.preferences.setTrueBlack(true);
    await tester.pumpAndSettle();
  }
  if (rtl) {
    final router = createRouter(search.app.services.modules);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(search.app.services)],
        retry: (_, _) => null,
        child: MaterialApp.router(
          theme: ArrTheme.light(),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
  }
  if (people) {
    wishes.people = [
      _person(search, 7001, 'Ana Lee', photo: photos),
      _person(search, 7002, 'Bo Kim', photo: photos),
    ];
  }
  await typeAndWait(tester, 'dune');
  search['Films'].answer([
    search.movie('Films', 'Alien', 1, inLibrary: true),
    search.movie('Films', 'Heat', 2),
  ]);
  search['Wishes'].answerTitles([
    _title('Alien', 1, rating: 8.1, released: DateTime.utc(1979, 5, 25)),
    _title('Heat', 2, rating: 8.3, released: DateTime.utc(1995, 12, 15)),
    _title('Dune', 4, rating: 8.0, released: DateTime.utc(2021, 10, 22)),
    _title('Fargo', 5),
    _title('Zorro', 9, rating: 7.0, released: DateTime.utc(1998, 6, 1)),
    _title('Ronin', 3, rating: 8.0, released: DateTime.utc(1998, 6, 1)),
  ]);
  search['Shows'].answer([if (shows) search.series('Shows', 'Planet', 77)]);
  await step(tester);
  await tester.pumpAndSettle();
  return search;
}

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

Future<void> _pick(WidgetTester tester, String label) async {
  await tester.ensureVisible(_chip(label));
  await tester.pumpAndSettle();
  await tester.tap(_chip(label));
}

Finder _sort(String current) =>
    find.widgetWithText(OutlinedButton, 'Sort: $current');

List<String> _order(WidgetTester tester) {
  final tiles = [
    for (final element in find.byType(SearchTile).evaluate())
      (
        (element.widget as SearchTile).hit.title,
        tester.getTopLeft(find.byWidget(element.widget)).dy,
      ),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final (title, _) in tiles) title];
}

Future<void> _sortBy(WidgetTester tester, String current, String next) async {
  await tester.tap(_sort(current));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MenuItemButton, next));
  await tester.pumpAndSettle();
}

bool _checked(WidgetTester tester, String label) {
  final chip = tester.widget<ChoiceChip>(_chip(label));
  final mark = find.descendant(
    of: _chip(label),
    matching: find.byIcon(Icons.check),
  );
  expect(chip.selected, mark.evaluate().isNotEmpty, reason: label);
  return chip.selected;
}

void main() {
  group('The kind chips', () {
    testWidgets('offer each kind that has results, with its count', (
      tester,
    ) async {
      final search = await _start(tester);

      expect(_chip('Movies (6)'), findsOneWidget);
      expect(_chip('Series (1)'), findsOneWidget);
      expect(_chip('People (2)'), findsOneWidget);
      expect(_checked(tester, 'Movies (6)'), isTrue);
      expect(_checked(tester, 'Series (1)'), isFalse);
      expect(_checked(tester, 'People (2)'), isFalse);
      expect(search['Wishes'].terms, ['dune']);
      await search.stop(tester);
    });

    testWidgets('do not offer a kind with no results', (tester) async {
      final search = await _start(tester, shows: false);

      expect(_chip('Movies (6)'), findsOneWidget);
      expect(_chip('People (2)'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Series (0)'), findsNothing);
      expect(find.byType(ChoiceChip).evaluate().length, 2 + 3);
      await search.stop(tester);
    });

    testWidgets('are not offered when there is only one kind to show', (
      tester,
    ) async {
      final search = await _start(tester, shows: false, people: false);

      expect(find.byType(SearchKindRow, skipOffstage: false), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SearchKindRow, skipOffstage: false),
          matching: find.byType(ChoiceChip, skipOffstage: false),
        ),
        findsNothing,
      );
      expect(find.byType(ChoiceChip).evaluate().length, 3);
      await search.stop(tester);
    });

    testWidgets('People narrows the results to the people', (tester) async {
      final search = await _start(tester);

      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      expect(_checked(tester, 'People (2)'), isTrue);
      expect(_checked(tester, 'Movies (6)'), isFalse);
      expect(find.text('Ana Lee'), findsOneWidget);
      expect(find.text('Bo Kim'), findsOneWidget);
      expect(find.byType(SearchTile), findsNothing);
      expect(find.byType(SearchFilterRow), findsNothing);
      await search.stop(tester);
    });

    testWidgets('Movies restores the titles after People', (tester) async {
      final search = await _start(tester);
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      await _pick(tester, 'Movies (6)');
      await tester.pumpAndSettle();

      expect(_checked(tester, 'Movies (6)'), isTrue);
      expect(_checked(tester, 'People (2)'), isFalse);
      expect(find.byType(SearchTile), findsWidgets);
      expect(find.byType(SearchFilterRow), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('Series shows only the series', (tester) async {
      final search = await _start(tester);

      await _pick(tester, 'Series (1)');
      await tester.pumpAndSettle();

      expect(_checked(tester, 'Series (1)'), isTrue);
      expect(_checked(tester, 'Movies (6)'), isFalse);
      expect(find.text('Planet'), findsOneWidget);
      expect(find.text('Heat'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('People then Series leaves the people', (tester) async {
      final search = await _start(tester);
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      await _pick(tester, 'Series (1)');
      await tester.pumpAndSettle();

      expect(find.text('Ana Lee'), findsNothing);
      expect(find.text('Planet'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('People is left again by the tab of Movies', (tester) async {
      final search = await _start(tester);
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      await tester.tap(tab('Movies (6)'));
      await tester.pumpAndSettle();

      expect(find.byType(SearchTile), findsWidgets);
      expect(_checked(tester, 'Movies (6)'), isTrue);
      await search.stop(tester);
    });

    testWidgets('combine with Not in your library', (tester) async {
      final search = await _start(tester);

      await _pick(tester, 'Not in your library (5)');
      await tester.pumpAndSettle();

      expect(_chip('Movies (5)'), findsOneWidget);
      expect(_order(tester), ['Heat', 'Dune', 'Fargo', 'Zorro', 'Ronin']);
      await _pick(tester, 'Series (1)');
      await tester.pumpAndSettle();
      expect(_chip('Series (1)'), findsOneWidget);
      expect(find.text('Planet'), findsOneWidget);
      await _pick(tester, 'Movies (5)');
      await tester.pumpAndSettle();
      expect(_checked(tester, 'Not in your library (5)'), isTrue);
      expect(_order(tester), ['Heat', 'Dune', 'Fargo', 'Zorro', 'Ronin']);
      await search.stop(tester);
    });

    testWidgets('combine with In your library', (tester) async {
      final search = await _start(tester);

      await _pick(tester, 'In your library (1)');
      await tester.pumpAndSettle();

      expect(_chip('Movies (1)'), findsOneWidget);
      expect(_order(tester), ['Alien']);
      await search.stop(tester);
    });
  });

  group('The People chip', () {
    testWidgets('counts at most the ten faces the row shows', (tester) async {
      final wishes = Server()..searchesPeople = true;
      final search = await Search.start(
        tester,
        instances: _all,
        size: const Size(400, 2000),
        layout: LibraryLayout.list,
        served: {'Wishes': wishes},
      );
      wishes.people = [
        for (var i = 0; i < 12; i++) _person(search, 7000 + i, 'Person $i'),
      ];
      await typeAndWait(tester, 'dune');
      search['Films'].answer([search.movie('Films', 'Heat', 2)]);
      search['Wishes'].answerTitles([_title('Heat', 2)]);
      search['Shows'].answer([]);
      await step(tester);
      await tester.pumpAndSettle();

      expect(_chip('People (10)'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('is left when a recent search is picked again', (tester) async {
      final search = await _start(tester, recents: ['dune']);
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.tap(find.text('dune'));
      await tester.pump(searchDebounce);
      await step(tester);
      search['Films'].answer([search.movie('Films', 'Heat', 2)]);
      search['Wishes'].answerTitles([_title('Heat', 2)]);
      search['Shows'].answer([]);
      await step(tester);
      await tester.pumpAndSettle();

      expect(find.byType(SearchTile), findsOneWidget);
      expect(find.text('Heat'), findsOneWidget);
      await search.stop(tester);
    });
  });

  group('The kind and the library filter', () {
    testWidgets('are reset when a recent search is picked again', (
      tester,
    ) async {
      final search = await _start(tester, recents: ['dune']);
      await _pick(tester, 'Not in your library (5)');
      await tester.pumpAndSettle();
      expect(_checked(tester, 'Not in your library (5)'), isTrue);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.tap(find.text('dune'));
      await tester.pump(searchDebounce);
      await step(tester);
      search['Films'].answer([
        search.movie('Films', 'Heat', 2),
        search.movie('Films', 'Alien', 1, inLibrary: true),
      ]);
      search['Wishes'].answerTitles([_title('Heat', 2), _title('Alien', 1)]);
      search['Shows'].answer([]);
      await step(tester);
      await tester.pumpAndSettle();

      expect(_checked(tester, 'All (2)'), isTrue);
      expect(_checked(tester, 'Not in your library (1)'), isFalse);
      expect(_order(tester), ['Heat', 'Alien']);
      await search.stop(tester);
    });

    testWidgets('People can be chosen from the Series tab', (tester) async {
      final search = await _start(tester);
      await tester.tap(tab('Series (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Ana Lee'), findsNothing);

      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      expect(_checked(tester, 'People (2)'), isTrue);
      expect(find.text('Ana Lee'), findsOneWidget);
      expect(find.text('Planet'), findsNothing);
      await search.stop(tester);
    });

    testWidgets('People is left by swiping to another tab', (tester) async {
      final search = await _start(tester);
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();
      expect(find.text('Ana Lee'), findsOneWidget);

      await tester.dragFrom(const Offset(200, 1700), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(find.text('Ana Lee'), findsNothing);
      expect(find.text('Planet'), findsOneWidget);
      expect(_checked(tester, 'Series (1)'), isTrue);
      expect(_checked(tester, 'People (2)'), isFalse);
      await search.stop(tester);
    });

    testWidgets('People chosen while the tab is still moving stays chosen', (
      tester,
    ) async {
      final search = await _start(tester, size: const Size(800, 2000));

      await tester.tap(_chip('Series (1)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final people = find.widgetWithText(ChoiceChip, 'People (2)');
      expect(people, findsNWidgets(2));
      tester.widget<ChoiceChip>(people.first).onSelected!(true);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(_checked(tester, 'People (2)'), isTrue);
      expect(find.text('Ana Lee'), findsOneWidget);
      expect(find.byType(SearchTile), findsNothing);
      await search.stop(tester);
    });

    testWidgets('a swipe between tabs without People changes nothing else', (
      tester,
    ) async {
      final search = await _start(tester);
      await _pick(tester, 'Not in your library (5)');
      await tester.pumpAndSettle();

      await tester.dragFrom(const Offset(200, 1700), const Offset(-300, 0));
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(200, 1700), const Offset(300, 0));
      await tester.pumpAndSettle();

      expect(_checked(tester, 'Movies (5)'), isTrue);
      expect(_checked(tester, 'Not in your library (5)'), isTrue);
      await search.stop(tester);
    });
  });

  group('The screen facing the other way', () {
    testWidgets('starts the chips at the right edge', (tester) async {
      final search = await _start(tester, rtl: true);

      final margin = pageMargin(tester.element(find.byType(SearchKindRow)));
      expect(tester.getTopRight(_chip('Movies (6)')).dx, 400 - margin);
      expect(
        tester.getTopRight(_chip('Movies (6)')).dx,
        greaterThan(tester.getTopRight(_chip('Series (1)')).dx),
      );
      expect(
        tester.getTopRight(_chip('Series (1)')).dx,
        greaterThan(tester.getTopRight(_chip('People (2)')).dx),
      );
      expect(
        tester.getTopRight(_sort('Best match')).dx,
        400 - screenMargin(400),
      );
      expect(
        tester.getTopRight(_chip('All (6)')).dx,
        lessThan(tester.getTopRight(_sort('Best match')).dx),
      );
      await search.stop(tester);
    });

    testWidgets('sorts and narrows as it does facing the other way', (
      tester,
    ) async {
      final search = await _start(tester, rtl: true);

      await _sortBy(tester, 'Best match', 'Newest');
      expect(_order(tester).first, 'Dune');
      expect(_order(tester).last, 'Fargo');
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();
      expect(find.text('Ana Lee'), findsOneWidget);
      expect(find.byType(SearchTile), findsNothing);
      expect(
        tester.getTopRight(_chip('People (2)')).dx,
        lessThan(400 - pageMargin(tester.element(find.byType(SearchKindRow)))),
      );
      await search.stop(tester);
    });

    testWidgets('opens the sort menu from the right edge', (tester) async {
      final search = await _start(tester, rtl: true);

      await tester.tap(_sort('Best match'));
      await tester.pumpAndSettle();

      final item = find.widgetWithText(MenuItemButton, 'Newest');
      expect(item, findsOneWidget);
      expect(tester.getTopRight(item).dx, lessThanOrEqualTo(400));
      expect(tester.getTopLeft(item).dx, greaterThanOrEqualTo(0));
      expect(tester.takeException(), isNull);
      await search.stop(tester);
    });
  });

  group('The sort', () {
    testWidgets('starts at Best match, in the order of the services', (
      tester,
    ) async {
      final search = await _start(tester);

      expect(_sort('Best match'), findsOneWidget);
      expect(_order(tester), [
        'Alien',
        'Heat',
        'Dune',
        'Fargo',
        'Zorro',
        'Ronin',
      ]);
      await search.stop(tester);
    });

    testWidgets('Newest puts the latest first and no date last', (
      tester,
    ) async {
      final search = await _start(tester);

      await _sortBy(tester, 'Best match', 'Newest');

      expect(_sort('Newest'), findsOneWidget);
      expect(_order(tester), [
        'Dune',
        'Zorro',
        'Ronin',
        'Heat',
        'Alien',
        'Fargo',
      ]);
      await search.stop(tester);
    });

    testWidgets('Highest rated puts the best first and no rating last', (
      tester,
    ) async {
      final search = await _start(tester);

      await _sortBy(tester, 'Best match', 'Highest rated');

      expect(_sort('Highest rated'), findsOneWidget);
      expect(_order(tester), [
        'Heat',
        'Alien',
        'Dune',
        'Ronin',
        'Zorro',
        'Fargo',
      ]);
      await search.stop(tester);
    });

    testWidgets('Best match restores the order of the services', (
      tester,
    ) async {
      final search = await _start(tester);
      await _sortBy(tester, 'Best match', 'Newest');

      await _sortBy(tester, 'Newest', 'Best match');

      expect(_order(tester), [
        'Alien',
        'Heat',
        'Dune',
        'Fargo',
        'Zorro',
        'Ronin',
      ]);
      await search.stop(tester);
    });

    testWidgets('keeps the People row above the titles', (tester) async {
      final search = await _start(tester);

      await _sortBy(tester, 'Best match', 'Newest');

      expect(
        tester.getTopLeft(find.text('Ana Lee')).dy,
        lessThan(tester.getTopLeft(find.byType(SearchFilterRow)).dy),
      );
      expect(
        tester.getTopLeft(find.text('Ana Lee')).dy,
        lessThan(tester.getTopLeft(find.text('Dune')).dy),
      );
      await search.stop(tester);
    });

    testWidgets('narrows with the library filter in the new order', (
      tester,
    ) async {
      final search = await _start(tester);
      await _sortBy(tester, 'Best match', 'Highest rated');

      await _pick(tester, 'Not in your library (5)');
      await tester.pumpAndSettle();

      expect(_order(tester), ['Heat', 'Dune', 'Ronin', 'Zorro', 'Fargo']);
      await search.stop(tester);
    });

    testWidgets('marks the sort in use with a check and says so', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final search = await _start(tester);
      await _sortBy(tester, 'Best match', 'Newest');

      await tester.tap(_sort('Newest'));
      await tester.pumpAndSettle();

      final chosen = find.widgetWithText(MenuItemButton, 'Newest');
      expect(
        find.descendant(of: chosen, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Newest, chosen'), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(MenuItemButton, 'Highest rated'),
          matching: find.byIcon(Icons.check),
        ),
        findsNothing,
      );
      semantics.dispose();
      await search.stop(tester);
    });

    testWidgets('is remembered for the profile that picked it', (tester) async {
      final search = await _start(tester);
      final preferences = search.app.services.preferences;
      final profile = await search.app.activeProfile;
      final other = await search.app.addProfile('Away');
      expect(await preferences.searchSort(profile), isNull);

      await _sortBy(tester, 'Best match', 'Newest');
      expect(await preferences.searchSort(profile), 'newest');
      expect(await preferences.searchSort(other), isNull);

      await _sortBy(tester, 'Newest', 'Highest rated');
      expect(await preferences.searchSort(profile), 'highestRated');
      await search.stop(tester);
    });

    testWidgets('is used again when the app starts', (tester) async {
      final search = await _start(tester, sort: 'newest');

      expect(_sort('Newest'), findsOneWidget);
      expect(_order(tester).first, 'Dune');
      expect(_order(tester).last, 'Fargo');
      await search.stop(tester);
    });

    testWidgets('is Best match when the saved name is not known', (
      tester,
    ) async {
      final search = await _start(tester, sort: 'oldest');

      expect(_sort('Best match'), findsOneWidget);
      await search.stop(tester);
    });
  });

  group('The choices', () {
    testWidgets('survive opening a title and going back', (tester) async {
      final search = await _start(tester);
      await _sortBy(tester, 'Best match', 'Newest');
      await _pick(tester, 'Not in your library (5)');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Heat'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchTile), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(_sort('Newest'), findsOneWidget);
      expect(_checked(tester, 'Not in your library (5)'), isTrue);
      expect(_chip('Movies (5)'), findsOneWidget);
      expect(_order(tester), ['Dune', 'Zorro', 'Ronin', 'Heat', 'Fargo']);
      await search.stop(tester);
    });

    testWidgets('keep People after opening a person and going back', (
      tester,
    ) async {
      final search = await _start(tester);
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bo Kim'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(_checked(tester, 'People (2)'), isTrue);
      expect(find.byType(SearchTile), findsNothing);
      await search.stop(tester);
    });

    testWidgets('keep the Series tab after going back', (tester) async {
      final search = await _start(tester);
      await _pick(tester, 'Series (1)');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Planet'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(_checked(tester, 'Series (1)'), isTrue);
      expect(find.text('Planet'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('reset when the query changes, but the sort stays', (
      tester,
    ) async {
      final search = await _start(tester);
      await _sortBy(tester, 'Best match', 'Newest');
      await _pick(tester, 'Not in your library (5)');
      await tester.pumpAndSettle();
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      await typeAndWait(tester, 'heat');
      search['Films'].answer([search.movie('Films', 'Heat', 2)]);
      search['Wishes'].answerTitles([
        _title('Heat', 2, released: DateTime.utc(1995)),
        _title('Heat 2', 12, released: DateTime.utc(2025)),
      ]);
      search['Shows'].answer([]);
      await step(tester);
      await tester.pumpAndSettle();

      expect(_checked(tester, 'All (2)'), isTrue);
      expect(_checked(tester, 'Not in your library (2)'), isFalse);
      expect(_checked(tester, 'Movies (2)'), isTrue);
      expect(_sort('Newest'), findsOneWidget);
      expect(_order(tester), ['Heat 2', 'Heat']);
      await search.stop(tester);
    });
  });

  group('The chips and the sort button', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets(
          'fit and are 48 dp tall at text $scale, ${brightness.name}, 320 dp wide',
          (tester) async {
            final search = await _start(
              tester,
              scale: scale,
              brightness: brightness,
              size: const Size(320, 2600),
            );

            expect(
              MediaQuery.textScalerOf(
                tester.element(find.byType(SearchKindRow)),
              ).scale(14),
              closeTo(14 * scale, 0.001),
            );
            for (final chip in find.byType(ChoiceChip).evaluate()) {
              expect(
                tester.getSize(find.byWidget(chip.widget)).height,
                greaterThanOrEqualTo(48),
              );
            }
            expect(
              tester.getSize(_sort('Best match')).height,
              greaterThanOrEqualTo(48),
            );
            for (final row in [SearchKindRow, SearchFilterRow]) {
              final text = find.descendant(
                of: find.byType(row),
                matching: find.byType(RichText),
              );
              expectTextFits(text);
              for (final element in text.evaluate()) {
                final paragraph = element.renderObject! as RenderParagraph;
                expect(
                  paragraph.didExceedMaxLines,
                  isFalse,
                  reason: '"${paragraph.text.toPlainText()}" is cut off',
                );
              }
            }
            expect(tester.takeException(), isNull);
            await search.stop(tester);
          },
        );
      }
    }

    testWidgets('fit on true black', (tester) async {
      final search = await _start(
        tester,
        scale: 3,
        brightness: Brightness.dark,
        trueBlack: true,
        size: const Size(320, 2600),
      );

      final text = find.descendant(
        of: find.byType(SearchKindRow),
        matching: find.byType(RichText),
      );
      expectTextFits(text);
      expect(tester.takeException(), isNull);
      await search.stop(tester);
    });

    testWidgets('meet the tap target guidelines at text 3.0', (tester) async {
      final semantics = tester.ensureSemantics();
      final search = await _start(
        tester,
        scale: 3,
        size: const Size(320, 2600),
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
      await search.stop(tester);
    });

    testWidgets('scroll sideways at 320 dp and text 3.0', (tester) async {
      final search = await _start(
        tester,
        scale: 3,
        size: const Size(320, 2600),
      );

      final scroller = find.descendant(
        of: find.byType(SearchKindRow),
        matching: find.byType(SingleChildScrollView),
      );
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: scroller, matching: find.byType(Scrollable)),
      );
      expect(scrollable.position.maxScrollExtent, greaterThan(0));
      await tester.drag(scroller, const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(0));
      await search.stop(tester);
    });

    testWidgets('are read as selected or not by a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final search = await _start(tester);

      expect(
        tester.getSemantics(_chip('Movies (6)')),
        isSemantics(
          label: 'Movies (6)',
          isSelected: true,
          isButton: true,
          hasTapAction: true,
          hasFocusAction: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );
      expect(
        tester.getSemantics(_chip('People (2)')),
        isSemantics(
          label: 'People (2)',
          isSelected: false,
          isButton: true,
          hasTapAction: true,
          hasFocusAction: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );
      semantics.dispose();
      await search.stop(tester);
    });

    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      testWidgets('start at the page margin on a $width dp screen', (
        tester,
      ) async {
        final search = await _start(tester, size: Size(width, 900));

        final margin = pageMargin(tester.element(find.byType(SearchKindRow)));
        expect(tester.getTopLeft(_chip('Movies (6)')).dx, margin);
        expect(tester.getTopLeft(_sort('Best match')).dx, screenMargin(width));
        await search.stop(tester);
      });
    }
  });

  group('The kind row facing the other way', () {
    Future<void> pump(
      WidgetTester tester,
      TextDirection direction,
      double width,
    ) async {
      tester.view.physicalSize = Size(width, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SearchKindRow(
                    choices: [
                      for (final name in ['One', 'Two'])
                        (
                          id: name,
                          label: name,
                          selected: name == 'One',
                          onSelected: () {},
                        ),
                    ],
                  ),
                  SearchFilterRow(
                    hits: const [],
                    selected: SearchFilter.all,
                    onSelected: (_) {},
                    margin: 16,
                    onSort: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('starts at the left edge in a left to right language', (
      tester,
    ) async {
      await pump(tester, TextDirection.ltr, 400);

      expect(tester.getTopLeft(_chip('One')).dx, 16);
      expect(
        tester.getTopLeft(_chip('One')).dx,
        lessThan(tester.getTopLeft(_chip('Two')).dx),
      );
      expect(
        tester
            .getTopLeft(find.widgetWithText(OutlinedButton, 'Sort: Best match'))
            .dx,
        16,
      );
    });

    testWidgets('starts at the right edge in a right to left language', (
      tester,
    ) async {
      await pump(tester, TextDirection.rtl, 400);

      expect(tester.getTopRight(_chip('One')).dx, 400 - 16);
      expect(
        tester.getTopRight(_chip('One')).dx,
        greaterThan(tester.getTopRight(_chip('Two')).dx),
      );
      expect(
        tester
            .getTopRight(
              find.widgetWithText(OutlinedButton, 'Sort: Best match'),
            )
            .dx,
        400 - 16,
      );
    });
  });

  group('People photos in the People view', () {
    testWidgets('are asked for with artwork on', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final search = await _start(tester, photos: true);
      await _pick(tester, 'People (2)');
      await step(tester);

      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                (widget.image is NetworkImage || widget.image is ResizeImage),
            skipOffstage: false,
          ),
        ),
        findsWidgets,
      );
      await settle(tester);
      await tester.pump(const Duration(seconds: 11));
      await settle(tester);
      await tester.pump(const Duration(seconds: 11));
      await search.stop(tester);
    });

    testWidgets('are not asked for with artwork off', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final search = await _start(tester, artwork: false, photos: true);
      await _pick(tester, 'People (2)');
      await tester.pumpAndSettle();

      expect(find.text('Ana Lee'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byType(Image, skipOffstage: false),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byType(FadeInImage, skipOffstage: false),
        ),
        findsNothing,
      );
      expect(counter.clients, 0);
      await search.stop(tester);
    });
  });
}
