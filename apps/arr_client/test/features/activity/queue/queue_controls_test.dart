library;

import 'dart:async';

import 'package:arr_client/features/activity/queue/queue_view_controller.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/support.dart';
import '../../../text_fits.dart';
import 'support.dart';

ItemRef _series(int id) =>
    ItemRef(instanceId: 'shows', kind: MediaKind.series, remoteId: id);

QueueDetails _details({
  String? series,
  String? indexer,
  DateTime? added,
  DateTime? due,
  List<String> languages = const [],
  int? score,
  String? path,
}) => QueueDetails(
  seriesTitle: series,
  indexer: indexer,
  added: added,
  estimatedCompletion: due,
  languages: languages,
  customFormatScore: score,
  outputPath: path,
);

void main() {
  late QueueModule module;
  late TestApp app;
  late FakeQueue shows;

  Future<void> start(
    WidgetTester tester, {
    bool controlled = true,
    Size size = const Size(400, 800),
  }) async {
    useScreen(tester, size);
    module = QueueModule(controlled: controlled);
    shows = module.of('Shows');
    app = await TestApp.start(tester, modules: [module]);
    await app.add(module, 'Shows');
  }

  Future<void> open(WidgetTester tester) async {
    await app.pump(tester);
    await go(tester, 'Activity');
  }

  Finder sort(String order) => find.text('Sort: $order');

  Finder filters(String shown) => find.text('Filters: $shown');

  double top(WidgetTester tester, String title) =>
      tester.getTopLeft(find.text(title)).dy;

  Future<void> openMenu(WidgetTester tester) async {
    await tester.ensureVisible(moreButton);
    await tester.pump();
    await tester.tap(moreButton);
    await step(tester);
  }

  Future<void> closeMenu(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await step(tester);
  }

  Future<void> choose(WidgetTester tester, Finder button, String option) async {
    await openMenu(tester);
    await tester.tap(button);
    await step(tester);
    await tester.tap(find.text(option).last);
    await step(tester);
  }

  Future<void> expectSort(WidgetTester tester, String order) async {
    await openMenu(tester);
    expect(sort(order), findsOneWidget);
    await closeMenu(tester);
  }

  Future<void> expectFilters(WidgetTester tester, String shown) async {
    await openMenu(tester);
    expect(filters(shown), findsOneWidget);
    await closeMenu(tester);
  }

  Future<void> openFilters(WidgetTester tester) async {
    await openMenu(tester);
    await tester.tap(find.textContaining('Filters:'));
    await step(tester);
  }

  Future<void> tapInSheet(WidgetTester tester, String label) async {
    final target = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(label),
    );
    await tester.ensureVisible(target);
    await step(tester);
    await tester.tap(target);
    await step(tester);
  }

  testWidgets('a service without the controls shows none and keeps its order', (
    tester,
  ) async {
    await start(tester, controlled: false);
    shows.items = [entry(1, 'Bravo'), entry(2, 'alpha')];

    await open(tester);

    await openMenu(tester);
    expect(find.textContaining('Sort:'), findsNothing);
    expect(find.textContaining('Filters:'), findsNothing);
    expect(find.text('Select'), findsOneWidget);
    expect(find.text('Refresh the queue'), findsOneWidget);
    expect(top(tester, 'Bravo'), lessThan(top(tester, 'alpha')));
    await app.stop(tester);
  });

  testWidgets('starts with the newest first and no filter', (tester) async {
    await start(tester);
    shows.items = [entry(1, 'Bravo')];

    await open(tester);

    await expectSort(tester, 'Added, newest first');
    await expectFilters(tester, 'none in use');
    await app.stop(tester);
  });

  testWidgets('keeps sort, filters, select and refresh behind one More menu '
      'and shows nothing else above the first row', (tester) async {
    await start(tester);
    shows.items = [entry(1, 'Bravo')];

    await open(tester);

    expect(moreButton, findsOneWidget);
    expect(find.textContaining('Sort:'), findsNothing);
    expect(find.textContaining('Filters:'), findsNothing);
    expect(find.text('Select'), findsNothing);
    expect(find.byTooltip('Refresh the queue'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(Scaffold).last,
        matching: find.byType(OutlinedButton),
      ),
      findsOneWidget,
    );
    expect(find.byType(FilterChip), findsNothing);

    await openMenu(tester);

    expect(find.text('Sort: Added, newest first'), findsOneWidget);
    expect(find.text('Filters: none in use'), findsOneWidget);
    expect(find.text('Select'), findsOneWidget);
    expect(find.text('Refresh the queue'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('the menu refresh reads the queue again', (tester) async {
    await start(tester);
    shows.items = [entry(1, 'Bravo')];
    await open(tester);
    final reads = shows.reads;

    await chooseFromMore(tester, 'Refresh the queue');

    expect(shows.reads, reads + 1);
    await app.stop(tester);
  });

  testWidgets('sorts by title, either way, and keeps the order for the '
      'profile', (tester) async {
    await start(tester);
    shows.items = [entry(1, 'Bravo'), entry(2, 'alpha'), entry(3, 'Charlie')];
    await open(tester);

    await choose(tester, sort('Added, newest first'), 'Title, A to Z');

    await expectSort(tester, 'Title, A to Z');
    expect(top(tester, 'alpha'), lessThan(top(tester, 'Bravo')));
    expect(top(tester, 'Bravo'), lessThan(top(tester, 'Charlie')));
    final profile = await app.activeProfile;
    expect(await app.services.preferences.queueSort(profile), (
      sort: QueueSort.title,
      ascending: true,
    ));

    await choose(tester, sort('Title, A to Z'), 'Title, Z to A');

    expect(top(tester, 'Charlie'), lessThan(top(tester, 'Bravo')));
    expect(top(tester, 'Bravo'), lessThan(top(tester, 'alpha')));
    await app.stop(tester);
  });

  testWidgets('an order picked before the saved one is read is kept', (
    tester,
  ) async {
    await start(tester);
    final profile = await app.activeProfile;
    await app.services.preferences.saveQueueSort(
      profile,
      QueueSort.size,
      ascending: false,
    );
    await app.pump(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp).first),
    );

    container.read(queueViewProvider);
    unawaited(
      container
          .read(queueViewProvider.notifier)
          .sortBy(QueueSort.title, ascending: true),
    );
    await settle(tester);

    expect(container.read(queueViewProvider).sort, QueueSort.title);
    expect(container.read(queueViewProvider).ascending, isTrue);
    await app.stop(tester);
  });

  testWidgets('opens in the order saved for the profile', (tester) async {
    await start(tester);
    final profile = await app.activeProfile;
    await app.services.preferences.saveQueueSort(
      profile,
      QueueSort.size,
      ascending: false,
    );
    shows.items = [entry(1, 'Small', size: 100), entry(2, 'Large', size: 900)];

    await open(tester);

    await expectSort(tester, 'Size, largest first');
    expect(top(tester, 'Large'), lessThan(top(tester, 'Small')));
    await app.stop(tester);
  });

  testWidgets('sorts by size, progress, time left, added and series', (
    tester,
  ) async {
    await start(tester);
    shows.items = [
      entry(
        1,
        'Small',
        size: 100,
        progress: 0.9,
        eta: const Duration(minutes: 1),
        details: _details(series: 'Zed', added: DateTime.utc(2026, 12, 1)),
      ),
      entry(
        2,
        'Large',
        size: 900,
        progress: 0.1,
        eta: const Duration(hours: 3),
        details: _details(series: 'Alpha', added: DateTime.utc(2026, 12, 3)),
      ),
    ];
    await open(tester);

    expect(top(tester, 'Large'), lessThan(top(tester, 'Small')));

    await choose(tester, sort('Added, newest first'), 'Added, oldest first');
    expect(top(tester, 'Small'), lessThan(top(tester, 'Large')));

    await choose(tester, sort('Added, oldest first'), 'Size, largest first');
    expect(top(tester, 'Large'), lessThan(top(tester, 'Small')));

    await choose(
      tester,
      sort('Size, largest first'),
      'Progress, most done first',
    );
    expect(top(tester, 'Small'), lessThan(top(tester, 'Large')));

    await choose(
      tester,
      sort('Progress, most done first'),
      'Time left, shortest first',
    );
    expect(top(tester, 'Small'), lessThan(top(tester, 'Large')));

    await choose(tester, sort('Time left, shortest first'), 'Series, A to Z');
    expect(top(tester, 'Large'), lessThan(top(tester, 'Small')));
    await app.stop(tester);
  });

  testWidgets('says in the menu which order is in use', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    shows.items = [entry(1, 'Bravo')];
    await open(tester);

    await openMenu(tester);
    await tester.tap(sort('Added, newest first'));
    await step(tester);

    expect(
      find.bySemanticsLabel('Added, newest first, Chosen'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Title, A to Z'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('filters by protocol and says how many filters are in use', (
    tester,
  ) async {
    await start(tester);
    shows.items = [
      entry(1, 'Torrent one'),
      entry(2, 'Usenet one', protocol: DownloadProtocol.usenet),
    ];
    await open(tester);

    await openFilters(tester);
    expect(find.text('Filter the queue'), findsOneWidget);
    await tapInSheet(tester, 'Usenet');

    expect(find.text('Show 1 entry'), findsOneWidget);
    await tapInSheet(tester, 'Show 1 entry');

    await expectFilters(tester, '1 in use');
    expect(find.text('Usenet one'), findsOneWidget);
    expect(find.text('Torrent one'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('filters by status', (tester) async {
    await start(tester);
    shows.items = [
      entry(1, 'Moving'),
      entry(2, 'Stopped', status: QueueStatus.paused),
      entry(
        3,
        'Stuck',
        status: QueueStatus.completed,
        trackedState: TrackedState.importPending,
        severity: QueueSeverity.warning,
      ),
      entry(4, 'Broken', status: QueueStatus.failed),
    ];
    await open(tester);

    await openFilters(tester);
    await tapInSheet(tester, 'Paused');
    await tapInSheet(tester, 'Waiting to import');
    await tapInSheet(tester, 'Show 2 entries');

    expect(find.text('Stopped'), findsOneWidget);
    expect(find.text('Stuck'), findsOneWidget);
    expect(find.text('Moving'), findsNothing);
    expect(find.text('Broken'), findsNothing);
    await expectFilters(tester, '1 in use');
    await app.stop(tester);
  });

  testWidgets('filters by quality, language and series, together', (
    tester,
  ) async {
    await start(tester);
    shows.items = [
      entry(
        1,
        'Match',
        quality: 'HDTV-720p',
        parent: _series(1),
        details: _details(series: 'Alpha show', languages: ['English']),
      ),
      entry(
        2,
        'Other quality',
        parent: _series(1),
        details: _details(series: 'Alpha show', languages: ['English']),
      ),
      entry(
        3,
        'Other language',
        quality: 'HDTV-720p',
        parent: _series(1),
        details: _details(series: 'Alpha show', languages: ['French']),
      ),
      entry(
        4,
        'Other series',
        quality: 'HDTV-720p',
        parent: _series(2),
        details: _details(series: 'Beta show', languages: ['English']),
      ),
    ];
    await open(tester);

    await openFilters(tester);
    await tapInSheet(tester, 'HDTV-720p');
    await tapInSheet(tester, 'English');
    await tapInSheet(tester, 'Alpha show');
    expect(find.text('Show 1 entry'), findsOneWidget);
    await tapInSheet(tester, 'Show 1 entry');

    expect(find.text('Match'), findsOneWidget);
    expect(find.text('Other quality'), findsNothing);
    expect(find.text('Other language'), findsNothing);
    expect(find.text('Other series'), findsNothing);
    await expectFilters(tester, '3 in use');
    await app.stop(tester);
  });

  testWidgets('can leave out downloads the server cannot match to a series', (
    tester,
  ) async {
    await start(tester);
    shows.items = [entry(1, 'Known', parent: _series(1)), entry(2, 'Unknown')];
    await open(tester);

    await openFilters(tester);
    await tester.tap(find.byType(Switch));
    await step(tester);
    await tapInSheet(tester, 'Show 1 entry');

    expect(find.text('Known'), findsOneWidget);
    expect(find.text('Unknown'), findsNothing);
    await expectFilters(tester, '1 in use');
    await app.stop(tester);
  });

  testWidgets('says when the filters leave nothing, and clears them', (
    tester,
  ) async {
    await start(tester);
    shows.items = [entry(1, 'Torrent one')];
    await open(tester);

    await openFilters(tester);
    await tapInSheet(tester, 'Paused');
    await tapInSheet(tester, 'Show 0 entries');

    expect(find.text('No queue entry fits the filters.'), findsOneWidget);
    expect(find.text('Torrent one'), findsNothing);

    await tester.tap(find.text('Clear filters'));
    await step(tester);

    expect(find.text('Torrent one'), findsOneWidget);
    await expectFilters(tester, 'none in use');
    await app.stop(tester);
  });

  testWidgets('clears the filters from the sheet', (tester) async {
    await start(tester);
    shows.items = [entry(1, 'Torrent one')];
    await open(tester);

    await openFilters(tester);
    await tapInSheet(tester, 'Paused');
    expect(find.text('Show 0 entries'), findsOneWidget);
    await tapInSheet(tester, 'Clear filters');

    expect(find.text('Show 1 entry'), findsOneWidget);
    await tapInSheet(tester, 'Show 1 entry');
    await expectFilters(tester, 'none in use');
    await app.stop(tester);
  });

  testWidgets('keeps the entries it is acting on to those it shows', (
    tester,
  ) async {
    await start(tester);
    shows.items = [
      entry(1, 'Torrent one'),
      entry(2, 'Usenet one', protocol: DownloadProtocol.usenet),
    ];
    await open(tester);
    await openFilters(tester);
    await tapInSheet(tester, 'Usenet');
    await tapInSheet(tester, 'Show 1 entry');

    await chooseFromMore(tester, 'Select');

    expect(find.byType(Checkbox), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('shows the columns of Sonarr on the row', (tester) async {
    await start(tester);
    await app.services.preferences.setTimeFormat(TimeFormat.twentyFourHour);
    shows.items = [
      entry(
        1,
        'Release',
        details: _details(
          indexer: 'NZBgeek',
          languages: ['English', 'French'],
          added: DateTime(2026, 11, 1, 13, 30).toUtc(),
          due: DateTime(2030, 1, 2, 15, 30).toUtc(),
        ),
      ),
    ];

    await open(tester);

    expect(find.text('Torrent · NZBgeek · English, French'), findsNothing);
    expect(find.textContaining('NZBgeek'), findsNothing);
    expect(find.textContaining(' ago'), findsNothing);
    expect(find.textContaining('Expected'), findsNothing);
    expect(find.text('WEBDL-1080p · Torrents'), findsNothing);
    expect(find.text('Ready in 5 min'), findsOneWidget);

    await tester.tap(find.text('Release'));
    await step(tester);

    expect(find.text('NZBgeek'), findsOneWidget);
    expect(find.text('English, French'), findsOneWidget);
    expect(find.text('Torrent'), findsOneWidget);
    expect(find.text('WEBDL-1080p'), findsOneWidget);
    expect(find.text('Torrents'), findsOneWidget);
    expect(find.text('Added'), findsOneWidget);
    expect(find.text('Nov 1, 13:30'), findsOneWidget);
    expect(find.text('Expected to finish'), findsOneWidget);
    expect(find.text('Jan 2, 15:30'), findsOneWidget);
    expect(find.textContaining(' ago'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('says when an entry was added, in the chosen time format, when '
      'relative dates are off', (tester) async {
    await start(tester);
    await app.services.preferences.setRelativeDates(false);
    await app.services.preferences.setTimeFormat(TimeFormat.twentyFourHour);
    shows.items = [
      entry(
        1,
        'Release',
        details: _details(
          added: DateTime(2026, 11, 1, 15, 30).toUtc(),
          due: DateTime(2030, 1, 2, 15, 30).toUtc(),
        ),
      ),
    ];

    await open(tester);

    expect(find.textContaining('Added'), findsNothing);
    expect(find.textContaining('15:30'), findsNothing);
    expect(find.textContaining(' ago'), findsNothing);

    await tester.tap(find.text('Release'));
    await step(tester);

    expect(find.text('Added'), findsOneWidget);
    expect(find.text('Nov 1, 15:30'), findsOneWidget);
    expect(find.text('Expected to finish'), findsOneWidget);
    expect(find.text('Jan 2, 15:30'), findsOneWidget);
    expect(find.textContaining(' ago'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('shows nothing more on a row that has no columns', (
    tester,
  ) async {
    await start(tester, controlled: false);
    shows.items = [entry(1, 'Release')];

    await open(tester);

    expect(find.textContaining('Added'), findsNothing);
    expect(find.textContaining('Expected'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('the entry shows indexer, languages, score, size, dates and '
      'the output path', (tester) async {
    await start(tester);
    shows.items = [
      entry(
        1,
        'Release',
        size: 2 * 1024 * 1024 * 1024,
        details: _details(
          series: 'The Show',
          indexer: 'NZBgeek',
          languages: ['English'],
          score: 120,
          path: '/downloads/complete/release',
          added: DateTime.utc(2030, 1, 1, 9, 5),
          due: DateTime.utc(2030, 1, 1, 10, 5),
        ),
      ),
    ];
    await open(tester);

    await tester.tap(find.text('Release'));
    await step(tester);
    await tester.scrollUntilVisible(
      find.text('Output path'),
      100,
      scrollable: find.byType(Scrollable).last,
    );

    expect(find.text('The Show'), findsOneWidget);
    expect(find.text('NZBgeek'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('2.0 GiB'), findsOneWidget);
    expect(find.text('Added'), findsOneWidget);
    expect(find.text('Expected to finish'), findsOneWidget);
    expect(find.text('/downloads/complete/release'), findsNothing);

    await tester.tap(find.text('Output path'));
    await step(tester);

    expect(find.text('/downloads/complete/release'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await step(tester);
    expect(find.text('/downloads/complete/release'), findsNothing);
    await app.stop(tester);
  });

  group('the Needs a look chip of Activity', () {
    Finder badge() => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.byType(Badge),
    );

    Finder chip(String count) =>
        find.widgetWithText(FilterChip, 'Needs a look: $count');

    testWidgets('is absent while nothing has a warning or an error', (
      tester,
    ) async {
      await start(tester);
      shows.items = [entry(1, 'Fine')];

      await open(tester);

      expect(badge(), findsNothing);
      expect(find.textContaining('Needs a look'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('counts warnings and errors, and a stalled download', (
      tester,
    ) async {
      await start(tester, size: const Size(400, 1800));
      shows.items = [
        entry(1, 'Fine'),
        entry(
          2,
          'One',
          severity: QueueSeverity.warning,
          trackedState: TrackedState.importBlocked,
        ),
        entry(
          3,
          'Two',
          severity: QueueSeverity.warning,
          trackedState: TrackedState.importPending,
        ),
        entry(
          4,
          'Stalled',
          status: QueueStatus.warning,
          messages: ['The download is stalled with no connections'],
        ),
        entry(5, 'Refused', status: QueueStatus.failed),
      ];

      await open(tester);

      expect(chip('4'), findsOneWidget);
      expect(badge(), findsNothing);
      await tester.tap(chip('4'));
      await step(tester);
      expect(find.text('Fine'), findsNothing);
      expect(find.text('One'), findsOneWidget);
      expect(find.text('Two'), findsOneWidget);
      expect(find.text('Stalled'), findsOneWidget);
      expect(find.text('Refused'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('does not count a transfer that is only downloading', (
      tester,
    ) async {
      await start(tester);
      shows.items = [
        entry(1, 'Warned', severity: QueueSeverity.warning),
        entry(2, 'Errored', severity: QueueSeverity.error),
        entry(3, 'Odd', status: QueueStatus.warning),
        entry(4, 'Quiet', status: QueueStatus.downloading, messages: ['x']),
      ];

      await open(tester);

      expect(find.textContaining('Needs a look'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is left out when the queue could not be read again', (
      tester,
    ) async {
      await start(tester);
      shows.items = [
        entry(
          1,
          'Stuck',
          severity: QueueSeverity.warning,
          trackedState: TrackedState.importBlocked,
        ),
      ];
      await open(tester);
      expect(chip('1'), findsOneWidget);

      shows.failure = const Unreachable();
      await tester.pump(const Duration(seconds: 4));
      await step(tester);

      expect(find.textContaining('Saved data from'), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      await app.stop(tester);
    });

    testWidgets('goes when the warning is gone', (tester) async {
      await start(tester);
      shows.items = [
        entry(
          1,
          'One',
          severity: QueueSeverity.error,
          trackedState: TrackedState.failed,
        ),
      ];
      await open(tester);
      expect(chip('1'), findsOneWidget);

      shows.items = [entry(1, 'One')];
      await tester.pump(const Duration(seconds: 5));
      await step(tester);

      expect(find.textContaining('Needs a look'), findsNothing);
      await app.stop(tester);
    });
  });

  group('accessibility', () {
    for (final trueBlack in [false, true]) {
      testWidgets('is usable at 200% text on 320 dp'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        await start(tester, size: const Size(320, 568));
        if (trueBlack) {
          await app.services.preferences.setThemeMode(AppThemeMode.dark);
          await app.services.preferences.setTrueBlack(true);
        }
        shows.items = [
          entry(
            1,
            'A show with a very long release name 2026 1080p WEB-DL group',
            severity: QueueSeverity.warning,
            trackedState: TrackedState.importBlocked,
            messages: ['A long reason that has to wrap over several lines'],
            parent: _series(1),
            details: _details(
              series: 'A show with a very long name that wraps',
              indexer: 'An indexer with a long name',
              languages: ['English', 'French', 'German'],
              added: DateTime.utc(2030, 1, 1),
              due: DateTime.utc(2030, 1, 2),
              path: '/downloads/complete/a/very/long/path/to/the/release',
            ),
          ),
          entry(
            2,
            'Another',
            protocol: DownloadProtocol.usenet,
            parent: _series(2),
            details: _details(series: 'Another show'),
          ),
          entry(
            3,
            'A stalled download',
            status: QueueStatus.warning,
            messages: ['The download is stalled with no connections'],
            parent: _series(3),
            details: _details(series: 'A third show'),
          ),
        ];
        await open(tester);

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);

        await openMenu(tester);
        expectTextFits(find.textContaining('Sort:'));
        expectTextFits(find.textContaining('Filters:'));
        expectTextFits(find.text('Select'));
        expectTextFits(find.text('Refresh the queue'));
        await closeMenu(tester);
        await openFilters(tester);
        expect(tester.takeException(), isNull);
        expectChipLabelsFit(['Torrent', 'Usenet', 'German']);
        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          scrollable: find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );

        semantics.dispose();
        await app.stop(tester);
      });
    }

    testWidgets('names the buttons as one sentence and keeps 48 dp', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await start(tester);
      shows.items = [entry(1, 'Bravo')];
      await open(tester);

      expect(
        find.bySemanticsLabel('More: sort, filter, select and refresh'),
        findsOneWidget,
      );
      var size = tester.getSize(moreButton);
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));

      await openMenu(tester);
      expect(
        find.bySemanticsLabel('Sort the queue: Sort: Added, newest first'),
        findsOneWidget,
      );
      for (final item in [
        sort('Added, newest first'),
        filters('none in use'),
        find.text('Select'),
        find.text('Refresh the queue'),
      ]) {
        size = tester.getSize(
          find.ancestor(
            of: item,
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        );
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      semantics.dispose();
      await app.stop(tester);
    });
  });
}
