import 'dart:async';

import 'package:arr_client/features/activity/history/blocklist_screen.dart';
import 'package:arr_client/features/activity/history/history_filter_controller.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/back_support.dart';
import '../queue/support.dart';
import 'support.dart';

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule());

  testWidgets('says why each release was blocked', (tester) async {
    useScreen(tester);
    module.of('Cellar').blocked = [
      [
        blocked(2, day: 4, reason: 'Manually marked\u202E as failed'),
        blocked(1),
      ],
    ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);

    expect(find.widgetWithText(AppBar, 'Blocklist'), findsOneWidget);
    expect(
      find.text('Reason: Manually marked\u{fffd} as failed'),
      findsOneWidget,
    );
    expect(find.textContaining('Reason:'), findsOneWidget);
    expect(find.text('WEBDL-1080p'), findsNWidgets(2));
    expect(find.textContaining('March 4, 2026'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('says that it is empty', (tester) async {
    useScreen(tester);
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);

    expect(find.text('The blocklist is empty.'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('offline, says why and reads again on retry', (tester) async {
    useScreen(tester);
    final fake = module.of('Cellar')
      ..failure = const Unreachable()
      ..blocked = [
        [blocked(1)],
      ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);
    expect(find.textContaining('The server did not answer.'), findsOneWidget);

    fake.failure = null;
    await tester.tap(find.text('Retry'));
    await step(tester);

    expect(find.text('Release 1'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('reads older entries on request', (tester) async {
    useScreen(tester);
    final fake = module.of('Cellar')
      ..blocked = [
        [blocked(2, day: 2)],
        [blocked(1)],
      ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);

    await tester.tap(find.text('Show older entries'));
    await step(tester);

    expect(find.text('Release 1'), findsOneWidget);
    expect(fake.blocklistReads, [1, 2]);
    await app.stop(tester);
  });

  testWidgets('removes one entry only once confirmed, then reads again', (
    tester,
  ) async {
    useScreen(tester);
    final fake = module.of('Cellar')
      ..blocked = [
        [blocked(5, title: 'Blocked.Release')],
      ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);

    await tester.tap(find.text('Remove from blocklist'));
    await step(tester);
    expect(find.text('Remove from the blocklist?'), findsOneWidget);
    expect(find.text('The server may grab this release again.'), findsOne);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Blocked.Release'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await step(tester);
    expect(fake.writes, isEmpty);

    final gate = fake.writeGate = Completer<void>();
    await tester.tap(find.text('Remove from blocklist'));
    await step(tester);
    await confirm(tester, 'Remove from blocklist');

    expect(fake.writes, ['unblock [5]']);
    expect(enabled(tester, 'Remove from blocklist'), [false]);
    expect(find.textContaining('accepted'), findsNothing);

    fake.blocked = [[]];
    gate.complete();
    await step(tester);

    expect(find.text('Cellar accepted the removal.'), findsOneWidget);
    expect(find.text('Blocked.Release'), findsNothing);
    expect(fake.blocklistReads, [1, 1]);
    await app.stop(tester);
  });

  testWidgets('removes several, one request to each service, once', (
    tester,
  ) async {
    useScreen(tester, const Size(400, 1600));
    final cellar = module.of('Cellar')
      ..blocked = [
        [blocked(1, day: 3), blocked(2, day: 2), blocked(3)],
      ];
    final attic = module.of('Attic')
      ..blocked = [
        [blocked(1, title: 'Other', day: 5)],
      ]
      ..answer = const Err(OutcomeUnknown());
    final (app, _) = await startWith(tester, module, ['Cellar', 'Attic']);
    await openBlocklist(tester);

    await tester.tap(find.text('Select'));
    await step(tester);
    for (final title in ['Other', 'Release 1', 'Release 2']) {
      await tester.tap(find.text(title));
      await tester.pump();
    }
    expect(find.text('3 selected'), findsOneWidget);
    await tester.tap(find.text('Remove selected'));
    await step(tester);
    expect(find.text('Remove 3 entries from the blocklist?'), findsOneWidget);
    expect(find.textContaining('Other (Attic)'), findsOneWidget);
    expect(find.textContaining('Release 1 (Cellar)'), findsOneWidget);
    await confirm(tester, 'Remove 3 entries');
    await tester.pump(const Duration(minutes: 1));

    expect(cellar.writes, ['unblock [1, 2]']);
    expect(attic.writes, ['unblock [1]']);
    expect(
      find.textContaining('Attic: The change may or may not have reached'),
      findsOneWidget,
    );
    expect(cellar.blocklistReads, [1, 1]);
    expect(attic.blocklistReads, [1, 1]);
    expect(find.text('Select'), findsOneWidget);
    await app.stop(tester);
  });

  group('selecting every entry', () {
    FakeActivity threePages() => module.of('Cellar')
      ..reportTotal = true
      ..blocked = [
        [blocked(6, day: 6), blocked(5, day: 5)],
        [blocked(4, day: 4), blocked(3, day: 3)],
        [blocked(2, day: 2), blocked(1, day: 1)],
      ];

    testWidgets('reads every page and selects all of them', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final fake = threePages();
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      expect(fake.blocklistReads, [1]);

      await tester.tap(find.text('Select'));
      await step(tester);
      expect(find.text('Select all 6'), findsOneWidget);
      await tester.tap(find.text('Select all 6'));
      await step(tester);

      expect(fake.blocklistReads, [1, 2, 3]);
      expect(find.text('6 selected'), findsOneWidget);
      expect(find.text('Release 1'), findsOneWidget);

      await tester.tap(find.text('Remove selected'));
      await step(tester);
      expect(find.text('Remove 6 entries from the blocklist?'), findsOneWidget);
      expect(find.text('6 entries, listed below'), findsOneWidget);
      expect(fake.writes, isEmpty);
      await confirm(tester, 'Remove 6 entries');

      expect(fake.writes, ['unblock [6, 5, 4, 3, 2, 1]']);
      await app.stop(tester);
    });

    testWidgets('names the count when it is known, and not otherwise', (
      tester,
    ) async {
      useScreen(tester);
      final fake = threePages()..reportTotal = false;
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      await tester.tap(find.text('Select'));
      await step(tester);

      expect(find.text('Select all'), findsOneWidget);
      expect(fake.blocklistReads, [1]);
      await app.stop(tester);
    });

    testWidgets('names how many it will select when there are too many', (
      tester,
    ) async {
      useScreen(tester);
      threePages().totalOverride = 5000;
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);

      await tester.tap(find.text('Select'));
      await step(tester);

      expect(find.text('Select newest 2,000 of 5,000'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('shows how far it has read and can be cancelled', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final fake = threePages();
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      await tester.tap(find.text('Select'));
      await step(tester);

      final gate = fake.readGate = Completer<void>();
      await tester.tap(find.text('Select all 6'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Reading 2 of 6'), findsOneWidget);
      expect(find.text('Select all 6'), findsNothing);
      expect(find.text('Remove selected'), findsNothing);
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      fake.readGate = null;
      gate.complete();
      await step(tester);

      expect(fake.blocklistReads, [1, 2]);
      expect(find.text('0 selected'), findsOneWidget);
      expect(find.text('Select all 6'), findsOneWidget);
      expect(fake.writes, isEmpty);
      await app.stop(tester);
    });

    testWidgets('waits for a read that is under way instead of failing', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 1600));
      final fake = threePages();
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      await tester.tap(find.text('Select'));
      await step(tester);

      final gate = fake.readGate = Completer<void>();
      await tester.tap(find.byTooltip('Refresh the blocklist'));
      await tester.pump();
      await tester.tap(find.text('Select all 6'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('Not all entries could be read, so nothing was selected.'),
        findsNothing,
      );

      fake.readGate = null;
      gate.complete();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      await step(tester);

      expect(find.text('6 selected'), findsOneWidget);
      expect(
        find.text('Not all entries could be read, so nothing was selected.'),
        findsNothing,
      );
      await app.stop(tester);
    });

    testWidgets('selects nothing when a page cannot be read', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final fake = threePages();
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      await tester.tap(find.text('Select'));
      await step(tester);

      fake.failure = const Unreachable();
      await tester.tap(find.text('Select all 6'));
      await step(tester);

      expect(
        find.text('Not all entries could be read, so nothing was selected.'),
        findsOneWidget,
      );
      expect(find.text('0 selected'), findsOneWidget);
      expect(fake.writes, isEmpty);
      await app.stop(tester);
    });

    testWidgets('reads on past a page the filter leaves empty', (tester) async {
      useScreen(tester, const Size(400, 1600));
      final module = ActivityModule(controlled: {'Cellar'});
      BlocklistEntry entry(int id, DownloadProtocol protocol) =>
          blocked(id, day: id, protocol: protocol);
      final fake = module.controlledOf('Cellar')
        ..blocked = [
          [entry(3, DownloadProtocol.torrent)],
          [entry(2, DownloadProtocol.usenet)],
          [entry(1, DownloadProtocol.torrent)],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      ProviderScope.containerOf(tester.element(find.byType(BlocklistScreen)))
          .read(blocklistFilterProvider.notifier)
          .set(const BlocklistFilter(protocols: {DownloadProtocol.torrent}));
      await step(tester);
      await tester.tap(find.text('Select'));
      await step(tester);

      await tester.tap(find.text('Select all'));
      await step(tester);

      expect(fake.blocklistFilteredReads, [1, 2, 3]);
      expect(find.text('2 selected'), findsOneWidget);
      expect(
        find.text('Not all entries could be read, so nothing was selected.'),
        findsNothing,
      );
      await app.stop(tester);
    });

    testWidgets('does not hand the whole list to the confirmation text', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 4000));
      final fake = module.of('Cellar')
        ..reportTotal = true
        ..blocked = [
          [for (var id = 25; id >= 1; id--) blocked(id, day: id)],
        ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      await tester.tap(find.text('Select'));
      await step(tester);

      await tester.tap(find.text('Select all 25'));
      await step(tester);
      await tester.tap(find.text('Remove selected'));
      await step(tester);

      expect(
        find.text('Remove 25 entries from the blocklist?'),
        findsOneWidget,
      );
      expect(find.text('25 entries, too many to list'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Release 3'),
        ),
        findsNothing,
      );
      await confirm(tester, 'Remove 25 entries');
      expect(fake.writes, hasLength(1));
      await app.stop(tester);
    });
  });

  testWidgets('back leaves the selection first', (tester) async {
    useScreen(tester);
    module.of('Cellar').blocked = [
      [blocked(1)],
    ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);
    await tester.longPress(find.text('Release 1'));
    await step(tester);
    expect(find.text('1 selected'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await step(tester);

    expect(find.text('1 selected'), findsNothing);
    expect(find.widgetWithText(AppBar, 'Blocklist'), findsOneWidget);
    await app.stop(tester);
  });

  for (final cover in covers) {
    testWidgets('back is kept by the selection after ${cover.name} closes', (
      tester,
    ) async {
      useScreen(tester);
      final told = recordBackHandling(tester);
      module.of('Cellar').blocked = [
        [blocked(1), blocked(2)],
      ];
      final (app, _) = await startWith(tester, module, ['Cellar']);
      await openBlocklist(tester);
      await tester.longPress(find.text('Release 1'));
      await step(tester);
      expect(find.text('1 selected'), findsOneWidget);
      expect(told.last, isTrue);

      await coverAndClose(tester, find.text('Release 2'), cover);

      expect(told.last, isTrue);
      await tester.binding.handlePopRoute();
      await step(tester);
      expect(find.text('1 selected'), findsNothing);
      expect(find.widgetWithText(AppBar, 'Blocklist'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await step(tester);
      expect(find.widgetWithText(AppBar, 'Blocklist'), findsNothing);
      await app.stop(tester);
    });
  }

  testWidgets('nothing is removed on the strength of old entries', (
    tester,
  ) async {
    useScreen(tester);
    final fake = module.of('Cellar')
      ..blocked = [
        [blocked(1)],
      ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);

    fake.failure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh the blocklist'));
    await step(tester);

    expect(enabled(tester, 'Remove from blocklist'), [false]);
    await app.stop(tester);
  });

  testWidgets('fits a narrow screen with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final handle = tester.ensureSemantics();
    useScreen(tester, const Size(320, 640));
    module.of('Cellar').blocked = [
      [
        blocked(
          1,
          title: 'A.Very.Long.Release.Name.Without.Any.Space' * 3,
          reason: 'It failed for a long reason. ' * 5,
        ),
      ],
      [],
    ];
    final (app, _) = await startWith(tester, module, ['Cellar']);
    await openBlocklist(tester);

    expect(tester.takeException(), isNull);
    expect(
      find.bySemanticsLabel(RegExp('^Remove from blocklist: A.Very.Long')),
      findsOneWidget,
    );
    await expectAccessibleThroughout(tester);
    await tester.tap(find.text('Select'));
    await step(tester);
    expect(tester.takeException(), isNull);
    handle.dispose();
    await app.stop(tester);
  });
}
