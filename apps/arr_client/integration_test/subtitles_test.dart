/// User story 10, "Subtitles" (spec.md), in the running app on a device,
/// against servers that the test runs on the device itself.
library;

import 'package:arr_client/app/slots/subtitles_slot.dart';
import 'package:bazarr/bazarr_module.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/ui.dart';

import 'support/fake_bazarr.dart';
import 'support/fake_services.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';
const radarrVersion = '5.20.0.1000';
const sonarrVersion = '4.0.9.2000';

// Unlike one another, so that one taken for another is noticed. fakeRadarr
// numbers its movies from 1.
const movieId = 2;
const seriesId = 5;
const episodeId = 12;

const movieFile = '/media/movie.en.srt';
const episodeFile = '/media/episode.en.srt';

FakeBazarr fakeBazarr() => FakeBazarr(
  apiKey: key,
  radarrId: movieId,
  seriesId: seriesId,
  episodeId: episodeId,
  movie: FakeSubtitled(
    missing: [const FakeSubtitle('es'), const FakeSubtitle('fr')],
    files: [const FakeSubtitle('en', path: movieFile)],
  ),
  episode: FakeSubtitled(
    missing: [
      const FakeSubtitle('de', hi: true),
      const FakeSubtitle('it', forced: true),
    ],
    files: [const FakeSubtitle('en', path: episodeFile)],
  ),
);

void main() {
  late BazarrLocalizations bazarrStrings;

  setUpAll(() async {
    bazarrStrings = await BazarrLocalizations.delegate.load(const Locale('en'));
  });

  appTest('lists what is wanted and the history, searches and downloads', (
    app,
  ) async {
    final bazarr = fakeBazarr();
    final server = await app.serve(bazarr.call);
    final words = bazarrStrings;
    await app.addService(
      'Bazarr',
      address: server.address,
      apiKey: key,
      version: FakeBazarr.version,
    );
    await app.openSubtitles();

    // Wanted movies and episodes, with the languages they lack.
    final movieRow = find.widgetWithText(ListTile, FakeBazarr.movieTitle);
    final episodeRow = find.widgetWithText(
      ListTile,
      '${FakeBazarr.seriesTitle} - 1x3 - ${FakeBazarr.episodeTitle}',
    );
    await app.waitFor(movieRow);
    expect(find.text(words.missingLanguages('es, fr')), findsOneWidget);
    await app.tap(find.widgetWithText(ChoiceChip, words.episodes));
    await app.waitFor(episodeRow);
    expect(
      find.text(
        words.missingLanguages(
          '${words.languageHi('de')}, ${words.languageForced('it')}',
        ),
      ),
      findsOneWidget,
    );

    // The history of both.
    await app.tap(find.widgetWithText(Tab, words.historyTab));
    await app.waitFor(find.textContaining('English subtitles downloaded.'));
    expect(
      find.textContaining(words.provider(FakeBazarr.provider)),
      findsOneWidget,
    );
    expect(find.textContaining(words.score('90.0%')), findsOneWidget);
    expect(find.textContaining('2 days ago'), findsOneWidget);
    await app.tap(find.widgetWithText(ChoiceChip, words.episodes));
    await app.waitFor(find.textContaining('English subtitles synchronized.'));
    expect(episodeRow, findsOneWidget);
    // Looking changes nothing.
    expect(bazarr.writes, isEmpty);

    // A wanted movie: an automatic search of one of its languages.
    await app.tap(find.widgetWithText(Tab, words.wantedTab));
    await app.tap(find.widgetWithText(ChoiceChip, words.movies));
    await app.tap(movieRow);
    await app.tap(labelled(words.automaticSearchFor('es')));
    await app.waitFor(find.text(words.sentNote('Bazarr')));
    expectWrite(
      bazarr,
      1,
      'PATCH movies/subtitles',
      query: {'radarrid': '$movieId'},
      form: {'language': 'es', 'forced': 'False', 'hi': 'False'},
    );
    await app.tap(app.button(words.refresh));
    await app.waitUntilGone(labelled(words.automaticSearchFor('es')));
    expect(find.text('es\n/media/downloaded.es.srt'), findsOneWidget);

    // A manual search: what each result is, and a download of it.
    await app.tap(app.button(words.manualSearch));
    await app.expectCandidate(words, language: 'fr');
    await app.tap(labelled(words.downloadFrom('fr', FakeBazarr.provider)));
    // The result says the download was asked for as soon as it is pressed; the
    // note, only once the server has answered.
    await app.waitFor(find.text(words.sentNote('Bazarr')));
    expect(find.text(words.downloadAsked), findsOneWidget);
    expectWrite(
      bazarr,
      2,
      'POST providers/movies',
      query: {'radarrid': '$movieId'},
      form: {
        'provider': FakeBazarr.provider,
        'subtitle': 'token-fr',
        'hi': 'False',
        'forced': 'False',
        'original_format': 'False',
      },
    );
    await app.tap(app.button(words.backToSubtitles));
    await app.tap(app.button(words.refresh));
    await app.waitFor(find.text(words.nothingMissing));
    expect(find.text('fr\n/media/downloaded.fr.srt'), findsOneWidget);
    await app.back();

    // The same for a wanted episode.
    await app.tap(find.widgetWithText(ChoiceChip, words.episodes));
    await app.tap(episodeRow);
    final german = words.languageHi('de');
    await app.tap(labelled(words.automaticSearchFor(german)));
    await app.waitFor(find.text(words.sentNote('Bazarr')));
    const ofEpisode = {'seriesid': '$seriesId', 'episodeid': '$episodeId'};
    expectWrite(
      bazarr,
      3,
      'PATCH episodes/subtitles',
      query: ofEpisode,
      form: {'language': 'de', 'forced': 'False', 'hi': 'True'},
    );
    await app.tap(app.button(words.refresh));
    await app.waitUntilGone(labelled(words.automaticSearchFor(german)));

    final italian = words.languageForced('it');
    await app.tap(app.button(words.manualSearch));
    await app.expectCandidate(words, language: italian);
    await app.tap(labelled(words.downloadFrom(italian, FakeBazarr.provider)));
    await app.waitFor(find.text(words.sentNote('Bazarr')));
    expect(find.text(words.downloadAsked), findsOneWidget);
    expectWrite(
      bazarr,
      4,
      'POST providers/episodes',
      query: ofEpisode,
      form: {
        'provider': FakeBazarr.provider,
        'subtitle': 'token-it',
        'hi': 'False',
        'forced': 'True',
        'original_format': 'False',
      },
    );
    await app.tap(app.button(words.backToSubtitles));
    await app.tap(app.button(words.refresh));
    await app.waitFor(find.text(words.nothingMissing));
  });

  // No movie or series service is there to be linked.
  appTest('synchronizes and deletes files found by browsing, after asking', (
    app,
  ) async {
    final bazarr = fakeBazarr();
    final server = await app.serve(bazarr.call);
    final words = bazarrStrings;
    await app.addService(
      'Bazarr',
      address: server.address,
      apiKey: key,
      version: FakeBazarr.version,
    );
    await app.openSubtitles();
    await app.tap(find.widgetWithText(Tab, words.browseTab));

    // A movie's file.
    await app.tap(
      find.widgetWithText(
        ListTile,
        words.titleWithYear(FakeBazarr.movieTitle, '2020'),
      ),
    );
    await app.syncAndDelete(
      words,
      bazarr,
      path: movieFile,
      kind: 'movies',
      type: 'movie',
      id: movieId,
      query: {'radarrid': '$movieId'},
    );
    await app.back();

    // An episode's file, by way of its series.
    await app.tap(find.widgetWithText(ChoiceChip, words.series));
    await app.tap(
      find.widgetWithText(
        ListTile,
        words.titleWithYear(FakeBazarr.seriesTitle, '2019'),
      ),
    );
    await app.tap(
      find.widgetWithText(ListTile, '1x3 - ${FakeBazarr.episodeTitle}'),
    );
    await app.syncAndDelete(
      words,
      bazarr,
      path: episodeFile,
      kind: 'episodes',
      type: 'episode',
      id: episodeId,
      query: {'seriesid': '$seriesId', 'episodeid': '$episodeId'},
    );
    expect(bazarr.writes, hasLength(4));
  });

  appTest('shows subtitles and their actions on titles of linked services', (
    app,
  ) async {
    final bazarr = fakeBazarr();
    final server = await app.serve(bazarr.call);
    final radarr = await app.serve(radarrWithDetails().call);
    final sonarr = await app.serve(sonarrWithDetails().call);
    final words = bazarrStrings;
    final radarrStrings = await RadarrLocalizations.delegate.load(
      const Locale('en'),
    );
    await app.addService(
      'Radarr',
      address: radarr.address,
      apiKey: key,
      version: radarrVersion,
    );
    await app.openServices();
    for (final (service, address, version) in [
      ('Sonarr', sonarr.address, sonarrVersion),
      ('Bazarr', server.address, FakeBazarr.version),
    ]) {
      await app.addService(
        service,
        address: address,
        apiKey: key,
        version: version,
      );
    }
    final slot = find.byType(SubtitlesSlot, skipOffstage: false);
    final heading = find.text(strings.subtitleSlotTitle);
    final manage = app.button(strings.subtitleSlotManage('Bazarr'));
    Future<void> openMovie() async {
      await app.goTo(strings.navLibrary);
      await app.tap(find.text(FakeBazarr.movieTitle));
      await app.waitFor(find.widgetWithText(AppBar, FakeBazarr.movieTitle));
    }

    // Nothing is linked: the same title, and not a word of it to Bazarr, which
    // has only been asked what it is. The history comes after the place of the
    // subtitles.
    await openMovie();
    await app.scrollTo(find.text(radarrStrings.movieNoHistory));
    expect(slot, findsOneWidget);
    expect(heading, findsNothing);
    expect(
      server.requests.where((request) => request.path != '/api/system/status'),
      isEmpty,
    );
    await app.back();

    // The user links both.
    await app.openServices();
    await app.serviceAction('Bazarr', strings.serviceLinks);
    for (final address in [radarr.address, sonarr.address]) {
      final choice = find.widgetWithText(RadioListTile<String>, address);
      await app.tap(choice);
      await app.waitUntil(
        () => app.tester
            .widgetList<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .any(
              (group) =>
                  group.groupValue ==
                  app.tester.widget<RadioListTile<String>>(choice).value,
            ),
        reason: 'the link to $address to be saved',
      );
    }
    await app.back();

    // The movie: what it lacks and has, and a deletion by way of the slot,
    // which reads again on return.
    await openMovie();
    await app.scrollTo(heading);
    await app.waitFor(find.text(strings.subtitleSlotMissing('es, fr')));
    expect(find.text(strings.subtitleSlotFiles('en')), findsOneWidget);
    await app.scrollTo(manage);
    await app.tap(manage);
    await app.tap(labelled(words.deleteFile(movieFile)));
    await app.confirm(words.deleteButton);
    await app.waitFor(find.text(words.noFiles));
    expectWrite(
      bazarr,
      1,
      'DELETE movies/subtitles',
      query: {'radarrid': '$movieId'},
      form: {
        'language': 'en',
        'forced': 'False',
        'hi': 'False',
        'path': movieFile,
      },
    );
    await app.back();
    await app.waitFor(find.text(strings.subtitleSlotNoFiles));
    expect(
      find.text(strings.subtitleSlotMissing('es, fr, en')),
      findsOneWidget,
    );
    await app.back();

    // The series: how many are missing, and the way to its episodes.
    await app.tap(find.widgetWithText(Tab, strings.tabSeries));
    await app.tap(find.text(FakeBazarr.seriesTitle));
    await app.waitFor(find.widgetWithText(AppBar, FakeBazarr.seriesTitle));
    await app.scrollTo(heading);
    await app.waitFor(find.text(strings.subtitleSlotMissingCount(2)));
    await app.scrollTo(manage);
    await app.tap(manage);
    await app.waitFor(
      find.widgetWithText(ListTile, '1x3 - ${FakeBazarr.episodeTitle}'),
    );
    await app.back();

    // The episode: its subtitles, and an automatic search by way of the slot.
    await app.scrollTo(find.text('Season 1'));
    await app.tap(find.text('Season 1'));
    await app.tap(find.text('3. ${FakeBazarr.episodeTitle}'));
    await app.scrollTo(heading);
    final german = words.languageHi('de');
    final italian = words.languageForced('it');
    await app.waitFor(
      find.text(strings.subtitleSlotMissing('$german, $italian')),
    );
    expect(find.text(strings.subtitleSlotFiles('en')), findsOneWidget);
    await app.scrollTo(manage);
    await app.tap(manage);
    await app.tap(labelled(words.automaticSearchFor(german)));
    await app.waitFor(find.text(words.sentNote('Bazarr')));
    expectWrite(
      bazarr,
      2,
      'PATCH episodes/subtitles',
      query: {'seriesid': '$seriesId', 'episodeid': '$episodeId'},
      form: {'language': 'de', 'forced': 'False', 'hi': 'True'},
    );
    await app.back();
    await app.waitFor(find.text(strings.subtitleSlotMissing(italian)));
    expect(find.text(strings.subtitleSlotFiles('en, $german')), findsOneWidget);
  });
}

/// The text of a button that is read out as [label].
Finder labelled(String label) => find.byWidgetPredicate(
  (widget) => widget is Text && widget.semanticsLabel == label,
);

/// The change that Bazarr was last asked for, which is its [count]th.
void expectWrite(
  FakeBazarr bazarr,
  int count,
  String request, {
  required Map<String, String> query,
  required Map<String, String> form,
}) {
  expect(bazarr.writes, hasLength(count));
  final write = bazarr.writes.last;
  expect('${write.method} ${write.path}', request);
  expect(write.query, query);
  expect(write.form, form);
}

extension on AppHarness {
  /// To the subtitles of the service "Bazarr", from More.
  Future<void> openSubtitles() async {
    await goTo(strings.navMore);
    await goTo(strings.navMore);
    await tap(find.widgetWithText(ListTile, strings.moreSubtitles));
    await tap(find.widgetWithText(ListTile, 'Bazarr'));
  }

  /// Waits for the one result of a manual search, in [language].
  Future<void> expectCandidate(
    BazarrLocalizations words, {
    required String language,
  }) async {
    await waitFor(find.text(FakeBazarr.provider));
    for (final line in [
      words.historyLanguage(language),
      words.candidateScore(91.5),
      words.matches('title, release group'),
      words.doesNotMatch('resolution'),
    ]) {
      expect(find.text(line), findsOneWidget);
    }
  }

  /// Presses [label] in the confirmation that is open.
  Future<void> confirm(String label) async {
    final dialog = find.byType(AlertDialog);
    await tap(find.descendant(of: dialog, matching: button(label)));
    await waitUntilGone(dialog);
  }

  /// On the screen of a movie or episode: synchronizes and then deletes the
  /// English file at [path], each only once confirmed.
  Future<void> syncAndDelete(
    BazarrLocalizations words,
    FakeBazarr bazarr, {
    required String path,
    required String kind,
    required String type,
    required int id,
    required Map<String, String> query,
  }) async {
    final file = find.text('en\n$path');
    await waitFor(file);
    final before = bazarr.writes.length;
    final cancel = lookupUiLocalizations(const Locale('en')).cancel;
    const language = {'language': 'en', 'forced': 'False', 'hi': 'False'};

    for (final (action, title, confirmLabel) in [
      (words.syncFile(path), words.syncTitle, words.syncButton),
      (words.deleteFile(path), words.deleteTitle, words.deleteButton),
    ]) {
      final sent = bazarr.writes.length;
      // The confirmation names the file, and declining it sends nothing.
      await tap(labelled(action));
      await waitFor(find.text(title));
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(path),
        ),
        findsOneWidget,
      );
      await confirm(cancel);
      expect(bazarr.writes, hasLength(sent));
      expect(file, findsOneWidget);

      await tap(labelled(action));
      await confirm(confirmLabel);
      await waitUntil(
        () => bazarr.writes.length > sent,
        reason: '$confirmLabel to be sent',
      );
      if (confirmLabel == words.syncButton) {
        await waitFor(find.text(words.sentNote('Bazarr')));
        expectWrite(
          bazarr,
          before + 1,
          'PATCH subtitles',
          query: {'action': 'sync'},
          form: {...language, 'type': type, 'id': '$id', 'path': path},
        );
      }
    }
    await waitUntilGone(file);
    expect(find.text(words.noFiles), findsOneWidget);
    expectWrite(
      bazarr,
      before + 2,
      'DELETE $kind/subtitles',
      query: query,
      form: {...language, 'path': path},
    );
  }

  /// Scrolls the page down until [finder] is there.
  Future<void> scrollTo(Finder finder) async {
    final page = find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first;
    await waitFor(page);
    await tester.scrollUntilVisible(finder, 300, scrollable: page);
    await settle();
  }
}

/// A Radarr that also answers for the screen of the movie [movieId].
FakeServarr radarrWithDetails() {
  final radarr = fakeRadarr(
    apiKey: key,
    movies: ['Another Movie', FakeBazarr.movieTitle],
  );
  final movies = radarr.answers['movie']! as List<Object?>;
  radarr.answers.addAll({
    'movie/$movieId': movies[movieId - 1],
    'moviefile': const <Object?>[],
    'credit': const <Object?>[],
    'history/movie': const <Object?>[],
  });
  return radarr;
}

/// A Sonarr with one series of one episode, and what their screens read.
FakeServarr sonarrWithDetails() {
  const statistics = {
    'episodeCount': 1,
    'episodeFileCount': 1,
    'totalEpisodeCount': 1,
  };
  const series = {
    'id': seriesId,
    'title': FakeBazarr.seriesTitle,
    'sortTitle': 'example series',
    'year': 2019,
    'monitored': true,
    'statistics': statistics,
    'seasons': [
      {'seasonNumber': 1, 'monitored': true, 'statistics': statistics},
    ],
  };
  return fakeSonarr(apiKey: key)
    ..answers.addAll({
      'series': [series],
      'series/$seriesId': series,
      // Asked for by its series and by its own id; it is the only one.
      'episode': [
        {
          'id': episodeId,
          'seriesId': seriesId,
          'series': series,
          'title': FakeBazarr.episodeTitle,
          'seasonNumber': 1,
          'episodeNumber': 3,
          'monitored': true,
          'hasFile': true,
          'airDateUtc': '2019-03-01T20:00:00Z',
        },
      ],
      'episodefile': const <Object?>[],
      'history/series': const <Object?>[],
    });
}
