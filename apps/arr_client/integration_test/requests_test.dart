/// User story 9, "Request media", and scenario 6 of story 3, merged search
/// results (spec.md), in the running app on a device, against servers that the
/// test runs on the device itself. A member signed in with a local account and
/// an administrator with the API key are two profiles on one Seerr.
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

/// The English strings of the Seerr screens.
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

    // The member: Home lists their own requests, and none to approve.
    await app.addSeerr(server, as: member);
    await app.goTo(strings.navHome);
    await app.waitFor(find.text(strings.homeOwnRequests));
    await app.waitFor(homeRequest(lantern.name));
    expect(find.text(strings.homePendingRequests), findsNothing);

    // A movie, which they may request, but not in 4K.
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
    // It appears with its status, and is not offered twice.
    await app.waitFor(find.text(words.requestPending));
    expect(find.text(words.availabilityPending), findsOneWidget);
    expect(app.button(words.request), findsNothing);
    await app.back();

    // A series, for which the seasons are chosen.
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
    // The season asked for is taken; the other is still open.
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

    // A movie that is there: nothing is offered, though it is not there in 4K.
    await app.tap(find.text(peak.name));
    await app.waitFor(find.text(words.availabilityAvailable));
    expect(app.button(words.request), findsNothing);
    expect(app.button(words.request4k), findsNothing);
    await app.back();
    await app.back();

    // Of the requests, only their own pending ones can be changed, and only by
    // deleting them.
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

    await app.goTo(strings.navHome);
    await app.waitUntilGone(homeRequest(lantern.name));
    await app.waitFor(homeRequest(comet.name, strings.homeRequestPending));

    // The administrator: Home lists what waits for approval.
    await app.useAdmin(server);
    await app.goTo(strings.navHome);
    await app.waitFor(find.text(strings.homePendingRequests));
    for (final title in [comet, valley]) {
      await app.waitFor(
        homeRequest(title.name, strings.homeRequestedBy(member.name)),
      );
    }
    expect(homeRequest(harbor.name), findsNothing);
    expect(find.text(strings.homeOwnRequests), findsNothing);

    // 4K is tracked by itself: asked for where the standard one is there.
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
    // The standard variant, above, is as it was; the new status is under 4K.
    double top(String text) => app.tester.getTopLeft(find.text(text)).dy;
    expect(top(words.availabilityAvailable), lessThan(top(words.variant4k)));
    expect(
      top(words.availabilityProcessing),
      greaterThan(top(words.variant4k)),
    );
    expect(top(words.requestApproved), greaterThan(top(words.variant4k)));
    await app.back();
    await app.back();

    // Approve, decline, retry and delete.
    await app.openRequests();
    await app.tap(rowButton(app, cometRequest, words.approve));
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
    await app.expectWrite(seerr, admin, 'POST request/${failed.id}/retry');
    await app.waitFor(rowText(failed, words.requestApproved));
    expect(rowButton(app, failed, words.retryRequest), findsNothing);

    await app.tap(rowButton(app, valleyRequest, words.delete));
    await app.tap(app.button(words.deleteRequest));
    await app.expectWrite(seerr, admin, 'DELETE request/${valleyRequest.id}');
    await app.waitUntilGone(requestRow(valleyRequest));
    await app.back();

    await app.goTo(strings.navHome);
    await app.waitFor(find.text(strings.homeNothingPending));

    // The member sees what became of theirs.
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

    // How the requests for those that have one stand, for each variant.
    final requested = {
      pearl: words.requestPending,
      willow: words.requestApproved,
      umber: words.in4k(words.requestCompleted),
      peaks: words.requestApproved,
    };

    // What a row of the discover screen says of a title.
    Future<void> expectRow(FakeTitle title, List<String> lines) async {
      final row = find.widgetWithText(InkWell, title.name);
      Finder said(String line) =>
          find.descendant(of: row, matching: find.text(line));
      await app.waitFor(row);
      // A list says nothing of requests: that comes once the row has had the
      // title's own record read.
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

    // A visit to a title leaves its row saying the same.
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

    // The search of Discover.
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

    // The app-wide search reads each title's requests by itself.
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
          // In the library, as the id says.
          found(watch.name, {'tmdbId': watch.tmdbId, 'id': 7}),
          // The same name and year as one of Seerr's, but another movie.
          found(night.name, {'tmdbId': 999}),
        ],
        'rootfolder': [
          {'id': 1, 'path': '/fake/movies', 'accessible': true},
        ],
        'qualityprofile': [
          {'id': 1, 'name': 'HD'},
        ],
      });
    // Shares only the TVDB id with Seerr's series.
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
    // Two movies of both, and the two of one name that are not the same.
    await app.waitFor(
      find.widgetWithText(Tab, strings.searchTabCount(strings.tabMovies, 4)),
    );
    Finder inTile(String title, Finder what) =>
        find.descendant(of: tile(title), matching: what);
    final request = app.button(strings.searchRequest);
    final inRadarr = find.text(strings.searchInLibrary('Radarr'));

    // Once, with the request service's part and the way to add it.
    await app.waitFor(inTile(lights.name, request));
    expect(tile(lights.name), findsOneWidget);
    expect(inTile(lights.name, inRadarr), findsNothing);
    // Once, as what Radarr has, with nothing left to request.
    await app.waitFor(
      inTile(watch.name, find.text(strings.searchAvailabilityAvailable)),
    );
    // Read through: only then is anything offered.
    await app.waitUntilGone(
      inTile(watch.name, find.byType(LinearProgressIndicator)),
    );
    expect(tile(watch.name), findsOneWidget);
    expect(inTile(watch.name, inRadarr), findsOneWidget);
    expect(inTile(watch.name, request), findsNothing);
    // Without a shared identifier, apart: one to request, one only to add.
    expect(tile(night.name), findsNWidgets(2));
    expect(
      inTile(night.name, find.byType(SearchRequestStatus)),
      findsOneWidget,
    );
    expect(inTile(night.name, request), findsOneWidget);

    // Adding offers the movie server, and no other.
    await app.tap(inTile(lights.name, find.text(lights.name)));
    await app.expectAddTarget(lights.name, 'Radarr', '/fake/movies');
    await app.back();

    // The series is one as well, by its TVDB id.
    await app.tap(
      find.widgetWithText(Tab, strings.searchTabCount(strings.tabSeries, 1)),
    );
    await app.waitFor(inTile(patrol.name, request));
    expect(tile(patrol.name), findsOneWidget);
    await app.tap(inTile(patrol.name, find.text(patrol.name)));
    await app.expectAddTarget(patrol.name, 'Sonarr', '/fake/series');
    await app.back();

    // A request from the search, which then shows how it stands.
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
    // Nothing was added: the request went to Seerr only.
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

    // Another's issue is read, and nothing more.
    await app.openIssues();
    await app.tap(find.text(atoll.name));
    await app.waitFor(find.text('The picture stutters.'));
    expect(app.button(words.resolveIssue), findsNothing);
    expect(find.byType(TextField), findsNothing);
    await app.back();

    // Their own, which they add to.
    await app.tap(find.text(quarry.name));
    await app.waitFor(find.text(problem));
    await app.comment(seerr, member, filed, 'Still so on a second try.');
    await app.resolveAndReopen(seerr, member, filed);
    await app.back();
    await app.back();

    // The administrator reads it, answers, resolves and reopens.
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

/// The result of the app-wide search titled [title].
Finder tile(String title) => find.widgetWithText(SearchTile, title);

/// The row of Home for the request of [title], also saying [detail].
Finder homeRequest(String title, [String? detail]) {
  final row = find.widgetWithText(ListTile, title);
  if (detail == null) return row;
  return find.ancestor(of: find.textContaining(detail), matching: row);
}

/// The row of the list of requests for [request].
Finder requestRow(FakeRequest request) => find.byKey(ValueKey<int>(request.id));

Finder rowText(FakeRequest request, String text) =>
    find.descendant(of: requestRow(request), matching: find.text(text));

Finder rowButton(AppHarness app, FakeRequest request, String label) =>
    find.descendant(of: requestRow(request), matching: app.button(label));

extension on AppHarness {
  /// Adds the Seerr at [server] to the active profile, which has no service
  /// yet, signed in [as] the member with their account or as the
  /// administrator with the API key.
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

  /// Switches to a second profile, which signs in as the administrator.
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

  /// Opens the add sheet from the screen of [title], expects it to offer the
  /// server [name] alone, with its [folder], and closes it.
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
    // As the system's back button.
    await tester.binding.handlePopRoute();
    await waitUntilGone(sheet);
  }

  bool enabled(String label) =>
      tester.widget<ButtonStyleButton>(button(label)).enabled;

  /// Waits for the next change the server receives, which is [write] of [by].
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

  /// Resolves the open issue on screen and reopens it.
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

  /// Adds [message] to the issue on screen.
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
    // The field is emptied, and the comment is among those read again.
    await waitUntil(
      () =>
          tester.widget<TextField>(field).controller!.text.isEmpty &&
          find.text(message).evaluate().length == 1,
      reason: 'the comment among the others',
    );
  }
}

/// How many changes of each server the test has looked at.
final _seen = Expando<int>();
