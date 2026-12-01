/// User story 3, "Search for something and add it" (spec.md), in the running app
/// on a device, against servers that the test runs on the device itself.
///
/// The part of scenario 3 about artists and authors, whose immediate search
/// starts off every time, needs a Lidarr and a Readarr: it belongs to the test
/// of story 8 (T124).
library;

import 'package:arr_client/features/search/add/add_screen.dart';
import 'package:arr_client/features/search/search_request_status.dart';
import 'package:arr_client/features/search/search_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:seerr/seerr_module.dart';
import 'package:sonarr/sonarr_module.dart';
import 'package:ui/ui.dart';

import 'support/fake_search.dart';
import 'support/fake_seerr.dart';
import 'support/fake_server.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';

/// The English strings of the modules and of what they share.
late RadarrLocalizations radarrWords;
late SonarrLocalizations sonarrWords;
late SeerrLocalizations seerrWords;
final shared = lookupUiLocalizations(const Locale('en'));

void main() {
  setUpAll(() async {
    radarrWords = await RadarrLocalizations.delegate.load(const Locale('en'));
    sonarrWords = await SonarrLocalizations.delegate.load(const Locale('en'));
    seerrWords = await SeerrLocalizations.delegate.load(const Locale('en'));
  });

  // Scenarios 1 and 2, and the instance of scenario 3.
  appTest(
    'searches movie and series servers at once, marks who has each title, '
    'shows its details and adds it to the chosen instance',
    (app) async {
      const lights = FakeEntry('Harbor Lights', year: 2001, tmdbId: 101);
      const night = FakeEntry('Harbor Night', year: 2002, tmdbId: 102);
      const watch = FakeEntry(
        'Harbor Watch',
        year: 2003,
        tvdbId: 201,
        tmdbId: 301,
      );
      const patrol = FakeEntry(
        'Harbor Patrol',
        year: 2004,
        tvdbId: 202,
        tmdbId: 302,
      );
      const rail = FakeEntry('Harbor Rail', year: 2005, tvdbId: 203);
      final films = FakeCatalogue.radarr(
        apiKey: key,
        entries: [lights, night],
        held: [lights],
      );
      final copies = FakeCatalogue.radarr(
        apiKey: key,
        entries: [lights, night],
      );
      final shows = FakeCatalogue.sonarr(
        apiKey: key,
        entries: [watch, patrol, rail],
        held: [watch, patrol],
      );
      final anime = FakeCatalogue.sonarr(
        apiKey: key,
        entries: [watch, patrol, rail],
        held: [patrol],
      );
      final servers = await app.addCatalogues({
        'Films': films,
        'Films 4K': copies,
        'Shows': shows,
        'Anime': anime,
      });
      List<FakeAdd> writes() => [
        for (final catalogue in [films, copies, shows, anime])
          ...catalogue.writes,
      ];

      await app.search('harbor');
      await app.waitForResults(movies: 2, series: 3);
      // One search, of every server.
      for (final MapEntry(key: name, value: server) in servers.entries) {
        expect(FakeCatalogue.searches(server), ['harbor'], reason: name);
      }

      // Grouped by type, each once, and marked with who has it.
      String inLibrary(String names) => strings.searchInLibrary(names);
      expect(tile(lights.name), findsOneWidget);
      expect(inTile(lights.name, inLibrary('Films')), findsOneWidget);
      expect(tile(night.name), findsOneWidget);
      expect(
        find.descendant(
          of: tile(night.name),
          matching: find.byIcon(Icons.check_circle_outline),
        ),
        findsNothing,
      );
      expect(tile(watch.name), findsNothing);
      await app.showSeries(3);
      await app.waitFor(tile(watch.name));
      expect(inTile(watch.name, inLibrary('Shows')), findsOneWidget);
      expect(inTile(patrol.name, inLibrary('Shows, Anime')), findsOneWidget);
      expect(tile(lights.name), findsNothing);

      // Held by every series server: nothing left to add to.
      await app.openResult(patrol);
      await app.waitFor(find.text(strings.addNowhereLeft));
      for (final name in ['Shows', 'Anime']) {
        expect(app.button(strings.addOpenIn(name)), findsOneWidget);
      }
      expect(app.button(strings.addItem), findsNothing);
      await app.back();

      // Held by one series server: added to the other.
      await app.openResult(watch);
      expect(app.button(strings.addOpenIn('Shows')), findsOneWidget);
      expect(app.button(strings.addOpenIn('Anime')), findsNothing);
      await app.openSheet(watch);
      expect(app.chosen(strings.addTarget, 'Anime'), findsOneWidget);
      await app.tap(app.dropdown(strings.addTarget));
      expect(find.text(strings.addServiceHasIt('Shows')), findsWidgets);
      await app.tap(find.text('Anime').last);
      var expected = seriesBody(anime, watch);
      await app.send(anime, 'Anime', watch, expected);
      await app.back();

      // A series that none has: the other server than the first is chosen.
      await app.openResult(rail);
      await app.openSheet(rail);
      expect(app.chosen(strings.addTarget, 'Shows'), findsOneWidget);
      await app.choose(strings.addTarget, 'Anime');
      await app.waitFor(find.text(strings.addToService('Anime')));
      expected = seriesBody(anime, rail);
      await app.send(anime, 'Anime', rail, expected);
      await app.back();
      await app.tap(
        find.widgetWithText(Tab, strings.searchTabCount(strings.tabMovies, 2)),
      );

      // The details come first, and nothing is sent.
      await app.openResult(lights);
      expect(find.text('2001'), findsOneWidget);
      expect(find.text(lights.overview), findsOneWidget);
      expect(find.text(strings.addAlreadyIn), findsOneWidget);
      expect(app.button(strings.addOpenIn('Films')), findsOneWidget);
      expect(app.button(strings.addOpenIn('Films 4K')), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(films.writes, isEmpty);
      expect(copies.writes, isEmpty);

      // Held by one movie server: added to the other.
      await app.openSheet(lights);
      expect(app.chosen(strings.addTarget, 'Films 4K'), findsOneWidget);
      expected = movieBody(copies, lights);
      await app.send(copies, 'Films 4K', lights, expected);
      // Both have it now.
      await app.waitFor(app.button(strings.addOpenIn('Films 4K')));
      expect(app.button(strings.addItem), findsNothing);
      await app.back();

      // Held by none: either can be chosen, and only that one is sent it.
      await app.openResult(night);
      expect(find.text('2002'), findsOneWidget);
      expect(find.text(night.overview), findsOneWidget);
      expect(find.text(strings.addAlreadyIn), findsNothing);
      await app.openSheet(night);
      expect(app.chosen(strings.addTarget, 'Films'), findsOneWidget);
      await app.choose(strings.addTarget, 'Films 4K');
      await app.waitFor(find.text(strings.addToService('Films 4K')));
      expected = movieBody(copies, night);
      await app.send(copies, 'Films 4K', night, expected);

      expect(films.writes, isEmpty);
      expect(shows.writes, isEmpty);
      expect(writes(), hasLength(4));
    },
  );

  // Scenario 3, for movies.
  appTest('sends every choice for a movie and preselects the last ones, also '
      'after a restart', (app) async {
    const entries = [
      FakeEntry('Maple One', year: 2001, tmdbId: 1),
      FakeEntry('Maple Two', year: 2002, tmdbId: 2),
      FakeEntry('Maple Three', year: 2003, tmdbId: 3),
      FakeEntry('Maple Four', year: 2004, tmdbId: 4),
    ];
    final films = FakeCatalogue.radarr(apiKey: key, entries: entries);
    await app.addCatalogues({'Films': films});
    await app.search('maple');
    final [one, two, three, four] = entries;
    final firstFolder = strings.addFolderFree('/fake/movies', '1.0 GiB');

    // The first time: the first of each list, released, and searched at once.
    await app.openResult(one);
    await app.openSheet(one);
    app.expectChoices({
      strings.addTarget: 'Films',
      strings.addRootFolder: firstFolder,
      strings.addQualityProfile: 'HD',
      strings.addMonitor: radarrWords.monitorMovieOnly,
      strings.addMinimumAvailability: strings.addReleased,
    });
    expect(app.switchValue(strings.addSearchNow), isTrue);
    app.expectTags(const {});
    // Nothing of what a series has.
    expect(find.text(strings.addSeriesType), findsNothing);
    expect(find.text(strings.addSeasonFolders), findsNothing);
    var expected = movieBody(films, one);
    await app.send(films, 'Films', one, expected);
    await app.back();

    // Every choice changed.
    await app.openResult(two);
    await app.openSheet(two);
    await app.choose(strings.addRootFolder, '/fake/movies-two');
    await app.choose(strings.addQualityProfile, 'Ultra');
    await app.choose(strings.addMonitor, radarrWords.monitorMovieAndCollection);
    await app.choose(strings.addMinimumAvailability, strings.addInCinemas);
    await app.toggle(strings.addSearchNow, to: false);
    await app.tap(find.widgetWithText(FilterChip, 'family'));
    await app.tap(find.widgetWithText(FilterChip, 'kids'));
    Map<String, Object?> changed(FakeEntry entry) => movieBody(
      films,
      entry,
      folder: '/fake/movies-two',
      quality: 2,
      tags: [3, 4],
      monitor: 'movieAndCollection',
      availability: 'inCinemas',
      search: false,
    );
    expected = changed(two);
    await app.send(films, 'Films', two, expected);
    await app.back();

    void expectLast() {
      app.expectChoices({
        strings.addRootFolder: '/fake/movies-two',
        strings.addQualityProfile: 'Ultra',
        strings.addMonitor: radarrWords.monitorMovieAndCollection,
        strings.addMinimumAvailability: strings.addInCinemas,
      });
      expect(app.switchValue(strings.addSearchNow), isFalse);
      app.expectTags(const {'family', 'kids'});
    }

    // The next one has them, and sends them as they are.
    await app.openResult(three);
    await app.openSheet(three);
    expectLast();
    expected = changed(three);
    await app.send(films, 'Films', three, expected);

    // And so has the app when it is opened again.
    await app.restart();
    await app.search('maple');
    await app.openResult(four);
    await app.openSheet(four);
    expectLast();
    await app.choose(strings.addMonitor, radarrWords.monitorNone);
    await app.choose(strings.addMinimumAvailability, strings.addAnnounced);
    await app.toggle(strings.addSearchNow, to: true);
    await app.tap(find.widgetWithText(FilterChip, 'kids'));
    // Monitoring nothing is a movie that is not monitored.
    expected = movieBody(
      films,
      four,
      folder: '/fake/movies-two',
      quality: 2,
      tags: [3],
      monitor: 'none',
      monitored: false,
      availability: 'announced',
    );
    await app.send(films, 'Films', four, expected);
    expect(films.writes, hasLength(4));

    // It is on the server.
    await app.openOn('Films', four);
  });

  // Scenario 3, for series.
  appTest('sends every choice for a series and preselects the last ones, also '
      'after a restart', (app) async {
    const entries = [
      FakeEntry('Cedar One', year: 2001, tvdbId: 11, tmdbId: 1),
      FakeEntry('Cedar Two', year: 2002, tvdbId: 12, tmdbId: 2),
      FakeEntry('Cedar Three', year: 2003, tvdbId: 13, tmdbId: 3),
      FakeEntry('Cedar Four', year: 2004, tvdbId: 14, tmdbId: 4),
    ];
    final shows = FakeCatalogue.sonarr(apiKey: key, entries: entries);
    await app.addCatalogues({'Shows': shows});
    await app.search('cedar');
    final [one, two, three, four] = entries;
    final firstFolder = strings.addFolderFree('/fake/series', '1.0 GiB');

    // The first time: season folders, and no search of a whole series.
    await app.openResult(one);
    expect(find.text('2001'), findsOneWidget);
    expect(find.text(one.overview), findsOneWidget);
    await app.openSheet(one);
    app.expectChoices({
      strings.addTarget: 'Shows',
      strings.addRootFolder: firstFolder,
      strings.addQualityProfile: 'HD',
      strings.addMonitor: sonarrWords.monitorAll,
      strings.addSeriesType: strings.addSeriesTypeStandard,
    });
    expect(app.switchValue(strings.addSeasonFolders), isTrue);
    expect(app.switchValue(strings.addSearchNow), isFalse);
    app.expectTags(const {});
    // Nothing of what a movie has.
    expect(find.text(strings.addMinimumAvailability), findsNothing);
    var expected = seriesBody(shows, one);
    await app.send(shows, 'Shows', one, expected);
    await app.back();

    // Every choice changed.
    await app.openResult(two);
    await app.openSheet(two);
    await app.choose(strings.addRootFolder, '/fake/series-two');
    await app.choose(strings.addQualityProfile, 'Ultra');
    await app.choose(strings.addMonitor, sonarrWords.monitorFirstSeason);
    await app.choose(strings.addSeriesType, strings.addSeriesTypeAnime);
    await app.toggle(strings.addSeasonFolders, to: false);
    await app.toggle(strings.addSearchNow, to: true);
    await app.tap(find.widgetWithText(FilterChip, 'family'));
    await app.tap(find.widgetWithText(FilterChip, 'kids'));
    Map<String, Object?> changed(FakeEntry entry) => seriesBody(
      shows,
      entry,
      folder: '/fake/series-two',
      quality: 2,
      tags: [3, 4],
      monitor: 'firstSeason',
      type: 'anime',
      seasonFolder: false,
      search: true,
    );
    expected = changed(two);
    await app.send(shows, 'Shows', two, expected);
    await app.back();

    void expectLast() {
      app.expectChoices({
        strings.addRootFolder: '/fake/series-two',
        strings.addQualityProfile: 'Ultra',
        strings.addMonitor: sonarrWords.monitorFirstSeason,
        strings.addSeriesType: strings.addSeriesTypeAnime,
      });
      expect(app.switchValue(strings.addSeasonFolders), isFalse);
      expect(app.switchValue(strings.addSearchNow), isTrue);
      app.expectTags(const {'family', 'kids'});
    }

    // The next one has them, and sends them as they are.
    await app.openResult(three);
    await app.openSheet(three);
    expectLast();
    expected = changed(three);
    await app.send(shows, 'Shows', three, expected);

    // And so has the app when it is opened again.
    await app.restart();
    await app.search('cedar');
    await app.openResult(four);
    await app.openSheet(four);
    expectLast();
    await app.choose(strings.addMonitor, sonarrWords.monitorNone);
    await app.choose(strings.addSeriesType, strings.addSeriesTypeDaily);
    await app.toggle(strings.addSeasonFolders, to: true);
    await app.toggle(strings.addSearchNow, to: false);
    await app.tap(find.widgetWithText(FilterChip, 'family'));
    await app.tap(find.widgetWithText(FilterChip, 'kids'));
    expected = seriesBody(
      shows,
      four,
      folder: '/fake/series-two',
      quality: 2,
      monitor: 'none',
      type: 'daily',
    );
    await app.send(shows, 'Shows', four, expected);
    expect(shows.writes, hasLength(4));

    // It is on the server.
    await app.openOn('Shows', four);
  });

  // Scenario 4.
  appTest('shows what the other sources found when one fails, says which, and '
      'asks that one again', (app) async {
    const river = FakeEntry('Willow River', year: 2001, tmdbId: 1);
    const creek = FakeEntry('Willow Creek', year: 2002, tmdbId: 2);
    const grove = FakeEntry('Willow Grove', year: 2003, tvdbId: 3, tmdbId: 3);
    final films = FakeCatalogue.radarr(apiKey: key, entries: [river]);
    final attic = FakeCatalogue.radarr(apiKey: key, entries: [river, creek]);
    final shows = FakeCatalogue.sonarr(apiKey: key, entries: [grove]);
    final servers = await app.addCatalogues({
      'Films': films,
      'Attic': attic,
      'Shows': shows,
    });
    int searched(String name) => FakeCatalogue.searches(servers[name]!).length;

    attic.searchFails = true;
    await app.search('willow');
    final notice = find.text(strings.searchFailed('Attic'));
    await app.waitFor(notice);
    await app.waitForResults(movies: 1, series: 1);
    expect(tile(river.name), findsOneWidget);
    expect(tile(creek.name), findsNothing);
    // Why, as well as which.
    expect(find.text(shared.failureServerStatus('500')), findsOneWidget);
    for (final name in ['Films', 'Shows']) {
      expect(find.text(strings.searchFailed(name)), findsNothing);
    }

    // Asked again, only the one that failed.
    final before = {for (final name in servers.keys) name: searched(name)};
    attic.searchFails = false;
    await app.tap(find.byTooltip(shared.retry));
    await app.waitUntilGone(notice);
    await app.waitForResults(movies: 2, series: 1);
    expect(tile(river.name), findsOneWidget);
    expect(tile(creek.name), findsOneWidget);
    expect(searched('Attic'), before['Attic']! + 1);
    expect(searched('Films'), before['Films']);
    expect(searched('Shows'), before['Shows']);

    // The only source of a type: the type says that not all were asked.
    shows.searchFails = true;
    await app.enterInto(find.byType(TextField), 'willow g');
    await app.waitFor(find.text(strings.searchFailed('Shows')));
    await app.waitForResults(movies: 0, series: 0);
    await app.showSeries(0);
    await app.waitFor(find.text(strings.searchNothingFromRest('willow g')));
  });

  // Scenario 5.
  appTest('says of a title added elsewhere meanwhile that it is there, and '
      'opens it', (app) async {
    const road = FakeEntry('Ember Road', year: 2001, tmdbId: 1);
    const falls = FakeEntry('Ember Falls', year: 2002, tvdbId: 2, tmdbId: 2);
    final films = FakeCatalogue.radarr(apiKey: key, entries: [road]);
    final shows = FakeCatalogue.sonarr(apiKey: key, entries: [falls]);
    await app.addCatalogues({'Films': films, 'Shows': shows});
    await app.search('ember');
    await app.waitForResults(movies: 1, series: 1);

    for (final (name, catalogue, entry) in [
      ('Films', films, road),
      ('Shows', shows, falls),
    ]) {
      if (catalogue.series) await app.showSeries(1);
      await app.openResult(entry);
      await app.openSheet(entry);
      // Another client adds it while the sheet is open.
      catalogue.hold(entry);
      await app.tap(app.button(strings.addToService(name)));
      await app.waitUntil(
        () => catalogue.writes.isNotEmpty,
        reason: 'the add of ${entry.name}',
      );
      await app.waitFor(find.text(strings.addAlreadyHas(name, entry.name)));
      expect(find.text(strings.addAdded(entry.name, name)), findsNothing);
      expect(find.text(strings.addToService(name)), findsNothing);
      await app.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: app.button(strings.addOpenIn(name)),
        ),
      );
      // The screen of the title, with what the server says of it.
      await app.waitUntilGone(find.byType(BottomSheet));
      await app.waitUntilGone(find.byType(AddScreen));
      await app.waitFor(find.text(entry.overview));
      expect(catalogue.writes, hasLength(1));
      await app.back();
      await app.back();
    }
  });

  // Scenario 6. `requests_test.dart` has more of how requests stand.
  appTest('shows a title of a library and the request service once, which can '
      'be added or requested', (app) async {
    const lights = FakeEntry('Harbor Lights', year: 2020, tmdbId: 101);
    // The same name and year as one of the request service's, but another.
    const night = FakeEntry('Harbor Night', year: 2020, tmdbId: 999);
    const dock = FakeEntry('Harbor Dock', year: 2020, tmdbId: 104);
    // Shares only the TVDB id.
    const patrol = FakeEntry('Harbor Patrol', year: 2020, tvdbId: 9201);
    final seerr = FakeSeerr(
      apiKey: key,
      titles: [
        FakeTitle(101, lights.name),
        FakeTitle(103, night.name),
        FakeTitle(105, 'Harbor Reef'),
        FakeTitle(201, patrol.name, series: true, tvdbId: 9201),
      ],
    );
    final films = FakeCatalogue.radarr(
      apiKey: key,
      entries: [lights, night, dock],
    );
    final shows = FakeCatalogue.sonarr(apiKey: key, entries: [patrol]);
    await app.addCatalogues({'Radarr': films, 'Sonarr': shows});
    await app.addSeerr(await app.serve(seerr.call));

    await app.search('harbor');
    // Lights, the two called Night, Dock and Reef.
    await app.waitForResults(movies: 5, series: 1);
    final request = app.button(strings.searchRequest);
    Finder requestIn(String title) =>
        find.descendant(of: tile(title), matching: request);

    // Once, with both ways.
    await app.waitFor(requestIn(lights.name));
    expect(tile(lights.name), findsOneWidget);
    // Without a shared identifier, apart.
    expect(tile(night.name), findsNWidgets(2));
    await app.waitFor(requestIn(night.name));
    expect(
      find.descendant(
        of: tile(night.name),
        matching: find.byType(SearchRequestStatus),
      ),
      findsOneWidget,
    );
    // Only the library's: nothing to request.
    expect(requestIn(dock.name), findsNothing);
    // Only the request service's: nothing to add.
    await app.tap(inTile('Harbor Reef', 'Harbor Reef'));
    await app.waitFor(app.button(seerrWords.request));
    expect(find.byType(AddScreen), findsNothing);
    expect(app.button(strings.addItem), findsNothing);
    await app.back();

    // The movie, added: to the movie server alone.
    await app.openResult(lights);
    await app.openSheet(lights);
    await app.tap(app.dropdown(strings.addTarget));
    expect(find.text('Sonarr'), findsNothing);
    expect(find.text('Seerr'), findsNothing);
    await app.tap(find.text('Radarr').last);
    var expected = movieBody(films, lights);
    await app.send(films, 'Radarr', lights, expected);
    expect(seerr.writes, isEmpty);
    await app.back();

    // A movie, requested: from the request service alone.
    await app.tap(requestIn(night.name));
    await app.tap(app.button(seerrWords.requestMovie));
    await app.waitUntil(
      () => seerr.writes.isNotEmpty,
      reason: 'the movie request',
    );
    expect(seerr.writes.single.write, 'POST request');
    expect(seerr.writes.single.body, {
      'mediaType': 'movie',
      'mediaId': 103,
      'is4k': false,
    });
    await app.waitFor(inTile(night.name, strings.searchRequestPending));

    // The series is one too, by its TVDB id: requested, and added.
    await app.showSeries(1);
    await app.waitFor(requestIn(patrol.name));
    expect(tile(patrol.name), findsOneWidget);
    await app.tap(requestIn(patrol.name));
    await app.tap(
      find.widgetWithText(CheckboxListTile, seerrWords.seasonNumber(1)),
    );
    await app.tap(app.button(seerrWords.requestSeasons(1)));
    await app.waitUntil(
      () => seerr.writes.length > 1,
      reason: 'the series request',
    );
    expect(seerr.writes.last.write, 'POST request');
    expect(seerr.writes.last.body, {
      'mediaType': 'tv',
      'mediaId': 201,
      'is4k': false,
      'seasons': [1],
    });
    expect(shows.writes, isEmpty);
    await app.waitFor(inTile(patrol.name, strings.searchRequestPending));

    await app.openResult(patrol);
    await app.openSheet(patrol);
    expected = seriesBody(shows, patrol);
    await app.send(shows, 'Sonarr', patrol, expected);
    expect(films.writes, hasLength(1));
    expect(seerr.writes, hasLength(2));
  });
}

/// The result of the search titled [title].
Finder tile(String title) => find.widgetWithText(SearchTile, title);

Finder inTile(String title, String text) =>
    find.descendant(of: tile(title), matching: find.text(text));

/// What adds [entry] to Radarr: what its search said, with the choices.
Map<String, Object?> movieBody(
  FakeCatalogue radarr,
  FakeEntry entry, {
  String folder = '/fake/movies',
  int quality = 1,
  List<int> tags = const [],
  String monitor = 'movieOnly',
  bool monitored = true,
  String availability = 'released',
  bool search = true,
}) => {
  ...radarr.record(entry),
  'rootFolderPath': folder,
  'qualityProfileId': quality,
  'tags': unorderedEquals(tags),
  'minimumAvailability': availability,
  'monitored': monitored,
  'addOptions': {'monitor': monitor, 'searchForMovie': search},
};

/// What adds [entry] to Sonarr: what its search said, with the choices.
Map<String, Object?> seriesBody(
  FakeCatalogue sonarr,
  FakeEntry entry, {
  String folder = '/fake/series',
  int quality = 1,
  List<int> tags = const [],
  String monitor = 'all',
  String type = 'standard',
  bool seasonFolder = true,
  bool search = false,
}) => {
  ...sonarr.record(entry),
  'rootFolderPath': folder,
  'qualityProfileId': quality,
  'seriesType': type,
  'seasonFolder': seasonFolder,
  'tags': unorderedEquals(tags),
  'monitored': true,
  'addOptions': {
    'monitor': monitor,
    'searchForMissingEpisodes': search,
    'searchForCutoffUnmetEpisodes': false,
  },
};

extension on AppHarness {
  /// Serves each of [catalogues] and adds it under its name, through the form.
  Future<Map<String, FakeServer>> addCatalogues(
    Map<String, FakeCatalogue> catalogues,
  ) async {
    final servers = <String, FakeServer>{};
    for (final MapEntry(key: name, value: catalogue) in catalogues.entries) {
      final server = servers[name] = await serve(catalogue.call);
      // On a first launch Home offers to add a service.
      if (servers.length > 1) await openServices();
      await addService(
        catalogue.series ? 'Sonarr' : 'Radarr',
        address: server.address,
        apiKey: key,
        name: name,
        version: FakeCatalogue.version[catalogue.series]!,
      );
    }
    return servers;
  }

  /// Adds the Seerr at [server], signed in as its member.
  Future<void> addSeerr(FakeServer server) async {
    await openServices();
    await openAddForm('Seerr');
    await fillForm(address: server.address);
    await enter('username', FakeSeerr.email);
    await enter('password', FakeSeerr.password);
    await testConnection(strings.testPassed('Seerr', FakeSeerr.version));
    await closeForm(strings.formAdd);
  }

  /// Opens the app-wide search and types [term].
  Future<void> search(String term) async {
    await goTo(strings.navHome);
    await tap(find.byTooltip(strings.search));
    await enterInto(find.byType(TextField), term);
  }

  /// Waits until every source has answered and the tabs count [movies] and
  /// [series].
  Future<void> waitForResults({required int movies, required int series}) =>
      waitUntil(
        () =>
            // The bar that is there while a source has yet to answer.
            find
                .byWidgetPredicate(
                  (widget) =>
                      widget is LinearProgressIndicator &&
                      widget.semanticsLabel == strings.searching,
                )
                .evaluate()
                .isEmpty &&
            find
                .text(strings.searchTabCount(strings.tabMovies, movies))
                .evaluate()
                .isNotEmpty &&
            find
                .text(strings.searchTabCount(strings.tabSeries, series))
                .evaluate()
                .isNotEmpty,
        reason: '$movies movies and $series series',
      );

  Future<void> showSeries(int count) => tap(
    find.widgetWithText(Tab, strings.searchTabCount(strings.tabSeries, count)),
  );

  /// From the results, the screen of [entry].
  Future<void> openResult(FakeEntry entry) async {
    await tap(inTile(entry.name, entry.name));
    await waitFor(find.byType(AddScreen));
  }

  /// Opens the add sheet from the screen of [entry].
  Future<void> openSheet(FakeEntry entry) async {
    await tap(button(strings.addItem));
    await waitFor(find.text(strings.addSheetTitle(entry.name)));
    await waitFor(_switch(strings.addSearchNow));
  }

  /// Sends the add of [entry] to [name], which receives it as [body].
  Future<void> send(
    FakeCatalogue catalogue,
    String name,
    FakeEntry entry,
    Map<String, Object?> body,
  ) async {
    final before = catalogue.writes.length;
    await tap(button(strings.addToService(name)));
    await waitUntil(
      () => catalogue.writes.length > before,
      reason: 'the add of ${entry.name}',
    );
    expect(catalogue.writes, hasLength(before + 1));
    final sent = catalogue.writes.last;
    expect(sent.path, 'POST ${catalogue.series ? 'series' : 'movie'}');
    expect(sent.body, body);
    await waitUntilGone(find.byType(BottomSheet));
    await waitFor(find.text(strings.addAdded(entry.name, name)));
  }

  /// From the screen of a title that was added, to the one on [name].
  Future<void> openOn(String name, FakeEntry entry) async {
    await tap(button(strings.addOpenIn(name)));
    await waitUntilGone(find.byType(AddScreen));
    await waitFor(find.text(entry.overview));
  }

  Finder _choice(String label) => find.widgetWithText(InputDecorator, label);

  Finder dropdown(String label) => find.descendant(
    of: _choice(label),
    matching: find.byWidgetPredicate((widget) => widget is DropdownButton),
  );

  /// [value] where the choice labelled [label] shows what is chosen.
  Finder chosen(String label, String value) =>
      find.descendant(of: _choice(label), matching: find.text(value));

  void expectChoices(Map<String, String> choices) {
    for (final MapEntry(key: label, value: value) in choices.entries) {
      expect(chosen(label, value), findsOneWidget, reason: label);
    }
  }

  Future<void> choose(String label, String item) async {
    await tap(dropdown(label));
    // In the menu, which is over the one the button shows.
    await tap(find.text(item).last);
    await waitFor(chosen(label, item));
  }

  Finder _switch(String label) => find.widgetWithText(SwitchListTile, label);

  bool switchValue(String label) =>
      tester.widget<SwitchListTile>(_switch(label)).value;

  Future<void> toggle(String label, {required bool to}) async {
    await waitFor(_switch(label));
    expect(switchValue(label), !to, reason: label);
    await tap(_switch(label));
    expect(switchValue(label), to, reason: label);
  }

  /// Of the two tags, those of [selected] and no other are chosen.
  void expectTags(Set<String> selected) {
    for (final tag in ['family', 'kids']) {
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, tag))
            .selected,
        selected.contains(tag),
        reason: tag,
      );
    }
  }
}
