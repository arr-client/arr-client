import 'package:arr_client/app/lock/device_lock.dart';
import 'package:arr_client/features/settings/settings_heading.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';

import '../../app/navigation_test.dart' show open, usePhone;
import '../../app/support.dart';

const _groups = <(String, List<String>)>[
  ('Look', ['Theme', 'Dates and times', 'Artwork from public sites']),
  ('What the app tells you', ['Notifications', 'Service health']),
  ('Privacy and security', ['App lock', 'Lock after leaving']),
  (
    'Data and storage',
    [
      'Clear cached data',
      'People you follow',
      'Export and import',
      'Diagnostic log',
    ],
  ),
  ('This app', ['About']),
];

Future<TestApp> _settings(
  WidgetTester tester, {
  double width = 400,
  double height = 4000,
  double scale = 1,
  AppThemeMode themeMode = AppThemeMode.system,
}) async {
  usePhone(tester);
  useScreenSize(tester, width, height);
  useTextScale(tester, scale);
  final app = await TestApp.start(
    tester,
    themeMode: themeMode,
    deviceLock: FakeDeviceLock()..next = LockAnswer.passed,
  );
  await app.pump(tester);
  await open(tester, 'More');
  await _reveal(tester, find.text('Settings'));
  await tester.tap(find.text('Settings'));
  await tester.pumpAndSettle();
  final lock = find.widgetWithText(SwitchListTile, 'App lock');
  await _reveal(tester, lock);
  await tester.tap(lock);
  await tester.pumpAndSettle();
  return app;
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.drag(_list, const Offset(0, -200));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

final _list = find
    .byWidgetPredicate(
      (widget) => widget is Scrollable && widget.axis == Axis.vertical,
    )
    .last;

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void main() {
  testWidgets('the headings are there, in order, with each row under its own', (
    tester,
  ) async {
    final app = await _settings(tester);

    for (var i = 0; i < _groups.length; i++) {
      final (heading, rows) = _groups[i];
      expect(find.text(heading), findsOneWidget);
      final next = i + 1 < _groups.length ? _groups[i + 1].$1 : null;
      for (final row in rows) {
        expect(find.text(row), findsOneWidget, reason: row);
        expect(_top(tester, row), greaterThan(_top(tester, heading)));
        if (next != null) {
          expect(_top(tester, row), lessThan(_top(tester, next)));
        }
      }
      for (var j = 1; j < rows.length; j++) {
        expect(_top(tester, rows[j]), greaterThan(_top(tester, rows[j - 1])));
      }
    }
    expect(find.byType(SettingsHeading), findsNWidgets(_groups.length));
    expect(find.byType(Divider), findsNothing);
    await app.stop(tester);
  });

  testWidgets('every heading is a screen reader header, in reading order', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = await _settings(tester);

    final headers = <String>[];
    void visit(SemanticsNode node) {
      if (node.getSemanticsData().flagsCollection.isHeader) {
        headers.add(node.label);
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.getSemantics(find.byType(Scaffold).last));
    final named = [for (final (heading, _) in _groups) heading];
    expect(headers.where(named.contains).toList(), named);
    for (final heading in named) {
      expect(
        tester
            .getSemantics(find.text(heading))
            .getSemanticsData()
            .flagsCollection
            .isHeader,
        isTrue,
        reason: heading,
      );
    }
    semantics.dispose();
    await app.stop(tester);
  });

  for (final row in [
    'Notifications',
    'Service health',
    'Export and import',
    'Diagnostic log',
    'About',
  ]) {
    testWidgets('the $row row still opens its screen', (tester) async {
      final app = await _settings(tester);

      await tester.tap(find.text(row));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text(row)),
        findsOneWidget,
      );
      expect(find.text('Look'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Look'), findsOneWidget);
      await app.stop(tester);
    });
  }

  testWidgets('the cache row still asks before it clears', (tester) async {
    final app = await _settings(tester);

    await tester.tap(find.text('Clear cached data'));
    await tester.pumpAndSettle();

    expect(find.text('Clear cached data?'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('the lock delay row still offers the delays', (tester) async {
    final app = await _settings(tester);

    await tester.tap(find.text('Lock after leaving'));
    await tester.pumpAndSettle();

    expect(find.text('5 minutes'), findsWidgets);
    await app.stop(tester);
  });

  testWidgets('every row is at least 48 dp tall and wide', (tester) async {
    final app = await _settings(tester);

    final rows = find
        .byWidgetPredicate(
          (widget) =>
              widget is ListTile ||
              widget is SwitchListTile ||
              widget is RadioListTile,
        )
        .evaluate()
        .toList();
    expect(rows.length, greaterThanOrEqualTo(14));
    for (final row in rows) {
      final size = row.size!;
      expect(size.height, greaterThanOrEqualTo(48), reason: '$size');
      expect(size.width, greaterThanOrEqualTo(48), reason: '$size');
    }
    final tap = tester.getSize(
      find.descendant(
        of: find.widgetWithText(ListTile, 'About'),
        matching: find.byType(InkWell),
      ),
    );
    expect(tap.height, greaterThanOrEqualTo(48));
    await app.stop(tester);
  });

  for (final theme in ['light', 'dark', 'true black']) {
    for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
      testWidgets('at $scale times text on 320 dp in $theme nothing is cut', (
        tester,
      ) async {
        final app = await _settings(
          tester,
          width: 320,
          height: 640,
          scale: scale,
          themeMode: theme == 'light' ? AppThemeMode.light : AppThemeMode.dark,
        );
        if (theme == 'true black') {
          tester.state<ScrollableState>(_list).position.jumpTo(0);
          await tester.pumpAndSettle();
          await _reveal(tester, find.text('True black dark theme'));
          await tester.tap(find.text('True black dark theme'));
          await tester.pumpAndSettle();
        }

        final list = _list;
        tester.state<ScrollableState>(list).position.jumpTo(0);
        await tester.pumpAndSettle();
        final seen = <String>{};
        for (var page = 0; page < 200; page++) {
          expectTextFits(find.byType(Text));
          seen.addAll([
            for (final (heading, rows) in _groups)
              for (final name in [heading, ...rows])
                if (find.text(name).evaluate().isNotEmpty) name,
          ]);
          final before = tester.state<ScrollableState>(list).position.pixels;
          await tester.drag(list, const Offset(0, -200));
          await tester.pumpAndSettle();
          if (tester.state<ScrollableState>(list).position.pixels == before) {
            break;
          }
        }
        expect(seen, contains('This app'));
        expect(seen, contains('About'));
        expect(tester.takeException(), isNull);
        await app.stop(tester);
      });
    }
  }
}
