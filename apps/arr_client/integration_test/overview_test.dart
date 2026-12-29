library;

import 'package:arr_client/features/calendar/calendar_range.dart';
import 'package:arr_client/features/home/services_strip.dart';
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

const helpPage = 'https://wiki.example.org/radarr/health#indexers';

final shared = lookupUiLocalizations(const Locale('en'));

void main() {
  appTest('shows the Tonight feed from every service, with the services at '
      'the bottom, and an unreachable server does not hide the others', (
    app,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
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
    await app.connect('radarr', attic, farServer, apiKey: key);
    await farServer.close();
    await app.restart();
    await app.goTo(strings.navHome);

    await app.show(find.text(strings.homeRailTonight));
    await app.show(find.text('Amber Anchor'));
    await app.show(find.text(strings.homeRailComingSoon));
    await app.waitFor(find.text('Harbor Lights'));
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

    await app.show(find.text(strings.homeRecentlyAdded));
    await app.waitFor(find.text(boxesToday));
    await app.waitFor(find.text(reelsToday));
    await app.waitFor(find.text(reelsYesterday));
    expect(radarr.lastQuery(radarrServer, 'history'), {
      'includeMovie': ['true'],
      'page': ['1'],
      'pageSize': ['50'],
      'sortKey': ['date'],
      'sortDirection': ['descending'],
      'eventType': ['3'],
    });

    for (final gone in [
      strings.homeActiveDownloads,
      strings.homeHealth,
      strings.homeDiskSpace,
      'Requests to approve',
      'Your requests',
      'Go to',
      'Overview',
      'Indexers are unavailable',
      'Anchor.Active',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }

    await app.show(find.text(strings.homeNotReachable(attic)));
    await app.showTop(find.text(strings.homeServicesHeading));
    Finder inStrip(String text) => find.descendant(
      of: find.byType(ServicesStrip),
      matching: find.text(text),
    );
    for (final name in [films, shows, 'Approvals', 'Mine', attic]) {
      await app.waitFor(inStrip(name));
    }
    await app.waitFor(inStrip(strings.tileNotReachable));

    await app.tap(inStrip(attic));
    await app.waitFor(
      find.descendant(of: find.byType(AppBar), matching: find.text(attic)),
    );
    await app.goTo(strings.navHome);
    await app.showTop(find.text(strings.homeServicesHeading));

    await app.show(app.button(strings.serviceHealthTitle));
    await app.tap(app.button(strings.serviceHealthTitle));
    await app.waitFor(find.text(strings.serviceHealthIntro));
    await app.waitFor(find.text('Indexers are unavailable'));
    await app.back();

    await app.showTop(find.text(strings.homeServicesHeading));
    await app.show(app.button(strings.manageServices));
    await app.tap(app.button(strings.manageServices));
    await app.waitFor(find.byTooltip(strings.manageProfiles));
    await app.goTo(strings.navHome);

    await app.show(find.text('Amber Anchor'));
    await app.tap(find.text('Amber Anchor').first);
    await app.reveal(find.text('An overview of Amber Anchor.'));
    await app.back();

    await farServer.reopen();
    await app.tap(find.byTooltip(strings.homeRefresh));
    await app.waitFor(find.text('Attic Premiere'));
    await app.waitFor(find.text('Attic Landing'));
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
    await app.waitFor(find.textContaining(words.time(airs)));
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
    await app.waitFor(find.byTooltip(strings.wantedMoreOptions));
    await app.showWantedAsList();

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

    await app.startSelectingWanted();
    await app.tap(find.text('Amber Anchor'));
    await app.tap(find.text('Cobalt Crane'));
    await app.waitFor(find.text(strings.wantedSelectedOf(2, 4)));
    await app.tap(app.lookForThese);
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

    await app.tap(app.lookForThese);
    await app.waitFor(find.text(strings.wantedSearchAllMissingTitle));
    await app.waitFor(find.textContaining(strings.wantedItemsOn(3, films)));
    await app.waitFor(find.textContaining(strings.wantedItemsOn(1, shows)));
    await app.tap(app.dialogButton(shared.cancel));
    await app.waitUntilGone(find.byType(AlertDialog));
    expect(radarr.activity.changes, hasLength(2));
    expect(sonarr.activity.changes, isEmpty);
    await app.tap(app.lookForThese);
    await app.waitFor(find.textContaining(strings.wantedItemsOn(3, films)));
    await app.confirmDialog(strings.wantedSearchConfirm(4));
    await app.waitUntil(
      () => radarr.activity.changes.length == 3,
      reason: 'the search for all movies',
    );
    expect(radarr.activity.changes.last.body, {
      'name': 'MoviesSearch',
      'movieIds': [1, 2, 3],
    });
    await app.waitUntil(
      () => sonarr.activity.changes.isNotEmpty,
      reason: 'the search for all episodes',
    );
    expect(sonarr.activity.changes.single.body, {
      'name': 'EpisodeSearch',
      'episodeIds': [7],
    });

    await app.tap(
      find.byTooltip(strings.wantedSearchItem('Harbor Lights S01E07')),
    );
    await app.waitUntil(
      () => sonarr.activity.changes.length == 2,
      reason: 'the search for one episode',
    );
    expect(sonarr.activity.changes.last.body, {
      'name': 'EpisodeSearch',
      'episodeIds': [7],
    });

    await app.openCountedTab(strings.wantedTabCutoff);
    await app.waitFor(find.text('Dune Drift'));
    expect(radarr.activity.changes, hasLength(3));
    expect(sonarr.activity.changes, hasLength(2));
  });
}

final class _Words {
  _Words(this.context);

  final BuildContext context;

  String day(DateTime date) => formatDay(context, date);

  String time(DateTime instant) => formatTime(context, instant);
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
    await tester.ensureVisible(finder.first);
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
}
