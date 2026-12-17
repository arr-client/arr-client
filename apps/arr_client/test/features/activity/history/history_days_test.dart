import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../../app/support.dart';
import '../queue/support.dart';
import 'support.dart';

DateTime _local(int month, int day, [int hour = 12, int minute = 0]) =>
    DateTime(2026, month, day, hour, minute).toUtc();

Future<TestApp> _start(
  WidgetTester tester,
  ActivityModule module,
  DateTime now, {
  bool relative = true,
}) async {
  final app = await TestApp.start(tester, modules: [module]);
  await app.add(module, 'Cellar');
  await app.services.preferences.setRelativeDates(relative);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appServicesProvider.overrideWithValue(app.services),
        clockProvider.overrideWithValue(() => now),
      ],
      child: app.widget,
    ),
  );
  await tester.pumpAndSettle();
  return app;
}

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void _inOrder(WidgetTester tester, List<String> texts) {
  final tops = [for (final text in texts) _top(tester, text)];
  expect(tops, [...tops]..sort());
  expect(tops.toSet().length, tops.length);
}

const _today = 'Today, Tuesday, March 10, 2026';
const _yesterday = 'Yesterday, Monday, March 9, 2026';
const _older = 'Tuesday, March 3, 2026';

void main() {
  late ActivityModule module;

  setUp(() => module = ActivityModule(controlled: {'Cellar'}));

  group('history day headings', () {
    testWidgets('put each event under Today, Yesterday or its date', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 2400));
      module.of('Cellar').pages = [
        [
          grab(5, at: _local(3, 10, 8)),
          grab(4, at: _local(3, 10, 0, 30)),
          grab(3, at: _local(3, 9, 23, 30)),
          grab(2, at: _local(3, 9, 8, 15)),
          grab(1, at: _local(3, 3, 10)),
        ],
      ];
      final app = await _start(tester, module, DateTime(2026, 3, 10, 9));
      await openHistoryTab(tester);

      _inOrder(tester, [
        _today,
        'Release 5',
        'Release 4',
        _yesterday,
        'Release 3',
        'Release 2',
        _older,
        'Release 1',
      ]);
      expect(find.text('8:00 AM'), findsOneWidget);
      expect(find.text('12:30 AM'), findsOneWidget);
      expect(find.text('11:30 PM'), findsOneWidget);
      expect(find.text('8:15 AM'), findsOneWidget);
      expect(find.text('10:00 AM'), findsOneWidget);
      expect(find.textContaining('March'), findsNWidgets(3));
      expect(
        find.bySemanticsLabel(RegExp('Monday, March 9, 2026, 11:30 PM')),
        findsOneWidget,
      );
      await app.stop(tester);
    });

    for (final (name, now, evening, earlier) in [
      (
        'the March clock change',
        DateTime(2026, 3, 9, 10),
        DateTime(2026, 3, 8, 23, 30),
        DateTime(2026, 3, 7, 23, 30),
      ),
      (
        'the April clock change',
        DateTime(2026, 4, 6, 10),
        DateTime(2026, 4, 5, 23, 30),
        DateTime(2026, 4, 4, 23, 30),
      ),
      (
        'the November clock change',
        DateTime(2026, 11, 2, 10),
        DateTime(2026, 11, 1, 23, 30),
        DateTime(2026, 10, 31, 23, 30),
      ),
    ]) {
      testWidgets('keep Yesterday exact across $name', (tester) async {
        useScreen(tester, const Size(400, 2400));
        module.of('Cellar').pages = [
          [
            grab(3, at: now.add(const Duration(hours: -1)).toUtc()),
            grab(2, at: evening.toUtc()),
            grab(1, at: earlier.toUtc()),
          ],
        ];
        final app = await _start(tester, module, now);
        await openHistoryTab(tester);

        final yesterday = DateTime(now.year, now.month, now.day - 1);
        final older = DateTime(now.year, now.month, now.day - 2);
        expect(
          find.textContaining(
            RegExp('^Yesterday, [A-Za-z]+, [A-Za-z]+ ${yesterday.day}, 2026'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining(RegExp('^Today, ')), findsOneWidget);
        expect(
          find.textContaining(
            RegExp('^[A-Za-z]+, [A-Za-z]+ ${older.day}, 2026'),
          ),
          findsOneWidget,
        );
        expect(find.textContaining(RegExp('^Yesterday, ')), findsOneWidget);
        await app.stop(tester);
      });
    }

    testWidgets('carry only the date when relative dates are off', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 2400));
      module.of('Cellar').pages = [
        [grab(2, at: _local(3, 10, 8)), grab(1, at: _local(3, 9, 8))],
      ];
      final app = await _start(
        tester,
        module,
        DateTime(2026, 3, 10, 9),
        relative: false,
      );
      await openHistoryTab(tester);

      expect(find.text('Tuesday, March 10, 2026'), findsOneWidget);
      expect(find.text('Monday, March 9, 2026'), findsOneWidget);
      expect(find.textContaining('Today'), findsNothing);
      expect(find.textContaining('Yesterday'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('are headers for TalkBack and not tap targets', (tester) async {
      useScreen(tester, const Size(400, 2400));
      module.of('Cellar').pages = [
        [grab(1, at: _local(3, 10, 8))],
      ];
      final app = await _start(tester, module, DateTime(2026, 3, 10, 9));
      await openHistoryTab(tester);

      expect(
        tester.getSemantics(find.text(_today)),
        isSemantics(label: _today, isHeader: true),
      );
      expect(
        find.ancestor(
          of: find.text(_today),
          matching: find.byWidgetPredicate(
            (widget) => widget is InkResponse || widget is ListTile,
          ),
        ),
        findsNothing,
      );
      await app.stop(tester);
    });

    testWidgets('add no second heading at the seam of older events', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 2400));
      module.of('Cellar').pages = [
        [grab(4, at: _local(3, 10, 8)), grab(3, at: _local(3, 9, 20))],
        [grab(2, at: _local(3, 9, 8)), grab(1, at: _local(3, 3, 10))],
      ];
      final app = await _start(tester, module, DateTime(2026, 3, 10, 9));
      await openHistoryTab(tester);
      expect(find.text(_yesterday), findsOneWidget);
      expect(find.text(_older), findsNothing);

      await tester.tap(find.text('Show older events'));
      await step(tester);

      expect(find.text(_today), findsOneWidget);
      expect(find.text(_yesterday), findsOneWidget);
      expect(find.text(_older), findsOneWidget);
      _inOrder(tester, [
        _today,
        'Release 4',
        _yesterday,
        'Release 3',
        'Release 2',
        _older,
        'Release 1',
      ]);
      await app.stop(tester);
    });

    testWidgets('invent no heading for an empty list', (tester) async {
      useScreen(tester, const Size(400, 1200));
      final app = await _start(tester, module, DateTime(2026, 3, 10, 9));
      await openHistoryTab(tester);

      expect(find.textContaining('Today'), findsNothing);
      expect(find.textContaining('Yesterday'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('are rebuilt when a filter changes the events', (tester) async {
      useScreen(tester, const Size(400, 2400));
      module.controlledOf('Cellar').pages = [
        [
          grab(3, at: _local(3, 10, 8)),
          grab(2, at: _local(3, 9, 8), type: HistoryEventType.failed),
          grab(1, at: _local(3, 3, 8)),
        ],
      ];
      final app = await _start(tester, module, DateTime(2026, 3, 10, 9));
      await openHistoryTab(tester);
      expect(find.text(_today), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Download failed'));
      await step(tester);

      expect(find.text(_today), findsNothing);
      expect(find.text(_older), findsNothing);
      expect(find.text(_yesterday), findsOneWidget);
      await app.stop(tester);
    });

    for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (320.0, 3.0)]) {
      testWidgets('stay readable at $width dp and ${scale * 100}% text '
          'in every theme', (tester) async {
        useScreenSize(tester, width, 800);
        module.of('Cellar').pages = [
          [grab(2, at: _local(3, 10, 8)), grab(1, at: _local(3, 9, 8))],
        ];
        final app = await _start(tester, module, DateTime(2026, 3, 10, 9));
        await openHistoryTab(tester);
        useTextScale(tester, scale);
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text(_today),
          200,
          scrollable: find.descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byType(Scrollable),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text(_today), findsOneWidget);
        await expectAccessibleThroughout(tester);
        await app.stop(tester);
      });
    }
  });

  group('blocklist day headings', () {
    testWidgets('group entries by day with the time on each row', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 2400));
      module.of('Cellar').blocked = [
        [
          blocked(3, at: _local(3, 10, 8)),
          blocked(2, at: _local(3, 9, 23, 30)),
          blocked(1, at: _local(3, 3, 10)),
        ],
      ];
      final app = await _start(tester, module, DateTime(2026, 3, 10, 9));
      await openBlocklist(tester);

      _inOrder(tester, [
        _today,
        'Release 3',
        _yesterday,
        'Release 2',
        _older,
        'Release 1',
      ]);
      expect(find.text('11:30 PM'), findsOneWidget);
      expect(find.textContaining('March'), findsNWidgets(3));
      expect(
        find.bySemanticsLabel(RegExp('Monday, March 9, 2026, 11:30 PM')),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text(_yesterday)),
        isSemantics(label: _yesterday, isHeader: true),
      );
      await app.stop(tester);
    });

    testWidgets('add no second heading at the seam of older entries', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 2400));
      module.of('Cellar').blocked = [
        [blocked(3, at: _local(3, 9, 20))],
        [blocked(2, at: _local(3, 9, 8)), blocked(1, at: _local(3, 3, 10))],
      ];
      final app = await _start(tester, module, DateTime(2026, 3, 10, 9));
      await openBlocklist(tester);

      await tester.tap(find.text('Show older entries'));
      await step(tester);

      expect(find.text(_yesterday), findsOneWidget);
      expect(find.text(_older), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('carry only the date when relative dates are off', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 2400));
      module.of('Cellar').blocked = [
        [blocked(1, at: _local(3, 10, 8))],
      ];
      final app = await _start(
        tester,
        module,
        DateTime(2026, 3, 10, 9),
        relative: false,
      );
      await openBlocklist(tester);

      expect(find.text('Tuesday, March 10, 2026'), findsOneWidget);
      expect(find.textContaining('Today'), findsNothing);
      await app.stop(tester);
    });
  });
}
