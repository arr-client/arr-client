library;

import 'package:arr_client/features/status/health_block.dart';
import 'package:arr_client/features/status/more_block.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../text_fits.dart';
import 'support.dart';

class _Browser extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <(String, PreferredLaunchMode)>[];
  var works = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add((url, options.mode));
    return works;
  }
}

void main() {
  testWidgets('shows the facts of System > Status', (tester) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatusHarness.start(tester);
    await harness.pump(tester);

    for (final fact in [
      ('Version', '4.0.20.3014'),
      ('Instance name', 'Sonarr'),
      ('Branch', 'main'),
      ('Package', '4.0.20.3014-ls329 by linuxserver.io'),
      ('Updates through', 'docker'),
      ('Runtime', '.NET 6.0.13'),
      ('Operating system', 'alpine 3.24.2'),
      ('Docker', 'Yes'),
      ('Database', 'SqLite 3.53.4'),
      ('Database migration', '217'),
      ('App data folder', '/config'),
      ('Startup folder', '/app/sonarr/bin'),
      ('URL base', 'None'),
      ('Mode', 'Console'),
      ('Uptime', '2 d 6 h'),
    ]) {
      expect(
        find.bySemanticsLabel('${fact.$1}\n${fact.$2}'),
        findsOneWidget,
        reason: fact.$1,
      );
    }
    expect(find.text('About'), findsOneWidget);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('opens the page the package names, and nothing but a web page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final browser = _Browser();
    final before = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = browser;
    addTearDown(() => UrlLauncherPlatform.instance = before);
    final harness = await StatusHarness.start(tester);
    await harness.pump(tester);

    expect(find.textContaining(']('), findsNothing);
    final link = find.bySemanticsLabel('Open linuxserver.io in the browser');
    expect(link, findsOneWidget);
    final button = find.ancestor(
      of: find.text('Open linuxserver.io'),
      matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
    );
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    expect(
      tester.getTopLeft(button).dy,
      greaterThan(tester.getTopLeft(find.text('Package')).dy),
    );
    expect(
      tester.getTopLeft(button).dy,
      lessThan(tester.getTopLeft(find.text('Updates through')).dy),
    );

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(browser.opened, [
      ('https://linuxserver.io', PreferredLaunchMode.externalApplication),
    ]);

    browser.works = false;
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(
      find.text('The link could not be opened: https://linuxserver.io'),
      findsOneWidget,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  for (final url in [
    'javascript:alert',
    'intent://nowhere',
    'file:///etc/passwd',
    'https:nohost',
    '/relative',
  ]) {
    testWidgets('names a package link to $url without opening it', (
      tester,
    ) async {
      final harness = await StatusHarness.start(tester);
      harness.server.status = SystemStatus(
        version: '1',
        packageVersion: '2',
        packageAuthor: '[someone]($url)',
      );
      await harness.pump(tester);

      expect(find.text('2 by someone'), findsOneWidget);
      expect(find.byIcon(Icons.open_in_new), findsNothing);
      await harness.stop(tester);
    });
  }

  testWidgets('shows a url base that is set', (tester) async {
    final harness = await StatusHarness.start(tester);
    harness.server.status = SystemStatus(
      version: '4.0.20.3014',
      urlBase: '/sonarr',
    );
    await harness.pump(tester);

    expect(find.text('/sonarr'), findsOneWidget);
    expect(find.text('Branch'), findsNothing);
    expect(find.text('Uptime'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets(
    'lists health problems worst first, each with level, sentence and source',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await StatusHarness.start(tester);
      seedStatus(harness);
      await harness.pump(tester);

      final words = [
        for (final word in ['Error', 'Warning', 'Notice'])
          tester.getTopLeft(find.text(word)).dy,
      ];
      expect(words, [...words]..sort());
      expect(
        find.text('All download clients are unavailable due to failures.'),
        findsOneWidget,
      );
      expect(
        find.text('DownloadClientStatusCheckAllClientMessage'),
        findsNothing,
      );
      expect(find.text('Source: DownloadClientStatusCheck'), findsOneWidget);
      expect(find.text('Source: IndexerSearchCheck'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Error: All download clients are unavailable due to failures.. '
          'Source: DownloadClientStatusCheck',
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.error_outline), findsWidgets);
      expect(find.byIcon(Icons.warning_amber_outlined), findsWidgets);
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      semantics.dispose();
      await harness.stop(tester);
    },
  );

  testWidgets('says that nothing is wrong when the server reports no problem', (
    tester,
  ) async {
    final harness = await StatusHarness.start(tester);
    await harness.pump(tester);

    expect(find.text('No problems reported.'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets(
    'opens the wiki entry of a problem with the safe opener, and only a web page',
    (tester) async {
      final browser = _Browser();
      final before = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = browser;
      addTearDown(() => UrlLauncherPlatform.instance = before);
      final harness = await StatusHarness.start(tester);
      seedStatus(harness);
      await harness.pump(tester);

      expect(
        find.descendant(
          of: find.byType(HealthBlock),
          matching: find.byIcon(Icons.open_in_new),
        ),
        findsOneWidget,
      );
      final help = find.byTooltip(
        'Open help for: All download clients are unavailable due to failures.',
      );
      expect(tester.getSize(help).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(help).height, greaterThanOrEqualTo(48));

      await tester.tap(help);
      await tester.pumpAndSettle();
      expect(browser.opened, [
        (
          'https://wiki.servarr.com/sonarr/system#download-clients',
          PreferredLaunchMode.externalApplication,
        ),
      ]);

      browser.works = false;
      await tester.tap(help);
      await tester.pumpAndSettle();
      expect(find.textContaining('could not be opened'), findsOneWidget);
      await harness.stop(tester);
    },
  );

  testWidgets('has no test or fix action on a problem', (tester) async {
    final harness = await StatusHarness.start(tester);
    seedStatus(harness);
    await harness.pump(tester);

    expect(
      find.descendant(
        of: find.byType(MoreBlock),
        matching: find.byType(FilledButton),
      ),
      findsNWidgets(3),
    );
    expect(find.byType(FilledButton), findsNWidgets(3));
    expect(find.textContaining('Test'), findsNothing);
    expect(find.textContaining('Restart'), findsNothing);
    expect(find.textContaining('Shut'), findsNothing);
    expect(find.textContaining('Update now'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('marks a disk by Sonarr limits, in words, icons and a bar', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatusHarness.start(tester);
    seedStatus(harness);
    await harness.pump(tester);

    expect(
      find.bySemanticsLabel(
        '80% used or less. /data. 50.0 GiB free of 100.0 GiB. 50% used',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'More than 80% used. /media. 19.0 GiB free of 100.0 GiB. 81% used',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'More than 90% used. /backup. 5.0 GiB free of 100.0 GiB. 95% used',
      ),
      findsOneWidget,
    );
    expect(find.byType(LinearProgressIndicator), findsNWidgets(3));
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('takes every row colour from the shared service status tokens', (
    tester,
  ) async {
    final harness = await StatusHarness.start(tester);
    seedStatus(harness);
    await harness.pump(tester);

    Color? colorOf(String text) => tester
        .widget<Material>(
          find
              .ancestor(of: find.text(text), matching: find.byType(Material))
              .first,
        )
        .color;

    expect(colorOf('/data'), ServiceStatusColors.light.connected.container);
    expect(colorOf('/media'), ServiceStatusColors.light.warning.container);
    expect(colorOf('/backup'), ServiceStatusColors.light.problem.container);
    expect(colorOf('/data/anime'), ServiceStatusColors.light.problem.container);
    expect(
      colorOf('All download clients are unavailable due to failures.'),
      ServiceStatusColors.light.problem.container,
    );
    expect(
      colorOf('No indexers are available'),
      ServiceStatusColors.light.warning.container,
    );
    expect(
      colorOf('An update is available'),
      ServiceStatusColors.light.neutral.container,
    );
    await harness.stop(tester);
  });

  testWidgets('says that a disk has no known size instead of a bar', (
    tester,
  ) async {
    final harness = await StatusHarness.start(tester);
    harness.server.disks = const [
      DiskSpace(path: '/odd', free: 5 * gb, total: 0),
    ];
    await harness.pump(tester);

    expect(find.text('Size not reported'), findsOneWidget);
    expect(find.text('5.0 GiB free'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('lists root folders with free space and unmapped folders', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatusHarness.start(tester);
    seedStatus(harness);
    await harness.pump(tester);

    expect(
      find.bySemanticsLabel(
        'Accessible. /data/tv. 80.0 GiB free. 3 unmapped folders',
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        'Not accessible. /data/anime. Free space not reported. '
        'No unmapped folders',
      ),
      findsOneWidget,
    );
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('says nothing of unmapped folders the server does not report', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final harness = await StatusHarness.start(tester);
    harness.server.roots = const [
      RootFolder(
        id: 1,
        path: '/music',
        accessible: true,
        unmappedCount: null,
        freeSpace: gb,
      ),
    ];
    await harness.pump(tester);

    expect(
      find.bySemanticsLabel('Accessible. /music. 1.0 GiB free'),
      findsOneWidget,
    );
    expect(find.textContaining('unmapped'), findsNothing);
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('words one unmapped folder in the singular', (tester) async {
    final harness = await StatusHarness.start(tester);
    harness.server.roots = const [
      RootFolder(
        id: 1,
        path: '/data/tv',
        accessible: true,
        unmappedCount: 1,
        freeSpace: gb,
      ),
    ];
    await harness.pump(tester);

    expect(find.text('1 unmapped folder'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets(
    'lists what the server runs or has queued, and not what is done',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final harness = await StatusHarness.start(tester);
      seedStatus(harness);
      await harness.pump(tester);

      expect(
        find.bySemanticsLabel(RegExp(r'^Running\. Rss Sync\. Started ')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Queued\. Refresh Series\. Queued ')),
        findsOneWidget,
      );
      expect(find.text('Episode Search'), findsNothing);
      expect(find.byIcon(Icons.autorenew), findsOneWidget);
      expect(find.byIcon(Icons.schedule), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Rss Sync')).dy,
        lessThan(tester.getTopLeft(find.text('Refresh Series')).dy),
      );
      semantics.dispose();
      await harness.stop(tester);
    },
  );

  testWidgets('says when nothing is running', (tester) async {
    final harness = await StatusHarness.start(tester);
    harness.server.tasks = [
      task(
        3,
        'EpisodeSearch',
        CommandStatus.completed,
        label: 'Episode Search',
      ),
    ];
    await harness.pump(tester);

    expect(find.text('Nothing is running on the server.'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('each block loads and fails alone, and retries alone', (
    tester,
  ) async {
    final harness = await StatusHarness.start(tester);
    seedStatus(harness);
    harness.server.failures['health'] = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('50.0 GiB free of 100.0 GiB'), findsOneWidget);
    expect(find.text('/data/tv'), findsOneWidget);
    expect(find.text('Rss Sync'), findsOneWidget);
    expect(find.text('Version'), findsOneWidget);
    expect(harness.server.reads['health'], 1);
    final others = Map.of(harness.server.reads)..remove('health');

    harness.server.failures.remove('health');
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsNothing);
    expect(
      find.text('All download clients are unavailable due to failures.'),
      findsOneWidget,
    );
    expect(harness.server.reads['health'], 2);
    expect(Map.of(harness.server.reads)..remove('health'), others);
    await harness.stop(tester);
  });

  testWidgets('a failing disk read leaves the health block', (tester) async {
    final harness = await StatusHarness.start(tester);
    seedStatus(harness);
    harness.server.failures['diskspace'] = const Unreachable();
    harness.server.failures['command'] = const Unreachable();
    await harness.pump(tester);

    expect(find.text('Retry'), findsNWidgets(2));
    expect(find.text('Source: IndexerSearchCheck'), findsOneWidget);
    expect(find.text('/data/tv'), findsOneWidget);
    await harness.stop(tester);
  });

  testWidgets('refresh reads every block again', (tester) async {
    final harness = await StatusHarness.start(tester);
    seedStatus(harness);
    await harness.pump(tester);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(harness.server.reads, {
      'status': 2,
      'health': 2,
      'diskspace': 2,
      'rootfolder': 2,
      'command': 2,
    });
    await harness.stop(tester);
  });

  testWidgets('reads nothing from a service that only offers plain health', (
    tester,
  ) async {
    final harness = await StatusHarness.start(tester, plain: true);
    await harness.pump(tester);

    expect(find.text('About'), findsNothing);
    expect(find.text('Health'), findsNothing);
    expect(harness.server.reads, isEmpty);
    await harness.stop(tester);
  });

  for (final width in [320.0, 400.0]) {
    for (final trueBlack in [false, true]) {
      testWidgets('is accessible at ${width.round()} dp and 200% text'
          '${trueBlack ? ', in true black' : ''}', (tester) async {
        final semantics = tester.ensureSemantics();
        final harness = await StatusHarness.start(
          tester,
          size: Size(width, 640),
        );
        seedStatus(harness);
        await harness.pump(tester, textScale: 2, trueBlack: trueBlack);

        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('Open linuxserver.io'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expectTextFits(find.text('Open linuxserver.io'));
        expectTextFits(find.textContaining('by linuxserver.io'));
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .jumpTo(0);
        await tester.pumpAndSettle();
        await expectAccessibleThroughout(tester, pages: 160);
        semantics.dispose();
        await harness.stop(tester);
      });
    }
  }
}
