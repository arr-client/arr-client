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

Author _author(
  String instance, {
  MonitorNewItems monitorNewItems = MonitorNewItems.all,
}) => Author(
  ref: ItemRef(instanceId: instance, kind: MediaKind.author, remoteId: 1),
  title: 'Example Author',
  sortTitle: 'example author',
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
  final library = libraries['Books'] = ManagedLibrary(
    itemKind: MediaKind.author,
    serverOptions: options,
  );
  commandsOf['Books'] = FakeCommands();
  final id = await app.add(module, 'Books');
  library.items = [_author(id, monitorNewItems: monitorNewItems)];
  await app.pump(tester);
  navigatorOf(id)
      .openEdit(ItemRef(instanceId: id, kind: MediaKind.author, remoteId: 1))
      .ignore();
  await tester.pumpAndSettle();
  return id;
}

void main() {
  group('editing an author', () {
    testWidgets('offers what to do with new books', (tester) async {
      await start(tester);
      await _open(tester);

      expect(
        find.widgetWithText(InputDecorator, 'Monitor new books'),
        findsOneWidget,
      );
      expect(find.text('Monitor new albums'), findsNothing);
      expect(find.text('All new books'), findsOneWidget);
      expect(enabled(tester, 'Save changes'), isFalse);
      await app.stop(tester);
    });

    for (final (label, choice) in [
      ('No new books', MonitorNewItems.none),
      ('Only newer books', MonitorNewItems.newOnes),
    ]) {
      testWidgets('sends $label and nothing else', (tester) async {
        await start(tester);
        await _open(tester);

        await choose(tester, 'Monitor new books', label);
        await tap(tester, button('Save changes'));

        final (_, changes) = libraries['Books']!.edits.single;
        expect(changes.monitorNewItems, choice);
        expect(changes.monitored, isNull);
        expect(changes.qualityProfileId, isNull);
        expect(changes.metadataProfileId, isNull);
        expect(changes.tagIds, isNull);
        await app.stop(tester);
      });
    }

    testWidgets('does not offer a choice the server does not have', (
      tester,
    ) async {
      await start(tester);
      await _open(tester, monitorNewItems: MonitorNewItems.unknown);

      expect(find.text('Monitor new books'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('is readable at 320 dp and twice the text size', (
      tester,
    ) async {
      await start(tester);
      await _open(tester, monitorNewItems: MonitorNewItems.newOnes);
      useScreenSize(tester, narrowWidth, 640);
      useTextScale(tester, largestTextScale);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester);
      await app.stop(tester);
    });
  });
}
