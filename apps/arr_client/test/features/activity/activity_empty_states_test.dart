library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/empty_state_checks.dart'
    hide buttonLabelled, expectButtonAtLeast48;
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';
import '../library/empty_support.dart';
import 'history/support.dart';
import 'queue/support.dart';

const _discover = 'Discover shows';
const _interval = Duration(seconds: 4);

class _Queues extends QueueModule {
  _Queues({
    this.discoverable = true,
    this.music = false,
    this.withLibrary = false,
  });

  final bool discoverable;

  final bool music;

  final bool withLibrary;

  @override
  Set<CapabilityKind> get offers => {
    ...super.offers,
    if (discoverable) CapabilityKind.calendar,
    if (withLibrary) CapabilityKind.library,
  };

  @override
  ModuleCategory get category =>
      music ? ModuleCategory.music : ModuleCategory.series;
}

class _Feeds extends ActivityModule {
  _Feeds({super.controlled, this.discoverable = true});

  final bool discoverable;

  @override
  Set<CapabilityKind> get offers => {
    ...super.offers,
    if (discoverable) CapabilityKind.calendar,
  };

  @override
  ModuleCategory get category => ModuleCategory.series;
}

Future<(TestApp, String)> _start(
  WidgetTester tester,
  ServiceModule module, {
  Size size = const Size(400, 900),
  bool seerr = true,
}) async {
  useScreen(tester, size);
  final other = seerrModule();
  final app = await TestApp.start(tester, modules: [module, other]);
  final id = await app.add(module as FakeModule, 'Films');
  if (seerr) await app.add(other, 'Seerr');
  await app.pump(tester);
  return (app, id);
}

Future<void> _history(WidgetTester tester) async {
  await tester.drag(find.byType(TabBarView), const Offset(-300, 0));
  await step(tester);
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('an empty queue', () {
    const words = 'Nothing is downloading.';
    const stale = 'Nothing was downloading when this was last read.';

    Future<(TestApp, String, _Queues)> start(
      WidgetTester tester, {
      Size size = const Size(400, 900),
      bool seerr = true,
      bool discoverable = true,
      double scale = 1,
    }) async {
      if (scale != 1) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      }
      final module = _Queues(discoverable: discoverable);
      final (app, id) = await _start(tester, module, size: size, seerr: seerr);
      await go(tester, 'Activity');
      return (app, id, module);
    }

    testWidgets('says nothing is downloading, with an icon and Discover', (
      tester,
    ) async {
      final (app, _, _) = await start(tester);

      expect(find.text(words), findsOneWidget);
      expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
      expect(buttonLabelled(_discover), findsOneWidget);
      expectButtonAtLeast48(tester, _discover);
      expectButtonsBelowWords(tester, words, [_discover]);
      expectColourNotAlone(tester);
      await app.stop(tester);
    });

    testWidgets('offers no Discover where the service has none', (
      tester,
    ) async {
      final (app, _, _) = await start(tester, discoverable: false);

      expect(find.text(words), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      await app.stop(tester);
    });

    testWidgets('offers no Discover without a Seerr', (tester) async {
      final (app, _, _) = await start(tester, seerr: false);

      expect(find.text(words), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      await app.stop(tester);
    });

    for (final withLibrary in [false, true]) {
      testWidgets(
        'a music service ${withLibrary ? 'with' : 'without'} a library '
        '${withLibrary ? 'offers' : 'is offered no'} Discover',
        (tester) async {
          useScreen(tester, const Size(400, 900));
          final module = _Queues(music: true, withLibrary: withLibrary);
          final app = await TestApp.start(tester, modules: [module]);
          await app.add(module, 'Films');
          await app.pump(tester);
          await go(tester, 'Activity');

          expect(find.text(words), findsOneWidget);
          expect(
            buttonLabelled('Discover music'),
            withLibrary ? findsOneWidget : findsNothing,
          );
          await app.stop(tester);
        },
      );
    }

    testWidgets('Discover opens the discovery of the service', (tester) async {
      final (app, id, _) = await start(tester);

      await tester.tap(buttonLabelled(_discover));
      await step(tester);

      expect(locationOf(tester), '/service/$id/discover');
      await app.stop(tester);
    });

    testWidgets('the buttons come before the words above 1.0 text', (
      tester,
    ) async {
      final (app, _, _) = await start(
        tester,
        size: const Size(400, 1600),
        scale: 1.05,
      );

      expectButtonsAboveWords(tester, words, [_discover]);
      await app.stop(tester);
    });

    testWidgets('an old empty read says only that, with no invitation', (
      tester,
    ) async {
      final (app, _, module) = await start(tester);
      module.of('Films').failure = const Unreachable();
      await tester.pump(_interval);
      await step(tester);

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(stale), findsOneWidget);
      expect(find.text(words), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a read that is loading is no empty state', (tester) async {
      useScreen(tester, const Size(400, 900));
      final module = _Queues();
      module.of('Films').readGate = Completer<void>();
      final other = seerrModule();
      final app = await TestApp.start(tester, modules: [module, other]);
      await app.add(module, 'Films');
      await app.add(other, 'Seerr');
      await app.pump(tester);
      await go(tester, 'Activity');

      expect(find.text(words), findsNothing);
      expect(find.text(stale), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      module.of('Films').readGate!.complete();
      await step(tester);
      expect(find.text(words), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('a failed read is no empty state', (tester) async {
      useScreen(tester, const Size(400, 900));
      final module = _Queues();
      module.of('Films').failure = const Unreachable();
      final other = seerrModule();
      final app = await TestApp.start(tester, modules: [module, other]);
      await app.add(module, 'Films');
      await app.add(other, 'Seerr');
      await app.pump(tester);
      await go(tester, 'Activity');

      expect(find.text(words), findsNothing);
      expect(find.text(stale), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('a queue with entries shows no empty state', (tester) async {
      useScreen(tester, const Size(400, 900));
      final module = _Queues();
      module.of('Films').items = [entry(1, 'A film')];
      final other = seerrModule();
      final app = await TestApp.start(tester, modules: [module, other]);
      await app.add(module, 'Films');
      await app.add(other, 'Seerr');
      await app.pump(tester);
      await go(tester, 'Activity');

      expect(find.text('A film'), findsOneWidget);
      expect(find.text(words), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      await app.stop(tester);
    });

    group('at 320 dp', () {
      for (final scale in emptyTextScales) {
        testWidgets('fits at $scale times text in every theme', (tester) async {
          final semantics = tester.ensureSemantics();
          final (app, _, _) = await start(
            tester,
            size: const Size(narrowWidth, 640),
            scale: scale,
          );

          expectTextFits(find.text(words));
          await tester.ensureVisible(buttonLabelled(_discover));
          await step(tester);
          expectButtonOnScreen(tester, _discover, const Size(narrowWidth, 640));
          expectButtonAtLeast48(tester, _discover);
          expectTextFits(find.text(_discover));
          await expectAccessible(tester);
          semantics.dispose();
          await app.stop(tester);
        });
      }
    });
  });

  group('an empty history', () {
    const words = 'Nothing has happened yet.';
    const stale = 'No history was listed when it was last read.';
    const filtered = 'No event fits the filters.';
    const filteredStale =
        'No event in the history as last read fits the filters.';

    Future<(TestApp, _Feeds)> start(
      WidgetTester tester, {
      Size size = const Size(400, 900),
      bool seerr = true,
      bool discoverable = true,
      double scale = 1,
      Set<String> controlled = const {},
    }) async {
      if (scale != 1) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      }
      final module = _Feeds(controlled: controlled, discoverable: discoverable);
      final (app, _) = await _start(tester, module, size: size, seerr: seerr);
      await go(tester, 'Activity');
      await _history(tester);
      return (app, module);
    }

    testWidgets('says nothing has happened, with an icon and Discover', (
      tester,
    ) async {
      final (app, _) = await start(tester);

      expect(find.text(words), findsOneWidget);
      expect(find.byIcon(Icons.history), findsWidgets);
      expect(buttonLabelled(_discover), findsOneWidget);
      expectButtonAtLeast48(tester, _discover);
      expectButtonsBelowWords(tester, words, [_discover]);
      expectColourNotAlone(tester);
      await app.stop(tester);
    });

    testWidgets('offers no Discover where the service has none', (
      tester,
    ) async {
      final (app, _) = await start(tester, discoverable: false);

      expect(find.text(words), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      await app.stop(tester);
    });

    testWidgets('Discover opens the discovery of the service', (tester) async {
      final (app, _) = await start(tester);

      await tester.tap(buttonLabelled(_discover));
      await step(tester);

      expect(locationOf(tester), startsWith('/service/'));
      expect(locationOf(tester), endsWith('/discover'));
      await app.stop(tester);
    });

    testWidgets('the buttons come before the words above 1.0 text', (
      tester,
    ) async {
      final (app, _) = await start(
        tester,
        size: const Size(400, 1600),
        scale: 1.05,
      );

      expectButtonsAboveWords(tester, words, [_discover]);
      await app.stop(tester);
    });

    testWidgets('an old empty read says only that, with no invitation', (
      tester,
    ) async {
      final (app, module) = await start(tester);
      module.of('Films').failure = const Unreachable();
      await tester.tap(find.byTooltip('Refresh the history'));
      await step(tester);

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(stale), findsOneWidget);
      expect(find.text(words), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      await app.stop(tester);
    });

    testWidgets('a read that is loading is no empty state', (tester) async {
      useScreen(tester, const Size(400, 900));
      final module = _Feeds();
      module.of('Films').readGate = Completer<void>();
      final other = seerrModule();
      final app = await TestApp.start(tester, modules: [module, other]);
      await app.add(module, 'Films');
      await app.add(other, 'Seerr');
      await app.pump(tester);
      await go(tester, 'Activity');
      await _history(tester);

      expect(find.text(words), findsNothing);
      expect(find.text(stale), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      module.of('Films').readGate!.complete();
      await step(tester);
      expect(find.text(words), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('a failed read is no empty state', (tester) async {
      useScreen(tester, const Size(400, 900));
      final module = _Feeds();
      module.of('Films').failure = const Unreachable();
      final other = seerrModule();
      final app = await TestApp.start(tester, modules: [module, other]);
      await app.add(module, 'Films');
      await app.add(other, 'Seerr');
      await app.pump(tester);
      await go(tester, 'Activity');
      await _history(tester);

      expect(find.text(words), findsNothing);
      expect(find.text(stale), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      expect(find.text('Retry'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('filters that fit nothing say so, with no Discover', (
      tester,
    ) async {
      final (app, module) = await start(tester, controlled: {'Films'});
      module.controlledOf('Films').pages = [
        [grab(1)],
      ];
      await tester.tap(find.byTooltip('Refresh the history'));
      await step(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Download ignored'));
      await step(tester);

      expect(find.text(filtered), findsOneWidget);
      expect(find.byIcon(Icons.filter_list_off), findsOneWidget);
      expect(find.text(words), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      await app.stop(tester);
    });

    testWidgets('filters on an old list say that it is the last read', (
      tester,
    ) async {
      final (app, module) = await start(tester, controlled: {'Films'});
      module.controlledOf('Films').pages = [
        [grab(1)],
      ];
      await tester.tap(find.byTooltip('Refresh the history'));
      await step(tester);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Download ignored'));
      await step(tester);
      module.of('Films').failure = const Unreachable();
      await tester.tap(find.byTooltip('Refresh the history'));
      await step(tester);

      expect(find.text(filteredStale), findsOneWidget);
      expect(find.text(filtered), findsNothing);
      expect(find.text(words), findsNothing);
      await app.stop(tester);
    });

    testWidgets('an empty first page with older ones to read is not empty', (
      tester,
    ) async {
      useScreen(tester, const Size(400, 900));
      final module = _Feeds();
      module.of('Films').pages = [
        [],
        [grab(1)],
      ];
      final other = seerrModule();
      final app = await TestApp.start(tester, modules: [module, other]);
      await app.add(module, 'Films');
      await app.add(other, 'Seerr');
      await app.pump(tester);
      await go(tester, 'Activity');
      await _history(tester);

      expect(find.text(words), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      expect(find.text('Show older events'), findsOneWidget);
      await app.stop(tester);
    });

    testWidgets('a history with events shows no empty state', (tester) async {
      useScreen(tester, const Size(400, 900));
      final module = _Feeds();
      module.of('Films').pages = [
        [grab(1)],
      ];
      final other = seerrModule();
      final app = await TestApp.start(tester, modules: [module, other]);
      await app.add(module, 'Films');
      await app.add(other, 'Seerr');
      await app.pump(tester);
      await go(tester, 'Activity');
      await _history(tester);

      expect(find.text('Release 1'), findsOneWidget);
      expect(find.text(words), findsNothing);
      expect(buttonLabelled(_discover), findsNothing);
      await app.stop(tester);
    });

    group('at 320 dp', () {
      for (final scale in emptyTextScales) {
        testWidgets('fits at $scale times text in every theme', (tester) async {
          final semantics = tester.ensureSemantics();
          final (app, _) = await start(
            tester,
            size: const Size(narrowWidth, 640),
            scale: scale,
          );

          expectTextFits(find.text(words));
          await tester.ensureVisible(buttonLabelled(_discover));
          await step(tester);
          expectButtonOnScreen(tester, _discover, const Size(narrowWidth, 640));
          expectButtonAtLeast48(tester, _discover);
          expectTextFits(find.text(_discover));
          await expectAccessible(tester);
          semantics.dispose();
          await app.stop(tester);
        });
      }
    });
  });
}
