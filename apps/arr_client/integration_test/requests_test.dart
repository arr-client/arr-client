library;

import 'package:arr_client/features/search/search_request_status.dart';
import 'package:arr_client/features/search/search_tile.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/seerr_module.dart';

import 'support/fake_seerr.dart';
import 'support/fake_server.dart';
import 'support/fake_services.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';
const radarrVersion = '5.20.0.1000';
const sonarrVersion = '4.0.9.2000';
const member = FakeSeerr.member;
const admin = FakeSeerr.admin;

late SeerrLocalizations words;

void main() {
  setUpAll(() async {
    words = await SeerrLocalizations.delegate.load(const Locale('en'));
  });

  appTest('offers each identity what it may do, and carries requests through '
      'approval, decline, retry and deletion', (app) async {
    final comet = FakeTitle(11, 'Amber Comet');
    final valley = FakeTitle(31, 'Cinder Valley', series: true);
    final peak = FakeTitle(13, 'Granite Peak', status: MediaStatus.available);
    final harbor = FakeTitle(14, 'Iron Harbor');
    final lantern = FakeTitle(15, 'Dune Lantern', status: MediaStatus.pending);
    final seerr = FakeSeerr(
      apiKey: key,
      titles: [comet, valley, peak, harbor, lantern],
      lists: const {
        'discover/trending': [11, 31, 13],
      },
    );
    final failed = seerr.seed(harbor, member, status: RequestState.failed);
    final unwanted = seerr.seed(lantern, member);
    final server = await app.serve(seerr.call);

    await app.addSeerr(server, as: member);
    await app.goToOverview();
    await app.waitFor(find.text(strings.homeOwnRequests));
    await app.waitFor(homeRequest(lantern.name));
    expect(find.text(strings.homePendingRequests), findsNothing);

    await app.openDiscover();
    await app.tap(find.text(comet.name));
    await app.waitFor(app.button(words.request));
    expect(find.text(words.availabilityNone), findsOneWidget);
    expect(find.text(words.variant4k), findsNothing);
    expect(app.button(words.request4k), findsNothing);
    await app.tap(app.button(words.request));
    await app.waitFor(find.text(words.quotaUsedInDays(2, 20, 7)));
    await app.tap(app.button(words.requestMovie));
    await app.expectWrite(seerr, member, 'POST request', {
      'mediaType': 'movie',
      'mediaId': comet.tmdbId,
      'is4k': false,
    });
    await app.waitFor(find.text(words.requestPending));
    expect(find.text(words.availabilityPending), findsOneWidget);
    expect(app.button(words.request), findsNothing);
    await app.back();

    await app.tap(find.text(valley.name));
    await app.tap(app.button(words.request));
    final second = find.widgetWithText(CheckboxListTile, words.seasonNumber(2));
    await app.waitFor(second);
    expect(app.enabled(words.requestSeasons(0)), isFalse);
    await app.tap(second);
    await app.tap(app.button(words.requestSeasons(1)));
    await app.expectWrite(seerr, member, 'POST request', {
      'mediaType': 'tv',
      'mediaId': valley.tmdbId,
      'is4k': false,
      'seasons': [2],
    });
    await app.waitFor(find.text(words.requestPending));
    await app.tap(app.button(words.request));
    await app.waitFor(find.textContaining(words.seasonRequested));
    expect(app.tester.widget<CheckboxListTile>(second).onChanged, isNull);
    expect(
      app.tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, words.seasonNumber(1)),
          )
          .onChanged,
      isNotNull,
    );
    await app.back();
    await app.back();

    await app.tap(find.text(peak.name));
    await app.waitFor(find.text(words.availabilityAvailable));
    expect(app.button(words.request), findsNothing);
    expect(app.button(words.request4k), findsNothing);
    await app.back();
    await app.back();

    final [_, _, cometRequest, valleyRequest] = seerr.requests;
    await app.openRequests();
    for (final request in [unwanted, cometRequest, valleyRequest]) {
      await app.waitFor(rowButton(app, request, words.delete));
    }
    expect(requestRow(failed), findsOneWidget);
    expect(rowButton(app, failed, words.delete), findsNothing);
    for (final label in [words.approve, words.decline, words.retryRequest]) {
      expect(app.button(label), findsNothing);
    }
    await app.tap(rowButton(app, unwanted, words.delete));
    await app.tap(app.button(words.deleteRequest));
    await app.expectWrite(seerr, member, 'DELETE request/${unwanted.id}');
    await app.waitUntilGone(requestRow(unwanted));
    await app.back();

    await app.goToOverview();
    await app.waitUntilGone(homeRequest(lantern.name));
    await app.waitFor(homeRequest(comet.name, strings.homeRequestPending));

    await app.useAdmin(server);
    await app.goToOverview();
    await app.waitFor(find.text(strings.homePendingRequests));
    for (final title in [comet, valley]) {
      await app.waitFor(
        homeRequest(title.name, strings.homeRequestedBy(member.name)),
      );
    }
    expect(homeRequest(harbor.name), findsNothing);
    expect(find.text(strings.homeOwnRequests), findsNothing);

    await app.openDiscover();
    await app.tap(find.text(peak.name));
    await app.waitFor(app.button(words.request4k));
    expect(app.button(words.request), findsNothing);
    await app.tap(app.button(words.request4k));
    await app.tap(app.button(words.requestMovie));
    await app.expectWrite(seerr, admin, 'POST request', {
      'mediaType': 'movie',
      'mediaId': peak.tmdbId,
      'is4k': true,
    });
    await app.waitFor(find.text(words.requestApproved));
    expect(app.button(words.request4k), findsNothing);
    double top(String text) => app.tester.getTopLeft(find.text(text)).dy;
    expect(top(words.availabilityAvailable), lessThan(top(words.variant4k)));
    expect(
      top(words.availabilityProcessing),
      greaterThan(top(words.variant4k)),
    );
    expect(top(words.requestApproved), greaterThan(top(words.variant4k)));
    await app.back();
    await app.back();

    await app.openRequests();
    await app.waitFor(find.widgetWithText(ChoiceChip, words.filterPending));
    await app.tap(find.widgetWithText(ChoiceChip, words.filterAll));
    await app.tap(rowButton(app, cometRequest, words.approve));
    await app.tap(app.button(words.approveAndSend));
    await app.expectWrite(
      seerr,
      admin,
      'POST request/${cometRequest.id}/approve',
    );
    await app.waitFor(rowText(cometRequest, words.requestApproved));
    expect(rowButton(app, cometRequest, words.approve), findsNothing);
    expect(rowButton(app, cometRequest, words.decline), findsNothing);

    await app.tap(rowButton(app, valleyRequest, words.decline));
    await app.tap(app.button(words.declineRequest));
    await app.expectWrite(
      seerr,
      admin,
      'POST request/${valleyRequest.id}/decline',
    );
    await app.waitFor(rowText(valleyRequest, words.requestDeclined));

    await app.waitFor(rowText(failed, words.requestFailedStatus));
    await app.tap(rowButton(app, failed, words.retryRequest));
    await app.tap(app.button(words.retryAndSend));
    await app.expectWrite(seerr, admin, 'POST request/${failed.id}/retry');
    await app.waitFor(rowText(failed, words.requestApproved));
    expect(rowButton(app, failed, words.retryRequest), findsNothing);

    await app.tap(rowButton(app, valleyRequest, words.delete));
    await app.tap(app.button(words.deleteRequest));
    await app.expectWrite(seerr, admin, 'DELETE request/${valleyRequest.id}');
    await app.waitUntilGone(requestRow(valleyRequest));
    await app.back();

    await app.goToOverview();
    await app.waitFor(find.text(strings.homeNothingPending));

    await app.switchProfile('Default');
    await app.waitFor(
      homeRequest(
        comet.name,
        '${strings.homeRequestApproved} · ${strings.homeRequestProcessing}',
      ),
    );
    expect(homeRequest(valley.name), findsNothing);
    expect(seerr.writes, hasLength(8));
  });

  appTest('shows availability and request status in every list, in Discover '
      'search and in the app-wide search', (app) async {
    final pearl = FakeTitle(21, 'Lumen Pearl', status: MediaStatus.pending);
    final prairie = FakeTitle(22, 'Quiet Prairie');
    final river = FakeTitle(23, 'Lumen River', status: MediaStatus.available);
    final willow = FakeTitle(
      24,
      'Lumen Willow',
      status: MediaStatus.processing,
    );
    final umber = FakeTitle(25, 'Lumen Umber', status4k: MediaStatus.available);
    final peaks = FakeTitle(
      41,
      'Lumen Peaks',
      series: true,
      status: MediaStatus.partial,
    );
    final falls = FakeTitle(42, 'Silent Falls', series: true);
    final seerr = FakeSeerr(
      apiKey: key,
      titles: [pearl, prairie, river, willow, umber, peaks, falls],
      lists: const {
        'discover/trending': [21, 22],
        'discover/movies': [23],
        'discover/tv': [41],
        'discover/movies/upcoming': [24, 25],
        'discover/tv/upcoming': [42],
      },
    );
    seerr.seed(pearl, member);
    seerr.seed(willow, member, status: RequestState.approved);
    seerr.seed(umber, member, status: RequestState.completed, is4k: true);
    seerr.seed(peaks, member, status: RequestState.approved, seasons: [1]);
    final server = await app.serve(seerr.call);
    await app.addSeerr(server, as: member);

    final requested = {
      pearl: words.requestPending,
      willow: words.requestApproved,
      umber: words.in4k(words.requestCompleted),
      peaks: words.requestApproved,
    };

    Future<void> expectRow(FakeTitle title, List<String> lines) async {
      final row = find.widgetWithText(InkWell, title.name);
      Finder said(String line) =>
          find.descendant(of: row, matching: find.text(line));
      await app.waitFor(row);
      final status = requested[title];
      if (status != null) await app.waitFor(said(status));
      for (final line in [...lines, ?status]) {
        expect(said(line), findsOneWidget, reason: '${title.name}: $line');
      }
    }

    final available4k = words.in4k(words.availabilityAvailable);
    final shown = {
      pearl: [words.availabilityPending],
      prairie: [words.availabilityNone],
      river: [words.availabilityAvailable],
      willow: [words.availabilityProcessing],
      umber: [words.availabilityNone, available4k],
      peaks: [words.availabilityPartial],
      falls: [words.availabilityNone],
    };

    await app.openDiscover();
    for (final (category, titles) in [
      (words.categoryTrending, [pearl, prairie]),
      (words.categoryPopularMovies, [river]),
      (words.categoryPopularSeries, [peaks]),
      (words.categoryUpcomingMovies, [willow, umber]),
      (words.categoryUpcomingSeries, [falls]),
    ]) {
      await app.tap(find.widgetWithText(ChoiceChip, category));
      for (final title in titles) {
        await expectRow(title, shown[title]!);
      }
    }

    expect(
      server.requests
          .map((request) => request.path)
          .where((path) => path.startsWith('/api/v1/discover/'))
          .toSet(),
      {for (final path in seerr.lists.keys) '/api/v1/$path'},
    );

    for (final (category, title) in [
      (words.categoryTrending, pearl),
      (words.categoryUpcomingMovies, umber),
    ]) {
      await app.tap(find.widgetWithText(ChoiceChip, category));
      await app.tap(find.text(title.name));
      await app.waitFor(app.button(words.reportIssue));
      await app.back();
      await expectRow(title, shown[title]!);
    }

    await app.enterInto(
      find.widgetWithText(TextField, words.searchLabel),
      'lumen',
    );
    await app.tap(find.byTooltip(words.searchSubmit));
    await app.waitUntilGone(find.text(prairie.name));
    for (final title in [pearl, river, willow, umber, peaks]) {
      await expectRow(title, shown[title]!);
    }
    expect(
      server.requests
          .where((request) => request.path == '/api/v1/search')
          .map((request) => request.query['query']!.single),
      ['lumen'],
    );
    expect(find.text(falls.name), findsNothing);
    await app.back();

    await app.tap(find.byTooltip(strings.search));
    await app.enterInto(find.byType(TextField), 'lumen');
    for (final (title, lines) in [
      (pearl, [words.availabilityPending, words.requestPending]),
      (river, [words.availabilityAvailable]),
      (willow, [words.availabilityProcessing, words.requestApproved]),
      (
        umber,
        [
          words.availabilityNone,
          strings.search4k(strings.searchAvailabilityAvailable),
          strings.search4k(strings.searchRequestCompleted),
        ],
      ),
    ]) {
      for (final line in lines) {
        await app.waitFor(
          find.descendant(of: tile(title.name), matching: find.text(line)),
        );
      }
    }
    await app.tap(
      find.widgetWithText(Tab, strings.searchTabCount(strings.tabSeries, 1)),
    );
    for (final line in [
      strings.searchAvailabilityPartial,
      strings.searchRequestApproved,
    ]) {
      await app.waitFor(
        find.descendant(of: tile(peaks.name), matching: find.text(line)),
      );
    }
    expect(seerr.writes, isEmpty);
  });

  appTest('shows a title that a library and the request service find once, and '
      'requests it from the search', (app) async {
    final lights = FakeTitle(101, 'Harbor Lights');
    final watch = FakeTitle(102, 'Harbor Watch', status: MediaStatus.available);
    final night = FakeTitle(103, 'Harbor Night');
    final patrol = FakeTitle(201, 'Harbor Patrol', series: true, tvdbId: 9201);
    final seerr = FakeSeerr(
      apiKey: key,
      titles: [lights, watch, night, patrol],
    );
    Map<String, Object?> found(String title, Map<String, Object?> ids) => {
      'title': title,
      'year': 2020,
      ...ids,
    };
    final radarr = fakeRadarr(apiKey: key)
      ..answers.addAll({
        'movie/lookup': [
          found(lights.name, {'tmdbId': lights.tmdbId}),
          found(watch.name, {'tmdbId': watch.tmdbId, 'id': 7}),
          found(night.name, {'tmdbId': 999}),
        ],
        'rootfolder': [
          {'id': 1, 'path': '/fake/movies', 'accessible': true},
        ],
        'qualityprofile': [
          {'id': 1, 'name': 'HD'},
        ],
      });
    final sonarr = fakeSonarr(apiKey: key)
      ..answers.addAll({
        'series/lookup': [
          found(patrol.name, {'tvdbId': patrol.tvdbId, 'tmdbId': 0}),
        ],
        'rootfolder': [
          {'id': 1, 'path': '/fake/series', 'accessible': true},
        ],
        'qualityprofile': [
          {'id': 1, 'name': 'HD'},
        ],
      });
    final server = await app.serve(seerr.call);
    final movies = await app.serve(radarr.call);
    final series = await app.serve(sonarr.call);
    await app.addSeerr(server, as: member);
    for (final (service, address, version) in [
      ('Radarr', movies.address, radarrVersion),
      ('Sonarr', series.address, sonarrVersion),
    ]) {
      await app.openServices();
      await app.addService(
        service,
        address: address,
        apiKey: key,
        version: version,
      );
    }

    await app.goTo(strings.navHome);
    await app.tap(find.byTooltip(strings.search));
    await app.enterInto(find.byType(TextField), 'harbor');
    await app.waitFor(
      find.widgetWithText(Tab, strings.searchTabCount(strings.tabMovies, 4)),
    );
    Finder inTile(String title, Finder what) =>
        find.descendant(of: tile(title), matching: what);
    final request = app.button(strings.searchRequest);
    final inRadarr = find.text(strings.searchInLibrary('Radarr'));

    await app.waitFor(inTile(lights.name, request));
    expect(tile(lights.name), findsOneWidget);
    expect(inTile(lights.name, inRadarr), findsNothing);
    await app.waitFor(
      inTile(watch.name, find.text(strings.searchAvailabilityAvailable)),
    );
    await app.waitUntilGone(
      inTile(watch.name, find.byType(LinearProgressIndicator)),
    );
    expect(tile(watch.name), findsOneWidget);
    expect(inTile(watch.name, inRadarr), findsOneWidget);
    expect(inTile(watch.name, request), findsNothing);
    expect(tile(night.name), findsNWidgets(2));
    expect(
      inTile(night.name, find.byType(SearchRequestStatus)),
      findsOneWidget,
    );
    expect(inTile(night.name, request), findsOneWidget);

    await app.tap(inTile(lights.name, find.text(lights.name)));
    await app.expectAddTarget(lights.name, 'Radarr', '/fake/movies');
    await app.back();

    await app.tap(
      find.widgetWithText(Tab, strings.searchTabCount(strings.tabSeries, 1)),
    );
    await app.waitFor(inTile(patrol.name, request));
    expect(tile(patrol.name), findsOneWidget);
    await app.tap(inTile(patrol.name, find.text(patrol.name)));
    await app.expectAddTarget(patrol.name, 'Sonarr', '/fake/series');
    await app.back();

    await app.tap(
      find.widgetWithText(Tab, strings.searchTabCount(strings.tabMovies, 4)),
    );
    await app.tap(inTile(lights.name, request));
    await app.tap(app.button(words.requestMovie));
    await app.expectWrite(seerr, member, 'POST request', {
      'mediaType': 'movie',
      'mediaId': lights.tmdbId,
      'is4k': false,
    });
    await app.waitFor(
      inTile(lights.name, find.text(strings.searchRequestPending)),
    );
    expect(
      inTile(lights.name, find.text(strings.searchAvailabilityPending)),
      findsOneWidget,
    );
    expect(inTile(lights.name, request), findsNothing);
    expect(
      [...movies.requests, ...series.requests].map((sent) => sent.method),
      everyElement('GET'),
    );
  });

  appTest('files an issue, whose comments are read and added to, and which the '
      'administrator resolves and reopens', (app) async {
    final quarry = FakeTitle(51, 'Quiet Quarry', status: MediaStatus.available);
    final atoll = FakeTitle(52, 'Remote Atoll', status: MediaStatus.available);
    final seerr = FakeSeerr(
      apiKey: key,
      titles: [quarry, atoll],
      lists: const {
        'discover/trending': [51],
      },
    );
    seerr.seedIssue(atoll, admin, 'The picture stutters.');
    final server = await app.serve(seerr.call);
    await app.addSeerr(server, as: member);

    const problem = 'No sound after ten minutes.';
    await app.openDiscover();
    await app.tap(find.text(quarry.name));
    await app.tap(app.button(words.reportIssue));
    await app.tap(find.widgetWithText(ChoiceChip, words.issueTypeAudio));
    await app.enterInto(
      find.widgetWithText(TextField, words.issueMessageLabel),
      problem,
    );
    await app.tap(app.button(words.sendReport));
    await app.expectWrite(seerr, member, 'POST issue', {
      'issueType': 2,
      'message': problem,
      'mediaId': quarry.mediaId,
    });
    final filed = seerr.issues.last;
    await app.waitUntilGone(app.button(words.sendReport));
    await app.back();
    await app.back();

    await app.openIssues();
    await app.tap(find.text(atoll.name));
    await app.waitFor(find.text('The picture stutters.'));
    expect(app.button(words.resolveIssue), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await app.back();

    await app.tap(find.text(quarry.name));
    await app.waitFor(find.text(problem));
    await app.comment(seerr, member, filed, 'Still so on a second try.');
    await app.resolveAndReopen(seerr, member, filed);
    await app.back();
    await app.back();

    await app.useAdmin(server);
    await app.openIssues();
    await app.tap(find.text(quarry.name));
    await app.waitFor(find.text(problem));
    expect(find.text('Still so on a second try.'), findsOneWidget);
    await app.comment(seerr, admin, filed, 'A new copy is on its way.');

    await app.resolveAndReopen(seerr, admin, filed);
    expect(seerr.writes, hasLength(7));
  });
}

Finder tile(String title) => find.widgetWithText(SearchTile, title);

Finder homeRequest(String title, [String? detail]) {
  final row = find.widgetWithText(ListTile, title);
  if (detail == null) return row;
  return find.ancestor(of: find.textContaining(detail), matching: row);
}

Finder requestRow(FakeRequest request) => find.byKey(ValueKey<int>(request.id));

Finder rowText(FakeRequest request, String text) =>
    find.descendant(of: requestRow(request), matching: find.text(text));

Finder rowButton(AppHarness app, FakeRequest request, String label) =>
    find.descendant(of: requestRow(request), matching: app.button(label));

extension on AppHarness {
  Future<void> addSeerr(FakeServer server, {required FakeUser as}) async {
    await openAddForm('Seerr');
    await fillForm(address: server.address);
    if (as.isAdmin) {
      await tap(
        find.widgetWithText(RadioListTile<AuthKind>, strings.formApiKey),
      );
      await fillForm(apiKey: key);
    } else {
      await enter('username', FakeSeerr.email);
      await enter('password', FakeSeerr.password);
    }
    await testConnection(strings.testPassed('Seerr', FakeSeerr.version));
    await closeForm(strings.formAdd);
  }

  Future<void> useAdmin(FakeServer server) async {
    await services.profiles.createProfile('Admin');
    await switchProfile('Admin');
    await addSeerr(server, as: admin);
  }

  Future<void> _openDiscoverTab(String label) async {
    await goTo(strings.navDiscover);
    await tap(find.widgetWithText(Tab, label));
    await tap(find.widgetWithText(ListTile, 'Seerr'));
  }

  Future<void> openDiscover() => _openDiscoverTab(strings.tabBrowse);

  Future<void> openRequests() => _openDiscoverTab(strings.tabRequests);

  Future<void> openIssues() => _openDiscoverTab(strings.tabIssues);

  Future<void> expectAddTarget(String title, String name, String folder) async {
    await tap(button(strings.addItem));
    final sheet = find.text(strings.addSheetTitle(title));
    await waitFor(sheet);
    await waitFor(find.textContaining(folder));
    for (final service in ['Radarr', 'Sonarr', 'Seerr']) {
      expect(
        find.text(service),
        service == name ? findsOneWidget : findsNothing,
        reason: service,
      );
    }
    await tester.binding.handlePopRoute();
    await waitUntilGone(sheet);
  }

  bool enabled(String label) =>
      tester.widget<ButtonStyleButton>(button(label)).enabled;

  Future<void> expectWrite(
    FakeSeerr seerr,
    FakeUser by,
    String write, [
    Map<String, Object?> body = const {},
  ]) async {
    final number = _seen[seerr] ?? 0;
    _seen[seerr] = number + 1;
    await waitUntil(() => seerr.writes.length > number, reason: write);
    expect(seerr.writes, hasLength(number + 1), reason: write);
    final sent = seerr.writes[number];
    expect(sent.write, write);
    expect(sent.by, by, reason: write);
    expect(sent.body, body, reason: write);
  }

  Future<void> resolveAndReopen(
    FakeSeerr seerr,
    FakeUser by,
    FakeIssue issue,
  ) async {
    await tap(button(words.resolveIssue));
    await expectWrite(seerr, by, 'POST issue/${issue.id}/resolved');
    await waitFor(button(words.reopenIssue));
    expect(find.text(words.issueResolved), findsOneWidget);
    await tap(button(words.reopenIssue));
    await expectWrite(seerr, by, 'POST issue/${issue.id}/open');
    await waitFor(button(words.resolveIssue));
    expect(find.text(words.issueOpen), findsOneWidget);
  }

  Future<void> comment(
    FakeSeerr seerr,
    FakeUser by,
    FakeIssue issue,
    String message,
  ) async {
    final field = find.widgetWithText(TextField, words.commentLabel);
    await enterInto(field, message);
    await tap(button(words.addComment));
    await expectWrite(seerr, by, 'POST issue/${issue.id}/comment', {
      'message': message,
    });
    await waitUntil(
      () =>
          tester.widget<TextField>(field).controller!.text.isEmpty &&
          find.text(message).evaluate().length == 1,
      reason: 'the comment among the others',
    );
  }
}

final _seen = Expando<int>();
