library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'manage_test.dart'
    show
        ManagedLibrary,
        app,
        button,
        choose,
        commandsOf,
        enabled,
        FakeCommands,
        libraries,
        module,
        navigatorOf,
        options,
        start,
        tap;

Artist _artist(
  String instance, {
  MonitorNewItems monitorNewItems = MonitorNewItems.all,
}) => Artist(
  ref: ItemRef(instanceId: instance, kind: MediaKind.artist, remoteId: 1),
  title: 'Example Artist',
  sortTitle: 'example artist',
  monitored: true,
  state: ItemState.downloaded,
  qualityProfileId: 1,
  tagIds: const {5},
  monitorNewItems: monitorNewItems,
);

Future<String> _open(
  WidgetTester tester, {
  MonitorNewItems monitorNewItems = MonitorNewItems.all,
}) async {
  libraries.clear();
  commandsOf.clear();
  final library = libraries['Music'] = ManagedLibrary(
    itemKind: MediaKind.artist,
    serverOptions: options,
  );
  commandsOf['Music'] = FakeCommands();
  final id = await app.add(module, 'Music');
  library.items = [_artist(id, monitorNewItems: monitorNewItems)];
  await app.pump(tester);
  navigatorOf(id)
      .openEdit(ItemRef(instanceId: id, kind: MediaKind.artist, remoteId: 1))
      .ignore();
  await tester.pumpAndSettle();
  return id;
}

void main() {
  group('editing an artist', () {
    testWidgets('offers what to do with new albums', (tester) async {
      await start(tester);
      await _open(tester);

      expect(
        find.widgetWithText(InputDecorator, 'Monitor new albums'),
        findsOneWidget,
      );
      expect(find.text('Monitor new seasons'), findsNothing);
      expect(find.text('All new albums'), findsOneWidget);
      expect(enabled(tester, 'Save changes'), isFalse);
      await app.stop(tester);
    });

    for (final (label, choice) in [
      ('No new albums', MonitorNewItems.none),
      ('Only newer albums', MonitorNewItems.newOnes),
    ]) {
      testWidgets('sends $label and nothing else', (tester) async {
        await start(tester);
        await _open(tester);

        await choose(tester, 'Monitor new albums', label);
        await tap(tester, button('Save changes'));

        final (_, changes) = libraries['Music']!.edits.single;
        expect(changes.monitorNewItems, choice);
        expect(changes.monitored, isNull);
        expect(changes.qualityProfileId, isNull);
        expect(changes.metadataProfileId, isNull);
        expect(changes.tagIds, isNull);
        await app.stop(tester);
      });
    }

    testWidgets('shows a choice of new that the server holds', (tester) async {
      await start(tester);
      await _open(tester, monitorNewItems: MonitorNewItems.newOnes);

      expect(find.text('Only newer albums'), findsOneWidget);
      expect(enabled(tester, 'Save changes'), isFalse);
      await app.stop(tester);
    });

    testWidgets('does not offer a choice the server does not have', (
      tester,
    ) async {
      await start(tester);
      await _open(tester, monitorNewItems: MonitorNewItems.unknown);

      expect(find.text('Monitor new albums'), findsNothing);
      await app.stop(tester);
    });

    for (final trueBlack in [false, true]) {
      testWidgets('is readable at 320 dp and twice the text size'
          '${trueBlack ? ' in true black' : ''}', (tester) async {
        await start(tester);
        await app.services.preferences.setTrueBlack(trueBlack);
        await _open(tester, monitorNewItems: MonitorNewItems.newOnes);
        useScreenSize(tester, narrowWidth, 640);
        useTextScale(tester, largestTextScale);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await expectAccessibleThroughout(tester);
        await app.stop(tester);
      });
    }
  });
}
