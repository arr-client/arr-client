library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../activity/queue/support.dart' show entry, go, step;
import 'support.dart';

final noon = DateTime(2026, 11, 26, 12);

HealthIssue _issue(HealthLevel level, String message, {String? help}) =>
    HealthIssue(
      source: 'Check',
      level: level,
      message: message,
      helpUrl: help == null ? null : Uri.parse(help),
    );

void main() {
  testWidgets('has no health, disk space or downloads section, whatever the '
      'services report', (tester) async {
    final home = await HomeHarness.start(tester, now: noon);
    home.server('Films')
      ..issues = [
        _issue(HealthLevel.error, 'No indexers'),
        _issue(HealthLevel.warning, 'An update is available'),
      ]
      ..disks = [const DiskSpace(path: '/media', free: 1, total: 100)]
      ..queue.items = [
        entry(1, 'A film', trackedState: TrackedState.importBlocked),
      ];
    home.server('Shows').failure = const Unreachable();

    await home.pump(tester);

    for (final absent in [
      'Health',
      'Disk space',
      'Active downloads',
      'No indexers',
      'An update is available',
      '/media',
      'A film',
      'No problems reported.',
      'Needs attention',
    ]) {
      expect(find.text(absent), findsNothing, reason: absent);
    }
    expect(find.byType(MaterialBanner), findsNothing);
    await home.stop(tester);
  });

  testWidgets('keeps the content rails', (tester) async {
    final home = await HomeHarness.start(tester, now: noon);
    home.release('Films', 'A film', DateTime(2026, 11, 27));
    home.imported('Films', 'A film', DateTime(2026, 11, 26, 9));

    await home.pump(tester);

    for (final shown in ['Coming soon', 'Recently added']) {
      expect(find.text(shown), findsOneWidget, reason: shown);
    }
    await home.stop(tester);
  });

  testWidgets('reads the queues on every screen, for the Needs a look count', (
    tester,
  ) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      size: const Size(400, 800),
    );
    final queue = home.server('Films').queue;
    await home.pump(tester);
    var reads = queue.reads;
    await tester.pump(const Duration(seconds: 4));
    expect(queue.reads, greaterThan(reads));

    await go(tester, 'More');
    reads = queue.reads;
    await tester.pump(const Duration(seconds: 4));
    expect(queue.reads, greaterThan(reads));

    await go(tester, 'Home');
    reads = queue.reads;
    await tester.pump(const Duration(seconds: 4));
    expect(queue.reads, greaterThan(reads));
    await home.stop(tester);
  });

  testWidgets('has only the rails that some service provides', (tester) async {
    final home = await HomeHarness.start(
      tester,
      now: noon,
      offers: {CapabilityKind.health},
    );

    await home.pump(tester);

    expect(find.text('Your services'), findsOneWidget);
    expect(find.text('Nothing to show yet'), findsOneWidget);
    for (final absent in [
      'Health',
      'Disk space',
      'Tonight',
      'Coming soon',
      'Downloaded today',
      'Recently added',
      'Active downloads',
    ]) {
      expect(find.text(absent), findsNothing);
    }
    await home.stop(tester);
  });

  testWidgets('has headings, and fits large text on a small phone', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await HomeHarness.start(
      tester,
      now: noon,
      size: const Size(320, 568),
    );
    const long = 'A rather long title that goes on and on past one line';
    home
      ..release('Films', long, DateTime(2026, 11, 27))
      ..imported('Films', long, DateTime(2026, 11, 26, 9));
    home.server('Shows').failure = const Unreachable();

    await home.pump(tester, textScale: 2);

    final scrollable = find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Coming soon'),
      300,
      scrollable: scrollable,
    );
    expect(
      tester.getSemantics(find.text('Coming soon')),
      isSemantics(label: 'Coming soon', isHeader: true),
    );
    for (
      var i = 0;
      i < 40 && find.text('Service health').evaluate().isEmpty;
      i++
    ) {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.drag(scrollable, const Offset(0, -300));
      await step(tester);
    }
    expect(find.text('Service health'), findsOneWidget);
    expect(find.text('Manage services'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await home.stop(tester);
  });
}
