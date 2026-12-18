import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

const _route = ModuleRoute(instanceId: instanceId, path: 'lidarr/artists/1');

const _warning =
    'New albums will not be monitored, so they will not reach '
    'Wanted.';

void main() {
  late FakeLidarr server;
  late Screens screens;

  setUp(() {
    server = named(FakeLidarr());
    keepQueue(server, const {});
    screens = Screens(server: server);
  });

  Map<String, Object?> artist() => byId(server.artists, 1);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Finder fact(String text) => find.bySemanticsLabel(text);

  group('the new albums fact of the artist page, on an edited copy of a recorded fixture', () {
    for (final (wire, word) in [
      ('all', 'All new albums'),
      ('new', 'Only newer albums'),
    ]) {
      testWidgets('says $word in plain text for $wire', (tester) async {
        phone(tester);
        final handle = tester.ensureSemantics();
        artist()['monitorNewItems'] = wire;
        await screens.open(tester, _route);

        expect(find.text('New albums'), findsOneWidget);
        expect(find.text(word), findsOneWidget);
        expect(fact('New albums: $word'), findsOneWidget);
        expect(find.text(_warning), findsNothing);
        expect(
          find.descendant(
            of: find.byType(NewItemsFact),
            matching: find.byIcon(Icons.warning_amber),
          ),
          findsNothing,
        );
        expect(find.text('Edit artist'), findsNothing);
        handle.dispose();
      });
    }

    testWidgets('warns in orange with words and an icon for none', (
      tester,
    ) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      artist()['monitorNewItems'] = 'none';
      await screens.open(tester, _route);

      expect(find.text('New albums'), findsOneWidget);
      expect(find.text('No new albums'), findsOneWidget);
      expect(find.text(_warning), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NewItemsFact),
          matching: find.byIcon(Icons.warning_amber),
        ),
        findsOneWidget,
      );
      expect(
        fact('New albums: No new albums, warning. $_warning'),
        findsOneWidget,
      );
      final chip = tester.widget<StateChip>(
        find.widgetWithText(StateChip, 'No new albums'),
      );
      expect(chip.tone.accent, ItemStateColors.light.needsAttention.accent);
      handle.dispose();
    });

    testWidgets('says it was not read when the server sends no value', (
      tester,
    ) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      artist().remove('monitorNewItems');
      await screens.open(tester, _route);

      expect(find.text('New albums'), findsOneWidget);
      expect(find.text('Not read'), findsOneWidget);
      expect(find.text('All new albums'), findsNothing);
      expect(find.text('No new albums'), findsNothing);
      expect(find.text('Only newer albums'), findsNothing);
      expect(find.text(_warning), findsNothing);
      handle.dispose();
    });

    testWidgets('says it was not read for a word it does not know', (
      tester,
    ) async {
      phone(tester);
      artist()['monitorNewItems'] = 'something';
      await screens.open(tester, _route);

      expect(find.text('Not read'), findsOneWidget);
    });

    testWidgets('opens the edit sheet and shows the new value after it', (
      tester,
    ) async {
      phone(tester);
      artist()['monitorNewItems'] = 'none';
      await screens.open(tester, _route);

      await tester.tap(find.text('Edit artist'));
      await tester.pump();
      expect(screens.navigator.opened, [('edit', artistRef(1))]);

      artist()['monitorNewItems'] = 'all';
      screens.navigator.closed.complete();
      await tester.pumpAndSettle();

      expect(find.text('All new albums'), findsOneWidget);
      expect(find.text('No new albums'), findsNothing);
      expect(find.text(_warning), findsNothing);
      expect(find.text('Edit artist'), findsNothing);
    });

    testWidgets('keeps the saved value and cannot be edited offline', (
      tester,
    ) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      artist()['monitorNewItems'] = 'none';
      await screens.open(tester, _route);
      server.goOffline();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 300));
      await tester.pump();
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.text('No new albums'), findsOneWidget);
      expect(find.byType(StaleNotice), findsOneWidget);
      final button = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Edit artist'),
      );
      expect(button.onPressed, isNull);
      handle.dispose();
    });

    for (final scale in [1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75, 3.0]) {
      testWidgets('fits and is reachable at 320 dp and ${scale * 100}%', (
        tester,
      ) async {
        useScreenSize(tester, narrowWidth, 640);
        useTextScale(tester, scale);
        final handle = tester.ensureSemantics();
        artist()['monitorNewItems'] = 'none';
        await screens.open(tester, _route, textScale: scale);
        await scrollTo(tester, find.text('Edit artist'));

        expect(tester.takeException(), isNull);
        expectTextFits(find.text(_warning));
        expectTextFits(find.text('No new albums'));
        expect(
          tester.getSize(find.widgetWithText(TextButton, 'Edit artist')).height,
          greaterThanOrEqualTo(48),
        );
        handle.dispose();
      });
    }

    for (final (label, trueBlack) in [
      ('light and dark', false),
      ('true black', true),
    ]) {
      testWidgets('is accessible in $label', (tester) async {
        useScreenSize(tester, narrowWidth, 640);
        useTextScale(tester, largestTextScale);
        final handle = tester.ensureSemantics();
        artist()['monitorNewItems'] = 'none';
        if (trueBlack) {
          screens.darkTheme = ArrTheme.dark(trueBlack: true);
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await screens.open(tester, _route, textScale: 2);
        await scrollTo(tester, find.text('Edit artist'));

        await expectAccessibleThroughout(
          tester,
          bothThemes: !trueBlack,
          pages: 80,
        );
        handle.dispose();
      });
    }
  });
}
