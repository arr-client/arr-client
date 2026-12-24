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
}) async {
  final home = await TabHarness.start(
    tester,
    permissions: permissions,
    seed: (seerr) {
      _seed(seerr);
      if (board != null) seerr.waiting = board;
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
