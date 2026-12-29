library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/empty_state_checks.dart'
    hide buttonLabelled, expectButtonAtLeast48;
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import '../library/empty_support.dart';
import 'support.dart';

const _discover = 'Discover music';

class _Tab {
  const _Tab(this.name, this.tab, this.fresh, this.stale);

  final String name;
  final String? tab;
  final String fresh;
  final String stale;
}

const _tabs = [
  _Tab(
    'missing',
    null,
    'Nothing is missing.',
    'Nothing was missing when this was last read.',
  ),
  _Tab(
    'cutoff unmet',
    'Could look better',
    'Nothing could look better.',
    'Nothing could look better when this was last read.',
  ),
];

Future<void> _go(WidgetTester tester, _Tab tab, {bool settle = true}) async {
  if (tab.tab == null) return;
  await tester.drag(find.byType(TabBarView), const Offset(-300, 0));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

Future<void> _refresh(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Refresh'));
  await tester.pumpAndSettle();
}

void main() {
  for (final tab in _tabs) {
    group('an empty ${tab.name} list', () {
      testWidgets('says so with an icon and offers Discover', (tester) async {
        final wanted = await WantedHarness.start(
          tester,
          names: ['Films'],
          discover: true,
        );
        await wanted.pump(tester);
        await _go(tester, tab);

        expect(find.text(tab.fresh), findsOneWidget);
        expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
        expect(buttonLabelled(_discover), findsOneWidget);
        expectButtonAtLeast48(tester, _discover);
        expectButtonsBelowWords(tester, tab.fresh, [_discover]);
        expectColourNotAlone(tester);
        await wanted.stop(tester);
      });

      testWidgets('offers no Discover where the service has none', (
        tester,
      ) async {
        final wanted = await WantedHarness.start(tester, names: ['Films']);
        await wanted.pump(tester);
        await _go(tester, tab);

        expect(find.text(tab.fresh), findsOneWidget);
        expect(find.byType(FilledButton), findsNothing);
        expect(buttonLabelled(_discover), findsNothing);
        await wanted.stop(tester);
      });

      testWidgets('Discover opens the discovery of that service', (
        tester,
      ) async {
        final wanted = await WantedHarness.start(
          tester,
          names: ['Films'],
          discover: true,
        );
        await wanted.pump(tester);
        await _go(tester, tab);

        await tester.tap(buttonLabelled(_discover));
        await tester.pumpAndSettle();

        expect(find.text('discover ${wanted.ids['Films']}'), findsOneWidget);
        await wanted.stop(tester);
      });

      testWidgets('two services each get their own words and Discover', (
        tester,
      ) async {
        final wanted = await WantedHarness.start(tester, discover: true);
        await wanted.pump(tester);
        await _go(tester, tab);

        expect(find.text(tab.fresh), findsNWidgets(2));
        expect(buttonLabelled(_discover), findsNWidgets(2));
        await wanted.stop(tester);
      });

      testWidgets('the buttons come before the words above 1.0 text', (
        tester,
      ) async {
        final wanted = await WantedHarness.start(
          tester,
          names: ['Films'],
          discover: true,
          size: const Size(400, 1600),
        );
        await wanted.pump(tester, textScale: 1.05);
        await _go(tester, tab);

        expectButtonsAboveWords(tester, tab.fresh, [_discover]);
        await wanted.stop(tester);
      });

      testWidgets('an old empty read says only that, with no invitation', (
        tester,
      ) async {
        final wanted = await WantedHarness.start(
          tester,
          names: ['Films'],
          discover: true,
        );
        await wanted.pump(tester);
        await _go(tester, tab);
        wanted.server('Films').failure = const Unreachable();
        await _refresh(tester);

        expect(find.byType(StaleNotice), findsOneWidget);
        expect(find.text(tab.stale), findsOneWidget);
        expect(find.text(tab.fresh), findsNothing);
        expect(buttonLabelled(_discover), findsNothing);
        await wanted.stop(tester);
      });

      testWidgets('a read that is loading is no empty state', (tester) async {
        final wanted = await WantedHarness.start(
          tester,
          names: ['Films'],
          discover: true,
        );
        final held = Completer<void>();
        wanted.server('Films').held = held;
        await wanted.pump(tester, settle: false);
        await _go(tester, tab, settle: false);

        expect(find.text(tab.fresh), findsNothing);
        expect(find.text(tab.stale), findsNothing);
        expect(buttonLabelled(_discover), findsNothing);
        held.complete();
        await tester.pumpAndSettle();
        expect(find.text(tab.fresh), findsOneWidget);
        await wanted.stop(tester);
      });

      testWidgets('a failed read is no empty state', (tester) async {
        final wanted = await WantedHarness.start(
          tester,
          names: ['Films'],
          discover: true,
        );
        wanted.server('Films').failure = const Unreachable();
        await wanted.pump(tester);
        await _go(tester, tab);

        expect(find.text(tab.fresh), findsNothing);
        expect(find.text(tab.stale), findsNothing);
        expect(buttonLabelled(_discover), findsNothing);
        expect(find.text('Retry'), findsOneWidget);
        await wanted.stop(tester);
      });

      group('at 320 dp', () {
        for (final scale in emptyTextScales) {
          testWidgets('fits at $scale times text in every theme', (
            tester,
          ) async {
            final semantics = tester.ensureSemantics();
            final wanted = await WantedHarness.start(
              tester,
              names: ['Films'],
              discover: true,
              size: const Size(narrowWidth, 640),
            );
            await wanted.pump(tester, textScale: scale);
            await _go(tester, tab);

            expectTextFits(find.text(tab.fresh));
            await tester.ensureVisible(buttonLabelled(_discover));
            await tester.pumpAndSettle();
            expectButtonOnScreen(
              tester,
              _discover,
              const Size(narrowWidth, 640),
            );
            expectButtonAtLeast48(tester, _discover);
            expectTextFits(find.text(_discover));
            await expectAccessible(tester);
            semantics.dispose();
            await wanted.stop(tester);
          });
        }
      });
    });
  }

  testWidgets('a list with items shows no empty state', (tester) async {
    final wanted = await WantedHarness.start(
      tester,
      names: ['Films'],
      discover: true,
    );
    wanted.server('Films').missing = [
      [wanted.movie('Films', 1)],
    ];
    await wanted.pump(tester);

    expect(find.text('Film 1'), findsOneWidget);
    expect(find.text('Nothing is missing.'), findsNothing);
    expect(buttonLabelled(_discover), findsNothing);
    await wanted.stop(tester);
  });
}
