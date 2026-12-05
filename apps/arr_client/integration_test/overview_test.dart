library;

import 'package:arr_client/features/calendar/calendar_range.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'support/fake_overview.dart';
import 'support/fake_seerr.dart';
import 'support/fake_server.dart';
import 'support/flows.dart';
import 'support/harness.dart';

const key = 'zq-key-0123456789';

const films = 'Reels';
const shows = 'Box sets';
const attic = 'Attic';

const reelsToday = 'Anchor Landing';
const reelsYesterday = 'Badger Landing';
const boxesToday = 'Orchard Landing - S01E01 - Pilot';
const boxesYesterday = 'Orchard Landing - S01E02 - Pilot';

const helpPage = 'https://wiki.example.org/radarr/health#indexers';

final shared = lookupUiLocalizations(const Locale('en'));

void main() {
  appTest('shows every section of Home, and an unreachable server does not '
      'hide the others', (app) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final imported = DateTime(now.year, now.month, now.day, 12);
    final radarr = FakeOverview.movies(apiKey: key)
      ..release(1, 'Amber Anchor', day: today)
      ..release(
        3,
        'Distant Dune',
        day: DateTime(now.year, now.month, now.day + 40),
      )
      ..imported(1, 'Anchor Landing', imported)
      ..imported(
        2,
        'Badger Landing',
        DateTime(now.year, now.month, now.day - 1, 12),
        itemId: 2,
      )
      ..problem('warning', 'Indexers are unavailable', help: helpPage)
      ..disk('/fake/movies', free: 50000000000, total: 200000000000);
    radarr.activity.download(1, 'Anchor.Active');
    final sonarr = FakeOverview.series(apiKey: key)
      ..release(
        2,
        'Second Light',
        airs: DateTime(now.year, now.month, now.day + 2, 12, 30),
      )
      ..imported(
        1,
        'Orchard Landing',
        imported.add(const Duration(minutes: 30)),
      )
      ..imported(
        2,
        'Orchard Landing',
        DateTime(now.year, now.month, now.day - 1, 12, 30),
        itemId: 2,
      )
      ..problem('error', 'No download client is available')
      ..disk('/fake/shows', free: 100000000000, total: 400000000000);
    sonarr.activity.download(1, 'Harbor.Active');
    final far = FakeOverview.movies(apiKey: key)
      ..release(
        5,
        'Attic Premiere',
        day: DateTime(now.year, now.month, now.day + 1),
      )
      ..imported(1, 'Attic Landing', imported.add(const Duration(minutes: 10)))
      ..problem('notice', 'The attic fan is slow')
      ..disk('/fake/attic', free: 10000000000, total: 20000000000);
    far.activity.download(1, 'Attic.Active');
    final farServer = await app.serve(far.call);
    final approvals = FakeSeerr(
      apiKey: key,
      titles: [FakeTitle(11, 'Amber Comet')],
    );
    approvals.seed(approvals.titles.single, FakeSeerr.member);
    final mine = FakeSeerr(
      apiKey: key,
      titles: [FakeTitle(15, 'Dune Lantern')],
    );
    mine.seed(mine.titles.single, FakeSeerr.member);

    final mineServer = await app.serve(mine.call);
    await app.addMember(mineServer, 'Mine');
    await app.connect(
      'seerr',
      'Approvals',
      await app.serve(approvals.call),
      apiKey: key,
    );
    final radarrServer = await app.serve(radarr.call);
    await app.connect('radarr', films, radarrServer, apiKey: key);
    final sonarrServer = await app.serve(sonarr.call);
    await app.connect('sonarr', shows, sonarrServer, apiKey: key);
    final atticId = await app.connect('radarr', attic, farServer, apiKey: key);
    await farServer.close();
    await app.restart();
    await app.goToOverview();
    final words = app.words;

    final airs = DateTime(now.year, now.month, now.day + 2, 12, 30);
    await app.show(find.text(strings.homeUpcoming));
    await app.show(find.text('Amber Anchor'));
    await app.waitFor(find.text('${strings.calendarInCinemas} · $films'));
    await app.show(find.text(words.day(airs)));
    await app.waitFor(find.text('Harbor Lights - S01E02 - Second Light'));
    await app.waitFor(
      find.textContaining('${words.time(airs)} · ${strings.calendarAirs}'),
    );
    expect(find.text('Distant Dune'), findsNothing);
    final window = (
      start: today.subtract(const Duration(days: 1)).toUtc().toIso8601String(),
      end: DateTime(
        now.year,
        now.month,
        now.day + 30,
      ).add(const Duration(days: 1)).toUtc().toIso8601String(),
    );
    expect(radarr.lastQuery(radarrServer, 'calendar'), {
      'start': [window.start],
      'end': [window.end],
    });
    expect(sonarr.lastQuery(sonarrServer, 'calendar'), {
      'includeSeries': ['true'],
      'includeEpisodeImages': ['true'],
      'includeEpisodeFile': ['true'],
      'start': [window.start],
      'end': [window.end],
    });

    final downloaded = strings.calendarDownloadedToday;
    await app.showTop(find.text(downloaded));
    await app.waitFor(app.inSection(downloaded, find.text(boxesToday)));
    await app.waitFor(app.inSection(downloaded, find.text(reelsToday)));
    expect(
      app.tester
          .getTopLeft(app.inSection(downloaded, find.text(boxesToday)))
          .dy,
      lessThan(
        app.tester
            .getTopLeft(app.inSection(downloaded, find.text(reelsToday)))
            .dy,
      ),
      reason: 'the newer import above the older',
    );
    await app.waitFor(
      app.inSection(
        downloaded,
        find.text('${words.time(imported)} · Bluray-1080p · $films'),
      ),
    );
    expect(app.inSection(downloaded, find.text(reelsYesterday)), findsNothing);
    expect(radarr.lastQuery(radarrServer, 'history/since'), {
      'includeMovie': ['true'],
      'date': [
        today.subtract(const Duration(seconds: 1)).toUtc().toIso8601String(),
      ],
      'eventType': ['3'],
    });
    expect(radarr.lastQuery(radarrServer, 'history'), {
      'includeMovie': ['true'],
      'page': ['1'],
      'pageSize': ['50'],
      'sortKey': ['date'],
      'sortDirection': ['descending'],
      'eventType': ['3'],
    });

    final added = strings.homeRecentlyAdded;
    await app.showTop(find.text(added));
    await app.waitFor(app.inSection(added, find.text(reelsYesterday)));
    await app.waitFor(app.inSection(added, find.text(reelsToday)));
    await app.waitFor(
      find.text(strings.homeYesterdayDate(words.day(yesterday))),
    );

    await app.show(find.text(strings.homeActiveDownloads));
    for (final (title, service) in [
      ('Anchor.Active', films),
      ('Harbor.Active', shows),
    ]) {
      await app.show(find.text(title));
      await app.waitFor(
        find.descendant(
          of: find.widgetWithText(ListTile, title),
          matching: find.textContaining(service),
        ),
      );
    }

    await app.showTop(find.text(strings.homeHealth));
    await app.waitFor(find.text('Indexers are unavailable'));
    await app.waitFor(find.text('No download client is available'));
    expect(
      app.tester.getTopLeft(find.text('No download client is available')).dy,
      lessThan(app.tester.getTopLeft(find.text('Indexers are unavailable')).dy),
      reason: 'the error above the warning',
    );
    await app.waitFor(find.text('${strings.homeHealthError} · $shows'));
    await app.waitFor(find.text('${strings.homeHealthWarning} · $films'));
    expect(
      find.byTooltip(strings.homeHealthHelp('Indexers are unavailable')),
      findsOneWidget,
    );
    expect(
      find.byTooltip(strings.homeHealthHelp('No download client is available')),
      findsNothing,
    );

    await app.show(find.text(strings.homeDiskSpace));
    await app.show(find.text('/fake/movies'));
    await app.waitFor(find.text(words.disk(50000000000, 200000000000)));
    await app.show(find.text('/fake/shows'));
    await app.waitFor(find.text(words.disk(100000000000, 400000000000)));

    await app.show(find.text(strings.homePendingRequests));
    await app.show(find.widgetWithText(ListTile, 'Amber Comet'));
    await app.waitFor(find.textContaining(strings.homeRequestedBy('Member')));
    await app.show(find.text(strings.homeOwnRequests));
    await app.show(find.widgetWithText(ListTile, 'Dune Lantern'));
    await app.waitFor(find.textContaining(strings.homeRequestPending));

    final sections = [
      (strings.homeUpcoming, find.text('Attic Premiere')),
      (strings.calendarDownloadedToday, find.text('Attic Landing')),
      (strings.homeRecentlyAdded, find.text('Attic Landing')),
      (strings.homeActiveDownloads, find.text('Attic.Active')),
      (strings.homeHealth, find.text('The attic fan is slow')),
      (strings.homeDiskSpace, find.text('/fake/attic')),
    ];
    for (final (heading, _) in sections) {
      await app.showTop(find.text(heading));
      await app.waitFor(app.noticeIn(heading, atticId));
      await app.waitFor(
        app.inSection(heading, find.text(shared.failureUnreachable)),
      );
    }
    expect(find.text('The attic fan is slow'), findsNothing);

    final services = strings.moreServices;
    await app.showTop(app.sectionHeading(services));
    for (final (name, status) in [
      (films, strings.testPassed('Radarr', '5.20.0.1000')),
      (shows, strings.testPassed('Sonarr', '4.0.9.2000')),
      ('Approvals', strings.testPassed('Seerr', FakeSeerr.version)),
      ('Mine', strings.testPassed('Seerr', FakeSeerr.version)),
      (attic, strings.testUnreachableTitle),
    ]) {
      await app.waitFor(
        find.descendant(
          of: app.inSection(services, find.widgetWithText(ListTile, name)),
          matching: find.text(status),
        ),
      );
    }
    await app.tap(
      app.inSection(services, find.widgetWithText(ListTile, attic)),
    );
    await app.waitFor(find.byKey(const ValueKey('address')));
    expect(
      app.tester
          .widget<EditableText>(
            find.descendant(
              of: find.byKey(const ValueKey('address')),
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      farServer.address,
    );
    await app.back();
    await app.showTop(app.sectionHeading(services));
    await app.tap(app.button(strings.manageServices));
    await app.waitFor(find.byTooltip(strings.manageProfiles));
    await app.goToOverview();

    await app.showTop(find.text(downloaded));
    await app.tap(app.inSection(downloaded, find.text(reelsToday)));
    await app.waitFor(find.text('An overview of Amber Anchor.'));
    await app.back();
    await app.show(find.text('Amber Anchor'));
    await app.tap(find.text('Amber Anchor'));
    await app.waitFor(find.text('An overview of Amber Anchor.'));
    await app.back();

    await farServer.reopen();
    for (final (index, (heading, arrives)) in sections.indexed) {
      await app.showTop(find.text(heading));
      final notice = app.noticeIn(heading, atticId);
      final retry = find.descendant(
        of: notice,
        matching: app.button(shared.retry),
      );
      if (heading == strings.homeActiveDownloads) {
        await app.tapIfPresent(retry);
      } else {
        await app.tap(retry);
      }
      await app.waitUntilGone(notice);
      await app.waitFor(app.inSection(heading, arrives));
      expect(
        app.inSection(heading, find.text(shared.failureUnreachable)),
        findsNothing,
      );
      if (index < sections.length - 1) {
        final (next, _) = sections[index + 1];
        if (next == strings.homeActiveDownloads) continue;
        await app.showTop(find.text(next));
        expect(app.noticeIn(next, atticId), findsOneWidget);
      }
    }

    final areas = strings.homeAreas;
    await app.showTop(find.text(areas));
    for (final area in [strings.navLibrary, strings.navDiscover]) {
      await app.waitFor(
        app.inSection(areas, find.widgetWithText(ListTile, area)),
      );
    }
    await app.tap(
      app.inSection(areas, find.widgetWithText(ListTile, strings.navActivity)),
    );
    await app.waitFor(find.text('Anchor.Active'));
    expect(find.text(areas), findsNothing);
  });

  appTest('merges the calendar of the services, filters it by service and '
      'lists the downloads of each day', (app) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final later = DateTime(now.year, now.month, now.day + 3);
    final noon = DateTime(now.year, now.month, now.day, 12);
    final airs = DateTime(now.year, now.month, now.day + 2, 12, 30);
    final radarr = FakeOverview.movies(apiKey: key)
      ..release(1, 'Amber Anchor', day: today)
      ..release(2, 'Brisk Badger', day: later)
      ..imported(1, 'Anchor Landing', noon)
      ..imported(
        2,
        'Badger Landing',
        DateTime(now.year, now.month, now.day - 1, 12),
        itemId: 2,
      );
    final sonarr = FakeOverview.series(apiKey: key)
      ..release(2, 'Second Light', airs: airs)
      ..imported(1, 'Orchard Landing', noon.add(const Duration(minutes: 30)));
    final radarrServer = await app.serve(radarr.call);
    await app.connect('radarr', films, radarrServer, apiKey: key);
    await app.connect(
      'sonarr',
      shows,
      await app.serve(sonarr.call),
      apiKey: key,
    );
    await app.openCalendar();
    final words = app.words;
    final episode = find.text('Harbor Lights - S01E02 - Second Light');

    await app.waitFor(find.text(strings.calendarTodayDate(words.day(today))));
    await app.waitFor(find.text('Amber Anchor'));
    await app.waitFor(find.text(words.day(airs)));
    await app.waitFor(episode);
    await app.waitFor(find.text(words.day(later)));
    await app.waitFor(find.text('Brisk Badger'));
    await app.waitFor(
      find.textContaining('${words.time(airs)} · ${strings.calendarAirs}'),
    );
    expect(
      app.tester.getTopLeft(find.text('Amber Anchor')).dy,
      lessThan(app.tester.getTopLeft(episode).dy),
    );
    expect(
      app.tester.getTopLeft(episode).dy,
      lessThan(app.tester.getTopLeft(find.text('Brisk Badger')).dy),
    );

    await app.tap(find.widgetWithText(FilterChip, shows));
    await app.waitUntilGone(episode);
    expect(find.text('Amber Anchor'), findsOneWidget);
    await app.tap(find.widgetWithText(FilterChip, shows));
    await app.waitFor(episode);

    await app.openTab(strings.calendarTabMonth);
    await app.waitFor(
      find.text(
        MaterialLocalizations.of(
          app.tester.element(find.byType(Scaffold).first),
        ).formatMonthYear(DateTime(today.year, today.month)),
      ),
    );
    await app.waitFor(find.text(words.day(today)));
    await app.waitFor(find.text('Amber Anchor'));
    final grid = monthGridRange(
      DateTime(today.year, today.month),
      MaterialLocalizations.of(app.tester.element(find.byType(Scaffold).first))
          .firstDayOfWeekIndex,
    );
    expect(
      radarrServer.requests.any(
        (request) =>
            request.path == '/api/v3/calendar' &&
            request.query['start']!.single ==
                grid.from
                    .subtract(const Duration(days: 1))
                    .toUtc()
                    .toIso8601String() &&
            request.query['end']!.single ==
                grid.to.add(const Duration(days: 1)).toUtc().toIso8601String(),
      ),
      isTrue,
      reason: 'the month asked for, a day wider on each side',
    );
    await app.tap(find.widgetWithText(FilterChip, films));
    await app.waitUntilGone(find.text('Amber Anchor'));
    await app.tap(find.widgetWithText(FilterChip, films));
    await app.waitFor(find.text('Amber Anchor'));

    await app.openTab(strings.calendarTabDownloaded);
    await app.waitFor(find.text(strings.calendarDownloadedToday));
    await app.waitFor(find.text(reelsToday));
    await app.waitFor(find.text(boxesToday));
    expect(
      app.tester.getTopLeft(find.text(boxesToday)).dy,
      lessThan(app.tester.getTopLeft(find.text(reelsToday)).dy),
    );
    await app.waitFor(find.textContaining('Bluray-1080p · $films'));
    expect(
      app.tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right),
          )
          .onPressed,
      isNull,
      reason: 'no day after today',
    );
    await app.tap(find.byTooltip(strings.calendarPreviousDay));
    await app.waitFor(find.text(strings.calendarDownloadedYesterday));
    await app.waitFor(find.text(reelsYesterday));
    expect(
      radarrServer.requests.any(
        (request) =>
            request.path == '/api/v3/history/since' &&
            request.query['date']!.single ==
                DateTime(today.year, today.month, today.day - 1)
                    .subtract(const Duration(seconds: 1))
                    .toUtc()
                    .toIso8601String(),
      ),
      isTrue,
      reason: 'the imports since the end of the day before',
    );
    expect(find.text(reelsToday), findsNothing);
    expect(find.text(boxesToday), findsNothing);
    await app.tap(find.byTooltip(strings.calendarNextDay));
    await app.waitFor(find.text(reelsToday));
    expect(find.text(reelsYesterday), findsNothing);
  });

  appTest('lists what is missing or below its cutoff and searches for one '
      'item, several or all', (app) async {
    final radarr = FakeOverview.movies(apiKey: key);
    for (final (id, title) in [
      (1, 'Amber Anchor'),
      (2, 'Brisk Badger'),
      (3, 'Cobalt Crane'),
    ]) {
      radarr.want(radarr.missing, id, title);
    }
    radarr.want(radarr.cutoff, 4, 'Dune Drift');
    final sonarr = FakeOverview.series(apiKey: key);
    sonarr.want(sonarr.missing, 7, 'Harbor Lights');
    await app.connect(
      'radarr',
      films,
      await app.serve(radarr.call),
      apiKey: key,
    );
    await app.connect(
      'sonarr',
      shows,
      await app.serve(sonarr.call),
      apiKey: key,
    );
    await app.goTo(strings.navMore);
    await app.tap(find.widgetWithText(ListTile, strings.moreWanted));

    for (final title in ['Amber Anchor', 'Brisk Badger', 'Cobalt Crane']) {
      await app.waitFor(find.text(title));
    }
    await app.waitFor(find.text('Harbor Lights'));
    await app.waitFor(find.textContaining('S01E07'));
    expect(find.text('Dune Drift'), findsNothing);

    await app.tap(find.byTooltip(strings.wantedSearchItem('Brisk Badger')));
    await app.waitUntil(
      () => radarr.activity.changes.isNotEmpty,
      reason: 'the search for one movie',
    );
    expect(radarr.activity.changes.single.line, 'POST command');
    expect(radarr.activity.changes.single.body, {
      'name': 'MoviesSearch',
      'movieIds': [2],
    });
    await app.waitFor(
      find.textContaining(
        strings.wantedSearchAcceptedOne(films, 'Brisk Badger'),
      ),
    );

    await app.tap(app.button(strings.wantedSelect));
    await app.tap(find.text('Amber Anchor'));
    await app.tap(find.text('Cobalt Crane'));
    await app.waitFor(find.text(strings.wantedSelectedCount(2)));
    await app.tap(app.button(strings.wantedSearchSelected));
    await app.waitFor(find.text(strings.wantedSearchSelectedTitle(2)));
    await app.waitFor(find.text(strings.wantedItemsOn(2, films)));
    await app.confirmDialog(strings.wantedSearchConfirm(2));
    await app.waitUntil(
      () => radarr.activity.changes.length == 2,
      reason: 'the search for two movies',
    );
    expect(radarr.activity.changes.last.body, {
      'name': 'MoviesSearch',
      'movieIds': [1, 3],
    });

    final all = find.widgetWithText(OutlinedButton, strings.wantedSearchAll);
    await app.tap(all.first);
    await app.waitFor(find.text(strings.wantedSearchAllMissingTitle));
    await app.waitFor(find.text(strings.wantedItemsOn(3, films)));
    await app.tap(app.dialogButton(shared.cancel));
    await app.waitUntilGone(find.byType(AlertDialog));
    expect(radarr.activity.changes, hasLength(2));
    await app.tap(all.first);
    await app.waitFor(find.text(strings.wantedItemsOn(3, films)));
    await app.confirmDialog(strings.wantedSearchConfirm(3));
    await app.waitUntil(
      () => radarr.activity.changes.length == 3,
      reason: 'the search for all movies',
    );
    expect(radarr.activity.changes.last.body, {
      'name': 'MoviesSearch',
      'movieIds': [1, 2, 3],
    });

    await app.tap(
      find.byTooltip(strings.wantedSearchItem('Harbor Lights S01E07')),
    );
    await app.waitUntil(
      () => sonarr.activity.changes.isNotEmpty,
      reason: 'the search for one episode',
    );
    expect(sonarr.activity.changes.single.body, {
      'name': 'EpisodeSearch',
      'episodeIds': [7],
    });

    await app.openTab(strings.wantedTabCutoff);
    await app.waitFor(find.text('Dune Drift'));
    expect(radarr.activity.changes, hasLength(3));
    expect(sonarr.activity.changes, hasLength(1));
  });
}

final class _Words {
  _Words(this.context);

  final BuildContext context;

  String day(DateTime date) => formatDay(context, date);

  String time(DateTime instant) => formatTime(context, instant);

  String disk(int free, int total) => strings.homeDiskFreeOf(
    formatBytes(context, free),
    formatBytes(context, total),
  );
}

extension on AppHarness {
  _Words get words => _Words(tester.element(find.byType(Scaffold).first));

  Future<void> addMember(FakeServer server, String name) async {
    await openAddForm('Seerr');
    await fillForm(address: server.address, name: name);
    await enter('username', FakeSeerr.email);
    await enter('password', FakeSeerr.password);
    await testConnection(strings.testPassed('Seerr', FakeSeerr.version));
    await closeForm(strings.formAdd);
  }

  Future<void> openCalendar() async {
    await goTo(strings.navMore);
    await tap(find.widgetWithText(ListTile, strings.moreCalendar));
  }

  Finder dialogButton(String label) =>
      find.descendant(of: find.byType(AlertDialog), matching: button(label));

  Future<void> confirmDialog(String label) async {
    await tap(dialogButton(label));
    await waitUntilGone(find.byType(AlertDialog));
  }

  Future<void> show(Finder finder) async {
    final vertical = find
        .byElementPredicate(
          (element) => switch (element.widget) {
            Scrollable(axisDirection: AxisDirection.down) =>
              element.findAncestorWidgetOfExactType<SnackBar>() == null,
            _ => false,
          },
        )
        .hitTestable();
    final end = DateTime.now().add(const Duration(seconds: 30));
    while (true) {
      await waitFor(vertical);
      final position = tester.state<ScrollableState>(vertical.last).position
        ..jumpTo(0);
      await settle();
      while (finder.evaluate().isEmpty &&
          position.pixels < position.maxScrollExtent) {
        position.jumpTo(
          (position.pixels + 250).clamp(0, position.maxScrollExtent),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (finder.evaluate().isNotEmpty) break;
      if (DateTime.now().isAfter(end)) await waitFor(finder);
    }
    await tester.ensureVisible(finder);
    await settle();
  }

  Future<void> showTop(Finder finder) async {
    await show(finder);
    await Scrollable.ensureVisible(
      tester.element(finder.first),
      alignment: 0.02,
    );
    await settle();
  }

  Finder sectionHeading(String heading) => find.descendant(
    of: find.byType(CustomScrollView),
    matching: find.text(heading),
  );

  Finder inSection(String heading, Finder finder) => find.descendant(
    of: find.ancestor(
      of: find.text(heading),
      matching: find.byType(SliverToBoxAdapter),
    ),
    matching: finder,
    skipOffstage: false,
  );

  Finder noticeIn(String heading, String instanceId) =>
      inSection(heading, find.byKey(ValueKey(instanceId)));
}
