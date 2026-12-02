/// User story 11, "Search indexers directly" (spec.md), in the running app on a
/// device, against a Prowlarr that the test runs on the device itself.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/ui.dart';

import 'support/fake_prowlarr.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';

/// The strings that the app shares between its screens.
final shared = lookupUiLocalizations(const Locale('en'));

// Unlike the guids of a real server, which can hold keys.
const mike = FakeRelease(
  guid: 'guid-mike',
  indexerId: 1,
  title: 'Mike Release',
  size: 1500000000,
  ageHours: 48,
  seeders: 10,
  leechers: 3,
  categories: [2040],
  grabStatus: 500,
);
const zulu = FakeRelease(
  guid: 'guid-zulu',
  indexerId: 2,
  title: 'Zulu Release',
  size: 700000000,
  ageHours: 24,
  categories: [5040],
  grabStatus: 409,
);
const alpha = FakeRelease(
  guid: 'guid-alpha',
  indexerId: 1,
  title: 'Alpha Release',
  size: 2500000000,
  ageHours: 100,
  seeders: 30,
  leechers: 5,
  categories: [2040],
);

// What Prowlarr reports of the one that failed: paused far into the future, so
// that it is paused whenever the test runs.
final pausedUntil = DateTime.utc(2099, 1, 5, 10, 30);
final failedAt = DateTime.utc(2026, 11, 26, 21, 34);
final failedLater = DateTime.utc(2026, 12, 1, 8, 15);

FakeProwlarr fakeProwlarr() => FakeProwlarr(
  apiKey: key,
  indexers: [
    FakeIndexer(1, 'Alpha Torrents', protocol: 'torrent'),
    FakeIndexer(
      2,
      'Beta Usenet',
      protocol: 'usenet',
      disabledTill: pausedUntil,
      mostRecentFailure: failedAt,
    ),
    FakeIndexer(3, 'Gamma Disabled', protocol: 'torrent', enabled: false),
  ],
  // In the order that the server ranks them.
  releases: [mike, zulu, alpha],
);

void main() {
  late ProwlarrLocalizations words;

  setUpAll(() async {
    words = await ProwlarrLocalizations.delegate.load(const Locale('en'));
  });

  appTest('searches with filters, sorts the results, and grabs one', (
    app,
  ) async {
    final prowlarr = fakeProwlarr();
    final server = await app.serve(prowlarr.call);
    await app.addService(
      'Prowlarr',
      address: server.address,
      apiKey: key,
      version: FakeProwlarr.version,
    );
    await app.openIndexerSearch();

    // Nothing is searched before the user asks, and a blank term is no ask.
    expect(find.text(words.searchStart), findsOneWidget);
    await app.tap(find.byTooltip(words.searchSubmit));
    await app.enterInto(app.termField(words), '   ');
    await app.tap(find.byTooltip(words.searchSubmit));
    expect(prowlarr.searches, isEmpty);

    // Scenario 1: a search of everything. The term is sent without the blanks
    // around it, and no filter that was not chosen.
    await app.enterInto(app.termField(words), '  sintel  ');
    await app.tap(find.byTooltip(words.searchSubmit));
    await app.waitFor(find.text(words.searchCount(3)));
    expectSearch(prowlarr, 1, term: 'sintel');
    expect(app.titles(), [mike.title, zulu.title, alpha.title]);

    // Each result shows its title, indexer, size, age and peers.
    app.expectRow(mike, [
      shared.releaseIndexer('Alpha Torrents'),
      shared.releaseTorrent,
      shared.releaseSize('1.4 GiB'),
      shared.releaseAge('2 d 0 h'),
      shared.releaseSeeders(10),
      shared.releaseLeechers(3),
    ]);
    app.expectRow(zulu, [
      shared.releaseIndexer('Beta Usenet'),
      shared.releaseUsenet,
      shared.releaseSize('667.6 MiB'),
      shared.releaseAge('1 d 0 h'),
    ]);
    // Usenet has no peers.
    expect(
      find.descendant(
        of: app.row(zulu),
        matching: find.textContaining('Seeders'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: app.row(zulu),
        matching: find.textContaining('Leechers'),
      ),
      findsNothing,
    );
    app.expectRow(alpha, [
      shared.releaseIndexer('Alpha Torrents'),
      shared.releaseTorrent,
      shared.releaseSize('2.3 GiB'),
      shared.releaseAge('4 d 4 h'),
      shared.releaseSeeders(30),
      shared.releaseLeechers(5),
    ]);

    // Sortable, by each field and in both directions.
    Future<void> expectOrder(
      String field,
      List<FakeRelease> order, {
      String? direction,
    }) async {
      await app.sortBy(field, direction: direction);
      expect(app.titles(), [
        for (final release in order) release.title,
      ], reason: '$field ${direction ?? ''}');
    }

    await expectOrder(shared.releaseSortSize, [alpha, mike, zulu]);
    await expectOrder(shared.releaseSortSize, [
      zulu,
      mike,
      alpha,
    ], direction: shared.releaseSortAscending);
    await expectOrder(shared.releaseSortTitle, [alpha, mike, zulu]);
    await expectOrder(shared.releaseSortIndexer, [mike, alpha, zulu]);
    await expectOrder(shared.releaseSortSeeders, [alpha, mike, zulu]);
    await expectOrder(shared.releaseSortAge, [zulu, mike, alpha]);
    await expectOrder(shared.releaseSortSeeders, [alpha, mike, zulu]);
    await expectOrder(shared.releaseSortSeeders, [
      mike,
      alpha,
      zulu,
    ], direction: shared.releaseSortAscending);
    await expectOrder(shared.releaseSortServer, [mike, zulu, alpha]);
    // Sorting is the app's: nothing more was asked of the server.
    expect(prowlarr.searches, hasLength(1));

    // Filters: only what the user chose is sent. A disabled indexer cannot be
    // searched, so it is not offered.
    await app.openFilters(words.filters);
    expect(find.text(words.filtersNoneChosen), findsOneWidget);
    expect(app.chip('Alpha Torrents'), findsOneWidget);
    expect(app.chip('Beta Usenet'), findsOneWidget);
    expect(app.chip('Gamma Disabled'), findsNothing);
    for (final name in FakeProwlarr.categories.values) {
      expect(app.chip(name), findsOneWidget);
    }
    await app.tap(app.chip('Movies/HD'));
    // Nothing is searched until the filters are closed.
    expect(prowlarr.searches, hasLength(1));
    await app.closeFilters(words);
    await app.waitFor(find.text(words.searchCount(2)));
    expectSearch(prowlarr, 2, term: 'sintel', categories: ['2040']);
    expect(app.titles(), [mike.title, alpha.title]);

    // An indexer alone, in place of the category.
    await app.openFilters(words.filtersOn(1));
    await app.tap(app.chip('Movies/HD'));
    await app.tap(app.chip('Beta Usenet'));
    await app.closeFilters(words);
    await app.waitFor(find.text(words.searchCount(1)));
    expectSearch(prowlarr, 3, term: 'sintel', indexers: ['2']);
    expect(app.titles(), [zulu.title]);

    // Both, and a category that holds both of an indexer's results.
    await app.openFilters(words.filtersOn(1));
    await app.tap(app.chip('Beta Usenet'));
    await app.tap(app.chip('Alpha Torrents'));
    await app.tap(app.chip('Movies'));
    await app.closeFilters(words);
    await app.waitFor(find.text(words.searchCount(2)));
    expectSearch(
      prowlarr,
      4,
      term: 'sintel',
      categories: ['2000'],
      indexers: ['1'],
    );
    expect(app.titles(), [mike.title, alpha.title]);

    // Closing the filters unchanged searches nothing.
    await app.openFilters(words.filtersOn(2));
    await app.closeFilters(words);
    expect(prowlarr.searches, hasLength(4));

    // Cleared, the filters are not sent.
    await app.openFilters(words.filtersOn(2));
    await app.tap(app.button(words.filtersClear));
    await app.closeFilters(words);
    await app.waitFor(find.text(words.searchCount(3)));
    expectSearch(prowlarr, 5, term: 'sintel');

    // A search by the keyboard's key, for another term.
    await app.enterInto(app.termField(words), 'big buck bunny & friends');
    await app.tester.testTextInput.receiveAction(TextInputAction.search);
    await app.settle();
    await app.waitUntil(
      () => prowlarr.searches.length == 6,
      reason: 'the search by the keyboard',
    );
    expectSearch(prowlarr, 6, term: 'big buck bunny & friends');
    await app.waitFor(find.text(words.searchCount(3)));

    // Scenario 2: a grab names the result by its guid and indexer alone, and
    // the server's acceptance is shown.
    expect(prowlarr.writes, isEmpty);
    await app.grab(alpha);
    await app.waitFor(find.text(words.grabAccepted('Prowlarr', alpha.title)));
    expectGrabs(prowlarr, [alpha]);
    // It is marked, and cannot be sent again.
    expect(
      find.descendant(
        of: app.row(alpha),
        matching: find.text(shared.releaseGrabSent),
      ),
      findsOneWidget,
    );
    expect(app.grabButton(alpha), findsNothing);

    // Its refusals are shown, in the app's words and not the server's, which
    // can quote an address that holds a key. Neither is sent again.
    await app.grab(zulu);
    await app.waitFor(
      find.text(words.grabFailed(zulu.title, words.grabIndexerFailed)),
    );
    expectGrabs(prowlarr, [alpha, zulu]);
    expect(find.textContaining('k3y'), findsNothing);
    expect(app.grabButton(zulu), findsOneWidget);
    await app.dismissSnackBar();

    await app.grab(mike);
    await app.waitFor(
      find.text(words.grabFailed(mike.title, words.grabNoClient)),
    );
    expectGrabs(prowlarr, [alpha, zulu, mike]);
    expect(find.textContaining('k3y'), findsNothing);
    expect(app.grabButton(mike), findsOneWidget);
    await app.dismissSnackBar();

    // Nothing was written but those three grabs, and the whole of the search
    // was reads.
    expect(prowlarr.writes, hasLength(3));
    expect(
      server.requests.where((request) => request.method != 'GET'),
      hasLength(3),
    );
  });

  appTest('shows the indexers and what they failed, read only', (app) async {
    final prowlarr = fakeProwlarr();
    final server = await app.serve(prowlarr.call);
    await app.addService(
      'Prowlarr',
      address: server.address,
      apiKey: key,
      version: FakeProwlarr.version,
    );
    await app.openIndexerSearch();
    await app.openTab(words.indexersTab);
    await app.waitFor(find.text('Gamma Disabled'));

    final context = app.tester.element(find.byType(Scaffold).last);

    // Scenario 3: each indexer with its status.
    expect(find.text(words.indexersNote), findsOneWidget);
    app.expectIndexer(
      'Alpha Torrents',
      [shared.releaseTorrent, words.indexerOn],
      not: [words.indexerOff, 'Paused', 'Last failure'],
    );
    // What failed: that it is paused and until when, and when it last failed.
    app.expectIndexer(
      'Beta Usenet',
      [
        shared.releaseUsenet,
        words.indexerOn,
        words.indexerPaused(
          formatDay(context, pausedUntil),
          formatTime(context, pausedUntil),
        ),
        words.indexerLastFailure(
          formatDay(context, failedAt),
          formatTime(context, failedAt),
        ),
      ],
      not: [words.indexerOff],
    );
    app.expectIndexer(
      'Gamma Disabled',
      [shared.releaseTorrent, words.indexerOff],
      not: [words.indexerOn, 'Paused', 'Last failure'],
    );

    // Read only: a change of the server is shown on a refresh, which only reads.
    final indexers = prowlarr.indexerReads;
    final statuses = prowlarr.statusReads;
    prowlarr.indexers.first.mostRecentFailure = failedLater;
    await app.tap(app.button(words.indexersRefresh));
    await app.waitFor(
      find.text(
        words.indexerLastFailure(
          formatDay(context, failedLater),
          formatTime(context, failedLater),
        ),
      ),
    );
    expect(prowlarr.indexerReads, indexers + 1);
    expect(prowlarr.statusReads, statuses + 1);
    app.expectIndexer(
      'Alpha Torrents',
      [
        words.indexerOn,
        words.indexerLastFailure(
          formatDay(context, failedLater),
          formatTime(context, failedLater),
        ),
      ],
      not: ['Paused'],
    );

    // The tab offers nothing to change an indexer by, and asked nothing.
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(prowlarr.writes, isEmpty);
    expect(prowlarr.searches, isEmpty);
    expect(
      server.requests.where((request) => request.method != 'GET'),
      isEmpty,
    );
  });
}

/// The search that Prowlarr was asked for, which is its [count]th: its whole
/// query, so that what was not chosen is seen not to be sent.
void expectSearch(
  FakeProwlarr prowlarr,
  int count, {
  required String term,
  List<String>? categories,
  List<String>? indexers,
}) {
  expect(prowlarr.searches, hasLength(count));
  expect(prowlarr.searches.last.keys.toSet(), {
    'query',
    'type',
    if (categories != null) 'categories',
    if (indexers != null) 'indexerIds',
  });
  final query = prowlarr.searches.last;
  expect(query['query'], [term]);
  expect(query['type'], ['search']);
  expect(query['categories']?.toSet(), categories?.toSet());
  expect(query['indexerIds']?.toSet(), indexers?.toSet());
}

/// That the changes Prowlarr was asked for are the grabs of [releases], in
/// order, each naming its guid and indexer and nothing else.
void expectGrabs(FakeProwlarr prowlarr, List<FakeRelease> releases) {
  expect(prowlarr.writes, hasLength(releases.length));
  for (final (index, release) in releases.indexed) {
    final write = prowlarr.writes[index];
    expect('${write.method} ${write.path}', 'POST search');
    expect(jsonDecode(write.body), {
      'guid': release.guid,
      'indexerId': release.indexerId,
    });
  }
}

extension on AppHarness {
  /// To the search of the service "Prowlarr", from More.
  Future<void> openIndexerSearch() async {
    await goTo(strings.navMore);
    await goTo(strings.navMore);
    await tap(find.widgetWithText(ListTile, strings.moreIndexerSearch));
    await tap(find.widgetWithText(ListTile, 'Prowlarr'));
  }

  Finder termField(ProwlarrLocalizations words) =>
      find.widgetWithText(TextField, words.searchTerm);

  /// The titles of the results, in the order shown.
  List<String> titles() => [
    for (final row in tester.widgetList<ReleaseRow>(find.byType(ReleaseRow)))
      row.release.title,
  ];

  /// The row of the result [release].
  Finder row(FakeRelease release) => find.byWidgetPredicate(
    (widget) => widget is ReleaseRow && widget.release.title == release.title,
  );

  /// That the row of [release] says each of [facts].
  void expectRow(FakeRelease release, List<String> facts) {
    expect(row(release), findsOneWidget);
    for (final fact in facts) {
      expect(
        find.descendant(of: row(release), matching: find.text(fact)),
        findsOneWidget,
        reason: '${release.title}: $fact',
      );
    }
  }

  /// The button that grabs [release], read out as it is.
  Finder grabButton(FakeRelease release) {
    final label = shared.releaseGrabOf(release.title);
    return find.byWidgetPredicate(
      (widget) => widget is Text && widget.semanticsLabel == label,
    );
  }

  /// Presses the button that grabs [release], once the results can be grabbed
  /// from: not while they are being replaced.
  Future<void> grab(FakeRelease release) async {
    final button = find.ancestor(
      of: grabButton(release),
      matching: find.byType(TextButton),
    );
    await waitUntil(
      () =>
          button.evaluate().isNotEmpty &&
          tester.widget<TextButton>(button).onPressed != null,
      reason: 'the grab of ${release.title} to be allowed',
    );
    await tap(grabButton(release));
  }

  /// Chooses [field] to sort the results by, and then [direction].
  Future<void> sortBy(String field, {String? direction}) async {
    final tooltip = find.byTooltip(shared.releaseSortTooltip);
    await tap(tooltip);
    await tap(menuItem(field));
    if (direction != null) {
      await tap(tooltip);
      await tap(menuItem(direction));
    }
  }

  /// The item of the menu that is open, which is tapped as a whole.
  Finder menuItem(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate(
      (widget) => widget is CheckedPopupMenuItem,
    ),
  );

  /// Opens the filters, the button of which is read out as [label].
  Future<void> openFilters(String label) async {
    await tap(find.byTooltip(label));
    await waitFor(find.byType(FilterChip));
  }

  Finder chip(String name) => find.widgetWithText(FilterChip, name);

  /// Closes the filters, after which the results are those of what was chosen.
  Future<void> closeFilters(ProwlarrLocalizations words) async {
    await tap(button(words.filtersDone));
    await waitUntilGone(find.byType(FilterChip));
  }

  /// Closes the message at the bottom, which a failure keeps until it is.
  Future<void> dismissSnackBar() async {
    final snackBar = find.byType(SnackBar);
    await tap(
      find.descendant(of: snackBar, matching: find.byIcon(Icons.close)),
    );
    await waitUntilGone(snackBar);
  }

  /// The row of the indexer [name], on the tab of the indexers.
  Finder indexerRow(String name) => find
      .ancestor(of: find.text(name), matching: find.byType(MergeSemantics))
      .first;

  /// That the row of the indexer [name] says each of [facts], and none of
  /// [not].
  void expectIndexer(
    String name,
    List<String> facts, {
    List<String> not = const [],
  }) {
    final row = indexerRow(name);
    for (final fact in facts) {
      expect(
        find.descendant(of: row, matching: find.text(fact)),
        findsOneWidget,
        reason: '$name: $fact',
      );
    }
    for (final fact in not) {
      expect(
        find.descendant(of: row, matching: find.textContaining(fact)),
        findsNothing,
        reason: '$name: not $fact',
      );
    }
  }
}
