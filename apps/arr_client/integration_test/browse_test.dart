library;

import 'dart:async';
import 'dart:convert';

import 'package:arr_client/features/library/library_tiles.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/ui.dart';

import 'support/fake_server.dart';
import 'support/fake_services.dart';
import 'support/flows.dart';
import 'support/harness.dart';
import 'support/large_library.g.dart';

const key = 'zq-key-0123456789';

final picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);

void main() {
  appTest('browses, filters, sorts and opens movies and series', (app) async {
    final films = fakeFilms();
    final radarr = await app.serve(withPosters(films.call));
    final sonarr = await app.serve(withPosters(fakeShows()));
    await app.connect(apiKey: key, 'radarr', 'Films', radarr);
    await app.connect(apiKey: key, 'sonarr', 'Shows', sonarr);
    await app.openLibrary();

    const states = {
      'Amber Anchor': 'Downloaded',
      'Brisk Badger': 'Missing',
      'Crimson Compass': 'Unreleased',
      'Distant Dynamo': 'Unmonitored',
      'Electric Ember': 'Downloading',
    };
    await app.waitForTitles([...states.keys]);
    for (final MapEntry(key: title, value: state) in states.entries) {
      expect(
        find.descendant(of: app.tile(title), matching: find.text(state)),
        findsOneWidget,
        reason: title,
      );
    }

    await app.sortBy(strings.librarySortYear);
    await app.waitForTitles([...states.keys.toList().reversed]);
    await app.sortBy(strings.librarySortTitle);
    await app.filterBy(['Missing'], shows: 1);
    await app.waitForTitles(['Brisk Badger']);
    await app.clearFilters(shows: states.length);
    await app.filterBy(['family'], shows: 2);
    await app.waitForTitles(['Amber Anchor', 'Crimson Compass']);
    await app.clearFilters(shows: states.length);
    await app.filterBy(['Ultra'], shows: 3);
    await app.waitForTitles([
      'Brisk Badger',
      'Distant Dynamo',
      'Electric Ember',
    ]);
    await app.clearFilters(shows: states.length);
    await app.filterBy(['Ultra', strings.libraryFilterMonitored], shows: 2);
    await app.waitForTitles(['Brisk Badger', 'Electric Ember']);
    await app.clearFilters(shows: states.length);
    await app.filterText('ember');
    await app.waitForTitles(['Electric Ember']);
    await app.filterText('');
    await app.waitForTitles([...states.keys]);

    final movie = await RadarrLocalizations.delegate.load(const Locale('en'));
    final shared = lookupUiLocalizations(const Locale('en'));
    await app.tap(app.tile('Amber Anchor'));
    await app.waitFor(find.text('An overview of the anchor.'));
    expect(find.textContaining('2001 · '), findsOneWidget);
    for (final fact in [
      '7.5',
      'Drama',
      'Fake Studio',
      movie.movieMinutes(100),
      'PG-13',
      'Friday, March 2, 2001',
      'Tuesday, June 5, 2001',
      'Tuesday, July 10, 2001',
      'HD',
      '/fake/movies/Amber Anchor',
      'Bluray-1080p',
      '3.7 GiB',
      'English',
      'x264',
      'AC3',
      movie.movieCast,
      'Ada Actor',
      movie.movieEventImported,
    ]) {
      await app.reveal(find.textContaining(fact).first);
    }
    expect(find.text(shared.retry), findsNothing);
    await app.back();

    await app.openTab(strings.tabSeries);
    await app.tap(app.tile('Harbor Lights'));
    await app.waitFor(find.text('An overview of the harbor.'));
    expect(find.textContaining('2010 · Fake Network'), findsOneWidget);
    expect(find.text('Ended'), findsOneWidget);
    expect(find.textContaining('667.6 MiB on disk'), findsOneWidget);
    for (final fact in ['Mystery', 'Fake Network', '45 min', 'TV-14']) {
      await app.reveal(find.textContaining(fact).first);
    }
    await app.reveal(find.text('Show more details'));
    await app.tap(find.text('Show more details'));
    for (final fact in [
      '8.4 · 12 votes',
      'Standard',
      'HD',
      'family',
      '/fake/series/Harbor Lights',
      'Season 1',
      '1 of 2 episodes',
    ]) {
      await app.reveal(find.textContaining(fact).first);
    }
    await app.tap(app.button('Episodes'));
    await app.waitFor(find.text('1. First Light'));
    expect(find.text('2. Second Light'), findsOneWidget);
    expect(find.text('1 Jan 2010'), findsOneWidget);
    expect(find.text('2 Jan 2010'), findsOneWidget);
    expect(find.text('WEBDL-720p'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Missing'),
      findsOneWidget,
    );
    expect(find.text('667.6 MiB'), findsOneWidget);
    await app.tap(find.text('1. First Light'));
    await app.waitFor(find.text('First Light'));
    expect(
      find.textContaining('Air date: Friday, January 1, 2010'),
      findsOneWidget,
    );
    await app.reveal(find.textContaining('WEBDL-720p').first);
    expect(find.text(shared.retry), findsNothing);
    await app.back();
    await app.back();
    await app.reveal(find.text('Imported · Season 1, episode 1'));
    await app.reveal(find.text('Harbor.Lights.S01E01'));
    expect(find.text(shared.retry), findsNothing);
    await app.back();

    await app.openTab(strings.tabMovies);
    films.remove(2);
    await app.tap(app.tile('Brisk Badger'));
    await app.waitFor(find.text(shared.itemGone));
    await app.back();
    await app.waitUntilGone(app.tile('Brisk Badger'));

    final copies = await app.serve(
      withPosters(fakeRadarr(apiKey: key, movies: ['Amber Anchor']).call),
    );
    await app.connect(apiKey: key, 'radarr', 'Copies', copies);
    await app.waitUntil(
      () => app.tile('Amber Anchor').evaluate().length == 2,
      reason: 'the title of both instances',
    );
    for (final name in ['Films', 'Copies']) {
      expect(
        find.descendant(
          of: app.tile('Amber Anchor'),
          matching: find.text(name),
        ),
        findsOneWidget,
        reason: name,
      );
    }
  });

  appTest('keeps each profile its own filters, order and layout, over a switch '
      'and a restart', (app) async {
    final home = await app.serve(withPosters(fakeFilms().call));
    final cabin = await app.serve(
      withPosters(
        fakeRadarr(apiKey: key, movies: ['Cabin One', 'Cabin Two']).call,
      ),
    );
    await app.connect(apiKey: key, 'radarr', 'Films', home);
    final created = await app.services.profiles.createProfile('Cabin');
    await app.connect(
      apiKey: key,

      'radarr',
      'Cabin films',
      cabin,
      profileId: (created as Ok<Profile, RuleViolation>).value.id,
    );
    await app.openLibrary();
    await app.waitFor(app.tile('Amber Anchor'));

    await app.sortBy(strings.librarySortYear);
    await app.filterBy(['family'], shows: 2);
    await app.tap(find.byTooltip(strings.libraryLayout));
    await app.tap(
      find.ancestor(
        of: find.text(strings.libraryLayoutList),
        matching: find.byWidgetPredicate(
          (widget) => widget is CheckedPopupMenuItem,
        ),
      ),
    );
    const filtered = ['Crimson Compass', 'Amber Anchor'];
    Future<void> expectHomeView() async {
      await app.waitForTitles(filtered);
      expect(find.byType(LibraryListTile), findsNWidgets(2));
      expect(find.byType(LibraryGridTile), findsNothing);
      expect(find.byTooltip(strings.libraryFiltersOn(1)), findsOneWidget);
    }

    await expectHomeView();

    await app.switchProfile('Cabin');
    await app.openLibrary();
    await app.waitForTitles(['Cabin One', 'Cabin Two']);
    expect(find.byType(LibraryGridTile), findsNWidgets(2));
    expect(find.byTooltip(strings.libraryFilters), findsOneWidget);
    await app.filterText('two');
    await app.waitForTitles(['Cabin Two']);

    await app.switchProfile('Default');
    await app.openLibrary();
    await expectHomeView();

    await app.restart();
    await app.openLibrary();
    await expectHomeView();
    await app.switchProfile('Cabin');
    await app.openLibrary();
    await app.waitForTitles(['Cabin Two']);
    expect(find.widgetWithText(TextField, 'two'), findsOneWidget);
  });

  appTest('reads what was saved after a cold start without servers, until the '
      'cache is cleared', (app) async {
    final radarr = await app.serve(withPosters(fakeFilms().call));
    final sonarr = await app.serve(withPosters(fakeShows()));
    await app.connect(apiKey: key, 'radarr', 'Films', radarr);
    await app.connect(apiKey: key, 'sonarr', 'Shows', sonarr);
    final movie = await RadarrLocalizations.delegate.load(const Locale('en'));
    final shared = lookupUiLocalizations(const Locale('en'));

    await app.openLibrary();
    await app.waitFor(app.tile('Amber Anchor'));
    await app.waitForPoster(app.tile('Amber Anchor'));
    await app.tap(app.tile('Amber Anchor'));
    await app.waitFor(find.text('An overview of the anchor.'));
    await app.reveal(find.text('HD'));
    await app.back();
    await app.openTab(strings.tabSeries);
    await app.tap(app.tile('Harbor Lights'));
    await app.reveal(app.button('Episodes'));
    await app.tap(app.button('Episodes'));
    await app.waitFor(find.text('1. First Light'));
    await app.back();
    await app.back();

    await app.stop();
    await radarr.close();
    await sonarr.close();
    await app.start();

    final age = savedAge();
    final unreachable = find.text(shared.failureUnreachable);
    await app.openLibrary();
    await app.openTab(strings.tabMovies);
    await app.waitFor(app.tile('Amber Anchor'));
    expect(app.tile('Electric Ember'), findsOneWidget);
    await app.waitFor(unreachable);
    expect(age, findsOneWidget);
    await app.waitForPoster(app.tile('Amber Anchor'));

    await app.tap(app.tile('Amber Anchor'));
    await app.waitFor(unreachable);
    expect(age, findsOneWidget);
    expect(
      app.tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged,
      isNull,
    );
    for (final label in [
      movie.movieAutomaticSearch,
      movie.movieInteractiveSearch,
    ]) {
      await app.reveal(app.button(label));
      expect(
        app.tester.widget<ButtonStyleButton>(app.button(label)).onPressed,
        isNull,
        reason: label,
      );
    }
    await app.reveal(find.text('An overview of the anchor.'));
    expect(find.text('An overview of the anchor.'), findsOneWidget);
    await app.reveal(find.text('HD'));
    await app.back();

    await app.openTab(strings.tabSeries);
    await app.tap(app.tile('Harbor Lights'));
    await app.waitFor(unreachable);
    expect(
      app.tester
          .widget<SwitchListTile>(find.byType(SwitchListTile).first)
          .onChanged,
      isNull,
    );
    await app.reveal(app.button('Episodes'));
    await app.tap(app.button('Episodes'));
    await app.waitFor(find.text('1. First Light'));
    expect(age, findsOneWidget);
    await app.back();
    await app.back();

    await app.goTo(strings.navMore);
    await app.tap(find.widgetWithText(ListTile, strings.moreSettings));
    final clear = find.widgetWithText(ListTile, strings.clearCache);
    await app.reveal(clear);
    await app.tap(clear);
    await app.waitFor(find.text(strings.clearCacheTitle));
    await app.tap(app.button(shared.cancel));
    await app.tap(clear);
    await app.tap(app.button(strings.clearCache));
    await app.waitFor(find.text(strings.cacheCleared));

    Future<void> expectNothingSaved() async {
      await app.openLibrary();
      await app.openTab(strings.tabMovies);
      await app.waitFor(unreachable);
      expect(find.byType(LibraryGridTile), findsNothing);
      expect(age, findsNothing);
    }

    await expectNothingSaved();
    await app.restart();
    await expectNothingSaved();
    await app.waitUntil(
      () => app.services.registry.scope!.instances.every(
        (active) => active.connection is ConnectionOffline,
      ),
      reason: 'the startup checks to find both servers unreachable',
    );

    final sent = radarr.requests.length;
    await radarr.reopen();
    await app.tap(app.button(shared.retry));
    await app.waitFor(app.tile('Amber Anchor'));
    await app.waitForPoster(app.tile('Amber Anchor'));
    final again = radarr.requests.skip(sent).map((request) => request.path);
    expect(again, contains('/api/v3/movie'));
    expect(
      again.any((path) => path.startsWith('/api/v3/mediacover/1/poster')),
      isTrue,
    );
  });

  appTest('shows a saved library of 2,000 movies without waiting for its '
      'server', (app) async {
    final movies = generateMovies(count: 2000);
    final library = LargeServer(fakeRadarr(apiKey: key), {
      'movie': utf8.encode(jsonEncode(movies)),
    });
    final radarr = await app.serve(library.call);
    await app.connect(apiKey: key, 'radarr', 'Films', radarr);
    final first = firstTitle(movies);
    await app.openLibrary();
    await app.waitFor(find.text(first));
    await app.stop();

    final answer = radarr.hold();
    final watch = Stopwatch()..start();
    await app.startAndShow(first);
    report('2,000 movies: from opening the app to the saved library', watch);
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
    await app.waitUntil(
      () => savedAge().evaluate().isNotEmpty,
      reason: 'the age of the saved library',
      thenSettle: false,
    );

    final stalls = Stalls();
    await app.scrollThrough();
    stalls.report('2,000 movies: scrolling');
    expect(stalls.longest, lessThan(freezeLimit));
    answer.complete();
    await app.waitUntilGone(savedAge());
  });

  appTest('loads 10,000 movies and stays usable', (app) async {
    final movies = generateMovies();
    final library = LargeServer(fakeRadarr(apiKey: key), {
      'movie': utf8.encode(jsonEncode(movies)),
    });
    final radarr = await app.serve(library.call);
    await app.connect(apiKey: key, 'radarr', 'Films', radarr);
    final first = firstTitle(movies);

    var stalls = Stalls();
    var watch = Stopwatch()..start();
    await app.openLibrary();
    await app.waitUntil(
      () => find.text(first).evaluate().isNotEmpty,
      reason: 'the library from the server',
      timeout: loadLimit,
    );
    report('10,000 movies: loaded from the server', watch);
    stalls.report('10,000 movies: loading from the server');
    expect(stalls.longest, lessThan(freezeLimit));

    stalls = Stalls();
    await app.scrollThrough();
    await app.sortBy(strings.librarySortYear);
    await app.sortBy(strings.librarySortTitle);
    await app.filterText('(fake 10000)');
    await app.waitForTitles([movies.last['title']! as String]);
    await app.filterText('');
    await app.waitFor(find.text(first));
    stalls.report('10,000 movies: scrolling, sorting and filtering');
    expect(stalls.longest, lessThan(freezeLimit));

    await app.stop();
    final answer = radarr.hold();
    stalls = Stalls();
    watch = Stopwatch()..start();
    await app.startAndShow(first);
    report('10,000 movies: shown from the cache', watch);
    stalls.report('10,000 movies: reading the cache');
    expect(stalls.longest, lessThan(freezeLimit));
    answer.complete();
  }, timeout: const Duration(minutes: 5));

  appTest('loads 1,000 series and opens one with 400 episodes', (app) async {
    final series = generateSeries();
    const longest = 10;
    final episodes = generateEpisodes(longest);
    expect(episodes, hasLength(400));
    final record = series[longest - 1];
    final server = LargeServer(
      fakeSonarr(apiKey: key)
        ..answers['series/$longest'] = record
        ..answers['episodefile'] = const <Object?>[]
        ..answers['history/series'] = const <Object?>[],
      {
        'series': utf8.encode(jsonEncode(series)),
        'episode': utf8.encode(jsonEncode(episodes)),
      },
    );
    final sonarr = await app.serve(server.call);
    await app.connect(apiKey: key, 'sonarr', 'Shows', sonarr);

    final first = firstTitle(series);
    final stalls = Stalls();
    final watch = Stopwatch()..start();
    await app.openLibrary();
    await app.waitUntil(
      () => find.text(first).evaluate().isNotEmpty,
      reason: 'the library from the server',
      timeout: loadLimit,
    );
    report('1,000 series: loaded from the server', watch);
    await app.scrollThrough();

    await app.filterText('(fake 01000)');
    await app.waitForTitles([series.last['title']! as String]);
    final title = record['title']! as String;
    await app.filterText('(fake 00010)');
    await app.tap(app.tile(title));
    await app.reveal(app.button('Episodes'));
    await app.tap(app.button('Episodes'));
    await app.waitFor(find.textContaining('(Fake episode 1)'));
    stalls.report('1,000 series: loading, scrolling and opening');
    expect(stalls.longest, lessThan(freezeLimit));
  });
}

Finder savedAge() {
  final shared = lookupUiLocalizations(const Locale('en'));
  final ages = {
    shared.staleUnderAMinute,
    for (var minutes = 1; minutes <= 5; minutes++) shared.staleMinutes(minutes),
  };
  return find.byWidgetPredicate(
    (widget) =>
        widget is ReadStamp || (widget is Text && ages.contains(widget.data)),
  );
}

const freezeLimit = Duration(seconds: 10);

const loadLimit = Duration(seconds: 90);

void report(String what, Stopwatch watch) =>
    debugPrint('PERF $what: ${watch.elapsedMilliseconds} ms');

String firstTitle(List<Map<String, Object>> records) {
  final sorted = [...records]
    ..sort(
      (a, b) =>
          (a['sortTitle']! as String).compareTo(b['sortTitle']! as String),
    );
  return sorted.first['title']! as String;
}

class Stalls {
  Stalls() {
    _since.start();
    _timer = Timer.periodic(const Duration(milliseconds: 20), (_) => _tick());
  }

  final _since = Stopwatch();
  late final Timer _timer;
  var longest = Duration.zero;

  void _tick() {
    if (_since.elapsed > longest) longest = _since.elapsed;
    _since.reset();
  }

  void report(String what) {
    _tick();
    _timer.cancel();
    debugPrint('PERF $what: longest stall ${longest.inMilliseconds} ms');
  }
}

class LargeServer {
  LargeServer(this._service, this._large);

  final FakeServarr _service;

  final Map<String, List<int>> _large;

  Reply call(ReceivedRequest request) {
    if (request.path.startsWith('/api/v3/mediacover/')) return _poster;
    final large = _large[request.path.replaceFirst('/api/v3/', '')];
    if (large != null && request.headers['x-api-key'] == key) {
      return Reply.bytes(large);
    }
    return _service(request);
  }
}

final _poster = Reply.bytes(picture, contentType: 'image/png');

Handler withPosters(Handler service) =>
    (request) => request.path.startsWith('/api/v3/mediacover/')
    ? _poster
    : service(request);

FakeFilms fakeFilms() {
  Map<String, Object?> movie(
    int id,
    String title, {
    required int year,
    bool monitored = true,
    bool hasFile = false,
    bool available = true,
    int profile = 1,
    List<int> tags = const [],
  }) => {
    'id': id,
    'title': title,
    'sortTitle': title.toLowerCase(),
    'year': year,
    'monitored': monitored,
    'hasFile': hasFile,
    'isAvailable': available,
    'qualityProfileId': profile,
    'tags': tags,
    'images': [
      {'coverType': 'poster', 'url': '/MediaCover/$id/poster.jpg'},
    ],
  };

  final file = {
    'id': 1,
    'movieId': 1,
    'path': '/fake/movies/Amber Anchor/anchor.mkv',
    'size': 4000000000,
    'quality': {
      'quality': {'id': 7, 'name': 'Bluray-1080p'},
    },
    'languages': [
      {'id': 1, 'name': 'English'},
    ],
    'mediaInfo': {'videoCodec': 'x264', 'audioCodec': 'AC3'},
  };
  return FakeFilms([
    {
      ...movie(1, 'Amber Anchor', year: 2001, hasFile: true, tags: [1]),
      'overview': 'An overview of the anchor.',
      'studio': 'Fake Studio',
      'runtime': 100,
      'genres': ['Drama'],
      'certification': 'PG-13',
      'ratings': {
        'imdb': {'value': 7.5, 'votes': 10},
      },
      'path': '/fake/movies/Amber Anchor',
      'inCinemas': '2001-03-02T00:00:00Z',
      'digitalRelease': '2001-06-05T00:00:00Z',
      'physicalRelease': '2001-07-10T00:00:00Z',
      'movieFile': file,
    },
    movie(2, 'Brisk Badger', year: 2002, profile: 2),
    movie(3, 'Crimson Compass', year: 2003, available: false, tags: [1]),
    movie(4, 'Distant Dynamo', year: 2004, monitored: false, profile: 2),
    movie(5, 'Electric Ember', year: 2005, profile: 2),
  ], file);
}

class FakeFilms extends FakeServarr {
  FakeFilms(this._movies, Map<String, Object?> file)
    : super(appName: 'Radarr', apiKey: key, version: '5.20.0.1000') {
    final queue = [
      {...halfDoneDownload('Electric.Ember.2005'), 'movieId': 5},
    ];
    answers.addAll({
      ...fakeRadarr(apiKey: key).answers,
      'movie': _movies,
      for (final movie in _movies) 'movie/${movie['id']}': movie,
      'queue': page(queue),
      'queue/details': queue,
      'moviefile': [file],
      'credit': [
        {'personName': 'Ada Actor', 'type': 'cast', 'character': 'Keeper'},
      ],
      'history/movie': [
        {
          'id': 1,
          'movieId': 1,
          'eventType': 'downloadFolderImported',
          'date': '2026-01-02T03:04:05Z',
          'sourceTitle': 'Amber.Anchor.2001',
        },
      ],
      'qualityprofile': [
        {'id': 1, 'name': 'HD'},
        {'id': 2, 'name': 'Ultra'},
      ],
      'tag': [
        {'id': 1, 'label': 'family'},
      ],
    });
  }

  final List<Map<String, Object?>> _movies;

  void remove(int id) {
    answers
      ..['movie'] = [
        for (final movie in _movies)
          if (movie['id'] != id) movie,
      ]
      ..remove('movie/$id');
  }
}

Handler fakeShows() {
  final series = {
    'id': 1,
    'title': 'Harbor Lights',
    'sortTitle': 'harbor lights',
    'year': 2010,
    'status': 'ended',
    'runtime': 45,
    'seriesType': 'standard',
    'ratings': {'value': 8.4, 'votes': 12},
    'tags': [1],
    'monitored': true,
    'overview': 'An overview of the harbor.',
    'network': 'Fake Network',
    'genres': ['Mystery'],
    'certification': 'TV-14',
    'qualityProfileId': 1,
    'path': '/fake/series/Harbor Lights',
    'images': [
      {'coverType': 'poster', 'url': '/MediaCover/1/poster.jpg'},
    ],
    'statistics': {
      'episodeCount': 2,
      'episodeFileCount': 1,
      'sizeOnDisk': 700000000,
    },
    'seasons': [
      {
        'seasonNumber': 1,
        'monitored': true,
        'statistics': {
          'episodeCount': 2,
          'episodeFileCount': 1,
          'totalEpisodeCount': 2,
        },
      },
    ],
  };
  final file = {
    'id': 1,
    'seriesId': 1,
    'path': '/fake/series/Harbor Lights/s01e01.mkv',
    'size': 700000000,
    'quality': {
      'quality': {'id': 4, 'name': 'WEBDL-720p'},
    },
  };
  Map<String, Object?> episode(int number, String title) => {
    'id': number,
    'seriesId': 1,
    'seasonNumber': 1,
    'episodeNumber': number,
    'title': title,
    'airDateUtc': DateTime(2010, 1, number, 12).toUtc().toIso8601String(),
    'monitored': true,
    'hasFile': number == 1,
    if (number == 1) 'episodeFile': file,
  };
  final first = episode(1, 'First Light');
  final service = fakeSonarr(apiKey: key)
    ..answers.addAll({
      'series': [series],
      'series/1': series,
      'episode': [first, episode(2, 'Second Light')],
      'episodefile': [file],
      'history/series': [
        {
          'id': 1,
          'seriesId': 1,
          'episodeId': 1,
          'eventType': 'downloadFolderImported',
          'date': '2026-01-02T03:04:05Z',
          'sourceTitle': 'Harbor.Lights.S01E01',
        },
      ],
      'qualityprofile': [
        {'id': 1, 'name': 'HD'},
      ],
      'tag': [
        {'id': 1, 'label': 'family'},
      ],
    });
  return (request) =>
      request.path == '/api/v3/episode' &&
          request.query.containsKey('episodeIds')
      ? Reply.json([
          {...first, 'series': series},
        ])
      : service(request);
}

extension on AppHarness {
  Future<void> openLibrary() => goTo(strings.navLibrary);

  Future<void> startAndShow(String title) async {
    await start(settled: false);
    await waitUntil(
      () => destination(strings.navLibrary).hitTestable().evaluate().isNotEmpty,
      reason: 'the Library destination',
      timeout: loadLimit,
      thenSettle: false,
    );
    await tester.tap(destination(strings.navLibrary));
    await waitUntil(
      () => find.text(title).evaluate().isNotEmpty,
      reason: 'the saved library',
      timeout: loadLimit,
      thenSettle: false,
    );
  }

  Finder tile(String title) => find.ancestor(
    of: find.text(title),
    matching: find.byWidgetPredicate(
      (widget) => widget is LibraryGridTile || widget is LibraryListTile,
    ),
  );

  List<String> get titles => [
    for (final widget in tester.widgetList(
      find.byWidgetPredicate(
        (widget) => widget is LibraryGridTile || widget is LibraryListTile,
      ),
    ))
      switch (widget) {
        LibraryGridTile(:final entry) => entry.item.title,
        LibraryListTile(:final entry) => entry.item.title,
        _ => throw StateError('Not a tile'),
      },
  ];

  Future<void> waitForTitles(List<String> expected) => waitUntil(
    () => titles.join('|') == expected.join('|'),
    reason: 'the titles $expected',
  );

  Future<void> sortBy(String field) async {
    await tap(find.byTooltip(strings.librarySort));
    await tap(
      find.ancestor(
        of: find.text(field),
        matching: find.byWidgetPredicate(
          (widget) => widget is CheckedPopupMenuItem,
        ),
      ),
    );
  }

  Future<void> openFilters() => tap(
    find.byWidgetPredicate(
      (widget) =>
          widget is IconButton &&
          (widget.tooltip?.startsWith(strings.libraryFilters) ?? false),
    ),
  );

  Future<void> filterBy(List<String> labels, {required int shows}) async {
    await openFilters();
    for (final label in labels) {
      await tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (widget) => widget is FilterChip || widget is ChoiceChip,
            ),
          ),
        ),
      );
    }
    await tap(button(strings.libraryShowResults(shows)));
    await waitUntilGone(find.byType(BottomSheet));
  }

  Future<void> clearFilters({required int shows}) async {
    await openFilters();
    await tap(button(strings.libraryClearFilters));
    await tap(button(strings.libraryShowResults(shows)));
    await waitUntilGone(find.byType(BottomSheet));
  }

  Future<void> filterText(String text) =>
      enterInto(find.byType(TextField), text);

  Future<void> scrollThrough() async {
    final view = find.byType(CustomScrollView);
    void expectFewBuilt() {
      final built = find
          .byType(LibraryGridTile, skipOffstage: false)
          .evaluate()
          .length;
      expect(built, inInclusiveRange(1, 40));
    }

    expectFewBuilt();
    final position = tester.widget<CustomScrollView>(view).controller!;
    for (var i = 0; i < 3; i++) {
      final before = position.offset;
      await tester.fling(view, const Offset(0, -600), 6000);
      await settle();
      expect(position.offset, greaterThan(before));
      expectFewBuilt();
    }
    position.jumpTo(position.position.maxScrollExtent);
    await settle();
    expectFewBuilt();
    position.jumpTo(0);
    await settle();
  }
}
