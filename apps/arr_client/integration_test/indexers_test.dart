library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/ui.dart';

import 'support/fake_prowlarr.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';

final shared = lookupUiLocalizations(const Locale('en'));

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

    expect(find.text(words.searchStart), findsOneWidget);
    await app.tap(find.byTooltip(words.searchSubmit));
    await app.enterInto(app.termField(words), '   ');
    await app.tap(find.byTooltip(words.searchSubmit));
    expect(prowlarr.searches, isEmpty);

    await app.enterInto(app.termField(words), '  sintel  ');
    await app.tap(find.byTooltip(words.searchSubmit));
    await app.waitFor(find.text(words.searchCount(3)));
    expectSearch(prowlarr, 1, term: 'sintel');
    expect(await app.titles(), [mike.title, zulu.title, alpha.title]);

    await app.expectRow(mike, [
      shared.releaseIndexer('Alpha Torrents'),
      shared.releaseTorrent,
      shared.releaseSize('1.4 GiB'),
      shared.releaseAge('2 d 0 h'),
      shared.releaseSeeders(10),
      shared.releaseLeechers(3),
    ]);
    await app.expectRow(zulu, [
      shared.releaseIndexer('Beta Usenet'),
      shared.releaseUsenet,
      shared.releaseSize('667.6 MiB'),
      shared.releaseAge('1 d 0 h'),
    ]);
    await app.showRow(zulu);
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
    await app.expectRow(alpha, [
      shared.releaseIndexer('Alpha Torrents'),
      shared.releaseTorrent,
      shared.releaseSize('2.3 GiB'),
      shared.releaseAge('4 d 4 h'),
      shared.releaseSeeders(30),
      shared.releaseLeechers(5),
    ]);

    Future<void> expectOrder(
      String field,
      List<FakeRelease> order, {
      String? direction,
    }) async {
      await app.sortBy(field, direction: direction);
      expect(await app.titles(), [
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
    expect(prowlarr.searches, hasLength(1));

    await app.openFilters(words.filters);
    expect(find.text(words.filtersNoneChosen), findsOneWidget);
    expect(app.chip('Alpha Torrents'), findsOneWidget);
    expect(app.chip('Beta Usenet'), findsOneWidget);
    expect(app.chip('Gamma Disabled'), findsNothing);
    for (final name in FakeProwlarr.categories.values) {
      expect(app.chip(name), findsOneWidget);
    }
    await app.tap(app.chip('Movies/HD'));
    expect(prowlarr.searches, hasLength(1));
    await app.closeFilters(words);
    expect(prowlarr.searches, hasLength(1));
    await app.tap(app.button(words.searchAgain));
    await app.waitFor(find.text(words.searchCount(2)));
    expectSearch(prowlarr, 2, term: 'sintel', categories: ['2040']);
    expect(await app.titles(), [mike.title, alpha.title]);

    await app.openFilters(words.filtersOn(1));
    await app.tap(app.chip('Movies/HD'));
    await app.tap(app.chip('Beta Usenet'));
    await app.closeFilters(words);
    expect(prowlarr.searches, hasLength(2));
    await app.tap(app.button(words.searchAgain));
    await app.waitFor(find.text(words.searchCount(1)));
    expectSearch(prowlarr, 3, term: 'sintel', indexers: ['2']);
    expect(await app.titles(), [zulu.title]);

    await app.openFilters(words.filtersOn(1));
    await app.tap(app.chip('Beta Usenet'));
    await app.tap(app.chip('Alpha Torrents'));
    await app.tap(app.chip('Movies'));
    await app.closeFilters(words);
    expect(prowlarr.searches, hasLength(3));
    await app.tap(app.button(words.searchAgain));
    await app.waitFor(find.text(words.searchCount(2)));
    expectSearch(
      prowlarr,
      4,
      term: 'sintel',
      categories: ['2000'],
      indexers: ['1'],
    );
    expect(await app.titles(), [mike.title, alpha.title]);

    await app.openFilters(words.filtersOn(2));
    await app.closeFilters(words);
    expect(prowlarr.searches, hasLength(4));

    await app.openFilters(words.filtersOn(2));
    await app.tap(app.button(words.filtersClear));
    await app.closeFilters(words);
    expect(prowlarr.searches, hasLength(4));
    await app.tap(app.button(words.searchAgain));
    await app.waitFor(find.text(words.searchCount(3)));
    expectSearch(prowlarr, 5, term: 'sintel');

    await app.enterInto(app.termField(words), 'big buck bunny & friends');
    await app.tester.testTextInput.receiveAction(TextInputAction.search);
    await app.settle();
    await app.waitUntil(
      () => prowlarr.searches.length == 6,
      reason: 'the search by the keyboard',
    );
    expectSearch(prowlarr, 6, term: 'big buck bunny & friends');
    await app.waitFor(find.text(words.searchCount(3)));

    expect(prowlarr.writes, isEmpty);
    await app.grab(alpha, words);
    await app.waitFor(find.text(words.grabAccepted('Prowlarr', alpha.title)));
    expectGrabs(prowlarr, [alpha]);
    await app.showRow(alpha);
    expect(
      find.descendant(
        of: app.row(alpha),
        matching: find.text(shared.releaseGrabSent),
      ),
      findsOneWidget,
    );
    await app.showRow(alpha);
    expect(app.grabButton(alpha), findsNothing);

    await app.grab(zulu, words);
    await app.waitFor(find.textContaining('Prowlarr refused the grab'));
    expectGrabs(prowlarr, [alpha, zulu]);
    expect(find.textContaining('k3y'), findsNothing);
    await app.showRow(zulu);
    expect(app.grabButton(zulu), findsOneWidget);
    await app.dismissSnackBar();

    await app.grab(mike, words);
    await app.waitFor(
      find.text(words.grabFailed(mike.title, words.grabHandoffFailed)),
    );
    expectGrabs(prowlarr, [alpha, zulu, mike]);
    expect(find.textContaining('k3y'), findsNothing);
    await app.showRow(mike);
    expect(app.grabButton(mike), findsOneWidget);
    await app.dismissSnackBar();

    expect(prowlarr.writes, hasLength(3));
    expect(
      server.requests.where((request) => request.method != 'GET'),
      hasLength(3),
    );
  });

  appTest('keeps the indexers when only the status cannot be read', (
    app,
  ) async {
    final prowlarr = fakeProwlarr()..statusFails = true;
    final server = await app.serve(prowlarr.call);
    await app.addService(
      'Prowlarr',
      address: server.address,
      apiKey: key,
      version: FakeProwlarr.version,
    );
    await app.openIndexerSearch();
    await app.openTab(words.indexersTab);
    await app.waitFor(find.text('Alpha Torrents'));

    expect(find.text(words.indexersStatusUnread), findsOneWidget);
    expect(find.text('Alpha Torrents'), findsOneWidget);

    prowlarr.statusFails = false;
    final statuses = prowlarr.statusReads;
    await app.tap(app.button(words.indexersStatusRetry));
    await app.waitFor(find.text(words.indexersSummaryPaused(1)));

    expect(prowlarr.statusReads, statuses + 1);
    expect(find.text(words.indexersStatusUnread), findsNothing);
    expect(prowlarr.writes, isEmpty);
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
    await app.waitFor(find.text('Alpha Torrents'));

    final context = app.tester.element(find.byType(Scaffold).last);

    expect(find.text(words.indexersNote), findsOneWidget);
    await app.expectIndexer(
      'Alpha Torrents',
      [shared.releaseTorrent, words.indexerOn],
      not: [words.indexerOff, 'Paused', 'Last failure'],
    );
    await app.expectIndexer(
      'Beta Usenet',
      [
        shared.releaseUsenet,
        words.indexerPaused(
          formatDay(context, pausedUntil),
          formatTime(context, pausedUntil),
        ),
        words.indexerLastFailure(
          formatDay(context, failedAt),
          formatTime(context, failedAt),
        ),
      ],
      not: [words.indexerOff, words.indexerOn],
    );
    await app.expectIndexer(
      'Gamma Disabled',
      [shared.releaseTorrent, words.indexerOff],
      not: [words.indexerOn, 'Paused', 'Last failure'],
    );

    final indexers = prowlarr.indexerReads;
    final statuses = prowlarr.statusReads;
    prowlarr.indexers.first.mostRecentFailure = failedLater;
    await app.findIndexer('Alpha');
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
    await app.expectIndexer(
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
    'limit',
    if (categories != null) 'categories',
    if (indexers != null) 'indexerIds',
  });
  final query = prowlarr.searches.last;
  expect(query['query'], [term]);
  expect(query['type'], ['search']);
  expect(query['limit'], ['100']);
  expect(query['categories']?.toSet(), categories?.toSet());
  expect(query['indexerIds']?.toSet(), indexers?.toSet());
}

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
  Future<void> openIndexerSearch() async {
    await goTo(strings.navMore);
    await goTo(strings.navMore);
    await tap(find.widgetWithText(ListTile, strings.moreIndexerSearch));
    await tap(find.widgetWithText(ListTile, 'Prowlarr'));
  }

  Finder termField(ProwlarrLocalizations words) =>
      find.widgetWithText(TextField, words.searchTerm);

  ScrollPosition? get _results {
    final rows = find.byType(ReleaseRow).evaluate();
    return rows.isEmpty ? null : Scrollable.of(rows.first).position;
  }

  Future<List<String>> titles() async {
    final position = _results;
    if (position == null) return [];
    position.jumpTo(0);
    await tester.pump();
    final seen = <String>[];
    while (true) {
      for (final row in tester.widgetList<ReleaseRow>(
        find.byType(ReleaseRow),
      )) {
        if (!seen.contains(row.release.title)) seen.add(row.release.title);
      }
      if (position.pixels >= position.maxScrollExtent) break;
      position.jumpTo(
        math.min(position.pixels + 200, position.maxScrollExtent),
      );
      await tester.pump();
    }
    position.jumpTo(0);
    await tester.pump();
    return seen;
  }

  Future<void> showRow(FakeRelease release) async {
    final position = _results;
    if (position == null) return;
    position.jumpTo(0);
    await tester.pump();
    while (row(release).evaluate().isEmpty &&
        position.pixels < position.maxScrollExtent) {
      position.jumpTo(
        math.min(position.pixels + 200, position.maxScrollExtent),
      );
      await tester.pump();
    }
    await settle();
  }

  Finder row(FakeRelease release) => find.byWidgetPredicate(
    (widget) => widget is ReleaseRow && widget.release.title == release.title,
  );

  Future<void> expectRow(FakeRelease release, List<String> facts) async {
    await showRow(release);
    expect(row(release), findsOneWidget);
    for (final fact in facts) {
      expect(
        find.descendant(of: row(release), matching: find.text(fact)),
        findsOneWidget,
        reason: '${release.title}: $fact',
      );
    }
  }

  Finder grabButton(FakeRelease release) {
    final label = shared.releaseGrabOf(release.title);
    return find.byWidgetPredicate(
      (widget) => widget is Text && widget.semanticsLabel == label,
    );
  }

  Future<void> grab(FakeRelease release, ProwlarrLocalizations words) async {
    await showRow(release);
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
    await waitFor(find.text(words.grabTitle));
    await tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, words.grabButton),
      ),
    );
  }

  Future<void> sortBy(String field, {String? direction}) async {
    final tooltip = find.byTooltip(shared.releaseSortTooltip);
    await tap(tooltip);
    await tap(menuItem(field));
    if (direction != null) {
      await tap(tooltip);
      await tap(menuItem(direction));
    }
  }

  Finder menuItem(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate(
      (widget) => widget is CheckedPopupMenuItem,
    ),
  );

  Future<void> openFilters(String label) async {
    await tap(find.byTooltip(label));
    await waitFor(find.byType(FilterChip));
  }

  Finder chip(String name) => find.widgetWithText(FilterChip, name);

  Future<void> closeFilters(ProwlarrLocalizations words) async {
    await tap(button(words.filtersDone));
    await waitUntilGone(find.byType(FilterChip));
  }

  Future<void> dismissSnackBar() async {
    final snackBar = find.byType(SnackBar);
    await tap(
      find.descendant(of: snackBar, matching: find.byIcon(Icons.close)),
    );
    await waitUntilGone(snackBar);
  }

  Future<void> findIndexer(String name) =>
      enterInto(find.byType(TextField), name);

  Finder indexerRow(String name) => find
      .ancestor(of: find.text(name), matching: find.byType(StateAccent))
      .first;

  Future<void> expectIndexer(
    String name,
    List<String> facts, {
    List<String> not = const [],
  }) async {
    await findIndexer(name);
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
