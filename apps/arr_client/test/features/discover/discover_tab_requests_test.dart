library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/support.dart' show settle;
import 'tab_support.dart';

const _waiting = RequestBoard(
  counts: RequestCounts(
    pending: 3,
    processing: 0,
    available: 0,
    declined: 0,
    failed: 0,
  ),
  scope: RequestScope.everyone,
);

void _seed(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    entry(1, 'Dune Night', availability: Availability.available),
    entry(2, 'Plain Film'),
  ]);
}

Future<TabHarness> _open(
  WidgetTester tester, {
  required Set<ServicePermission> permissions,
  RequestBoard? board,
  bool fails = false,
}) async {
  final home = await TabHarness.start(
    tester,
    permissions: permissions,
    seed: (seerr) {
      _seed(seerr);
      if (board != null) seerr.waiting = board;
      seerr.boardFails = fails;
    },
  );
  await home.pump(tester, now: DateTime(2026, 12, 24, 12));
  return home;
}

void main() {
  testWidgets('an approver sees the requests waiting and opens them', (
    tester,
  ) async {
    final home = await _open(
      tester,
      permissions: TabHarness.managing,
      board: _waiting,
    );

    expect(
      find.text('3 requests are waiting for your approval'),
      findsOneWidget,
    );
    await tester.tap(find.text('3 requests are waiting for your approval'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item requests-pending-3'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('an approver whose board cannot be read is told so, quietly, '
      'and can retry', (tester) async {
    final home = await _open(
      tester,
      permissions: TabHarness.managing,
      fails: true,
    );

    const note = 'Could not check for requests waiting for approval';
    expect(find.text(note), findsOneWidget);
    expect(find.textContaining('Read at'), findsNothing);
    expect(find.textContaining('waiting for your approval'), findsNothing);
    final retry = find.bySemanticsLabel(
      'Retry checking for requests waiting for approval',
    );
    expect(retry, findsOneWidget);

    home.seerr
      ..boardFails = false
      ..waiting = _waiting;
    await tester.tap(retry);
    await settle(tester);

    expect(find.text(note), findsNothing);
    expect(
      find.text('3 requests are waiting for your approval'),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('an approver with an older count keeps it and sees when it was '
      'read', (tester) async {
    final home = await _open(
      tester,
      permissions: TabHarness.managing,
      board: _waiting,
    );
    expect(
      find.text('3 requests are waiting for your approval'),
      findsOneWidget,
    );

    home.seerr.boardFails = true;
    await tester.tap(find.text('3 requests are waiting for your approval'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    home.router.pop();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('3 requests are waiting for your approval'),
      findsOneWidget,
    );
    expect(
      find.text('Could not check for requests waiting for approval'),
      findsOneWidget,
    );
    expect(find.textContaining('Read at'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a failed read says nothing to a user who may only request or '
      'may not request', (tester) async {
    for (final permissions in [TabHarness.browsing, <ServicePermission>{}]) {
      final home = await _open(tester, permissions: permissions, fails: true);

      expect(find.textContaining('Could not check'), findsNothing);
      expect(find.textContaining('waiting for approval'), findsNothing);
      await home.stop(tester);
    }
  });

  testWidgets('a failed read is also said on the Requests tab', (tester) async {
    final home = await _open(
      tester,
      permissions: TabHarness.managing,
      fails: true,
    );

    await tester.tap(find.widgetWithText(Tab, 'Requests'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('Could not check for requests waiting for approval'),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('an approver with nothing waiting sees no line', (tester) async {
    final home = await _open(tester, permissions: TabHarness.managing);

    expect(find.textContaining('waiting for your approval'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('requests waiting stay reachable on the Requests tab', (
    tester,
  ) async {
    final home = await _open(
      tester,
      permissions: TabHarness.managing,
      board: _waiting,
    );

    await tester.tap(find.widgetWithText(Tab, 'Requests'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Seerr'), findsOneWidget);
    expect(
      find.text('3 requests are waiting for your approval'),
      findsOneWidget,
    );
    await tester.tap(find.text('Seerr'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('item requests-null-null'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a user who may only request sees no approval line and no '
      'dead button', (tester) async {
    final home = await _open(
      tester,
      permissions: TabHarness.browsing,
      board: _waiting,
    );

    expect(find.textContaining('waiting for your approval'), findsNothing);
    expect(find.widgetWithText(Tab, 'Requests'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Request'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Request'), findsNothing);
    expect(find.text('Dune Night'), findsWidgets);
    await home.stop(tester);
  });

  testWidgets('a user without request permission browses with no Requests '
      'tab and no dead button', (tester) async {
    final home = await _open(tester, permissions: const {}, board: _waiting);

    expect(find.widgetWithText(Tab, 'Requests'), findsNothing);
    expect(find.widgetWithText(Tab, 'Issues'), findsNothing);
    expect(find.textContaining('waiting for your approval'), findsNothing);
    expect(find.text('Dune Night'), findsWidgets);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    await home.stop(tester);
  });
}
