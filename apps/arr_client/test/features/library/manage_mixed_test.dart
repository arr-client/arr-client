library;

import 'dart:async';

import 'package:arr_client/features/library/library_source.dart';
import 'package:arr_client/features/library/library_view_body.dart';
import 'package:arr_client/features/library/manage/bulk_dispatch.dart'
    show selectionAfterSent;
import 'package:arr_client/features/library/manage/selection_actions.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import 'manage_test.dart'
    show
        addServer,
        app,
        button,
        choose,
        libraries,
        openSelection,
        options,
        start,
        tap;

class _Run {
  final sent = <Set<ItemRef>>[];
}

Future<_Run> _edit(
  WidgetTester tester,
  List<String> names, {
  List<LibraryItem>? only,
}) async {
  final scope = app.services.registry.scope!;
  final sources = [
    for (final name in names)
      LibrarySource(
        active: scope.instances.firstWhere((i) => i.instance.name == name),
        options: options,
      ),
  ];
  final items = only ?? [for (final name in names) ...libraries[name]!.items];
  final run = _Run();
  final element = tester.element(find.byType(LibraryViewBody));
  unawaited(
    editSelection(
      element,
      element as WidgetRef,
      sources,
      items,
      onSending: () {},
      onSent: run.sent.add,
    ),
  );
  await tester.pumpAndSettle();
  return run;
}

Future<void> _review(WidgetTester tester) async {
  await choose(tester, 'Monitoring', 'Monitor');
  await tap(tester, button('Review changes'));
}

void main() {
  group('the selection after a send', () {
    ItemRef ref(String instance, int id) =>
        ItemRef(instanceId: instance, kind: MediaKind.series, remoteId: id);

    test('keeps the titles of a service that was not accepted', () {
      final selected = {ref('a', 1), ref('a', 2), ref('b', 1)};

      expect(selectionAfterSent(selected, {ref('a', 1), ref('a', 2)}), {
        ref('b', 1),
      });
      expect(selectionAfterSent(selected, {ref('b', 1)}), {
        ref('a', 1),
        ref('a', 2),
      });
      expect(selectionAfterSent(selected, <ItemRef>{}), selected);
    });

    test('ends the selection when every title was accepted', () {
      final selected = {ref('a', 1), ref('b', 1)};

      expect(selectionAfterSent(selected, selected), isNull);
      expect(selectionAfterSent(null, {ref('a', 1)}), isNull);
    });
  });

  group('a selection of titles of several services', () {
    testWidgets('says how many titles each service gets, then sends one '
        'request per service', (tester) async {
      await start(tester);
      final attic = await addServer('Attic', ['Alpha', 'Beta']);
      final lounge = await addServer('Lounge', ['Gamma'], first: 3);
      await openSelection(tester);
      final run = await _edit(tester, ['Attic', 'Lounge']);

      expect(find.text('Edit 3 titles on Attic, Lounge'), findsOneWidget);
      expect(find.textContaining('differ per service'), findsOneWidget);
      expect(find.text('Quality profile'), findsNothing);
      await _review(tester);

      expect(find.text('Change 3 titles?'), findsOneWidget);
      expect(
        find.textContaining('2 titles on Attic\n1 title on Lounge'),
        findsOneWidget,
      );
      expect(libraries['Attic']!.bulkEdits, isEmpty);
      expect(libraries['Lounge']!.bulkEdits, isEmpty);
      await tap(tester, button('Change 3 titles'));

      final (atticRefs, _) = libraries['Attic']!.bulkEdits.single;
      final (loungeRefs, _) = libraries['Lounge']!.bulkEdits.single;
      expect(atticRefs.map((ref) => ref.instanceId).toSet(), {attic});
      expect(atticRefs, hasLength(2));
      expect(loungeRefs.single.instanceId, lounge);
      expect(
        find.textContaining('Attic accepted the change to 2 titles.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Lounge accepted the change to 1 title.'),
        findsOneWidget,
      );
      expect(run.sent.single, hasLength(3));
      await app.stop(tester);
    });

    testWidgets('names which service refused and keeps its titles '
        'selected', (tester) async {
      await start(tester);
      await addServer('Attic', ['Alpha']);
      await addServer('Lounge', ['Gamma'], first: 3);
      libraries['Lounge']!.writeFailure = const Forbidden();
      await openSelection(tester);
      final run = await _edit(tester, ['Attic', 'Lounge']);
      await _review(tester);
      await tap(tester, button('Change 2 titles'));

      expect(libraries['Attic']!.bulkEdits, hasLength(1));
      expect(libraries['Lounge']!.bulkEdits, hasLength(1));
      expect(find.text('Some services did not accept the change'), findsOne);
      expect(
        find.textContaining('Attic accepted the change to 1 title.'),
        findsOneWidget,
      );
      expect(find.text('1 title was not changed'), findsOneWidget);
      expect(find.textContaining('Lounge:'), findsOneWidget);
      expect(find.text('Gamma (2000)'), findsOneWidget);
      expect(run.sent.single.map((ref) => ref.remoteId), [1]);
      await app.stop(tester);
    });

    testWidgets('does not send again after an unknown outcome and reads '
        'the library', (tester) async {
      await start(tester);
      await addServer('Attic', ['Alpha']);
      await addServer('Lounge', ['Gamma'], first: 3);
      libraries['Lounge']!.writeFailure = const OutcomeUnknown();
      await openSelection(tester);
      final listed = libraries['Lounge']!.listed;
      await _edit(tester, ['Attic', 'Lounge']);
      await _review(tester);
      await tap(tester, button('Change 2 titles'));

      expect(libraries['Lounge']!.bulkEdits, hasLength(1));
      expect(find.text('1 title may not have been changed'), findsOne);
      expect(libraries['Lounge']!.listed, greaterThan(listed));
      await app.stop(tester);
    });

    for (final brightness in Brightness.values) {
      testWidgets('is accessible and fits 320 dp at 200% text, $brightness', (
        tester,
      ) async {
        tester.platformDispatcher
          ..textScaleFactorTestValue = 2
          ..platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await start(tester, const Size(320, 640));
        await addServer('Attic', ['Alpha']);
        await addServer('Lounge', ['Gamma'], first: 3);
        libraries['Lounge']!.writeFailure = const Forbidden();
        await openSelection(tester);
        final semantics = tester.ensureSemantics();

        Future<void> check() async {
          expect(tester.takeException(), isNull);
          await expectAccessibleThroughout(tester);
        }

        await _edit(tester, ['Attic', 'Lounge']);
        await check();
        await _review(tester);
        await check();
        await tap(tester, button('Change 2 titles'));
        await check();
        semantics.dispose();
        await app.stop(tester);
      });
    }
  });
}
