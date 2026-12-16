library;

import 'dart:async';

import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../server_commands/support.dart';
import 'calendar_screen_test.dart' show noon;
import 'calendar_status_test.dart' show slotOf;
import 'support.dart';

class _Searches extends FakeLibraryCommands {
  final searched = <List<MediaTarget>>[];

  Result<Command, ServiceFailure>? answer;

  Completer<void>? held;

  @override
  bool supports(CommandAction action, MediaTarget target) =>
      action == CommandAction.search;

  @override
  ServiceResult<Command> search(List<MediaTarget> targets) async {
    searched.add(targets);
    await held?.future;
    return answer ??
        const Ok(Command(id: 1, name: 'x', status: CommandStatus.queued));
  }
}

void _episode(
  CalendarHarness calendar,
  String title,
  DateTime at,
  EpisodeSlot slot, {
  required int id,
}) => calendar.release(
  'Shows',
  title,
  at.toUtc(),
  kind: CalendarDateKind.airDate,
  id: id,
  group: title,
  mediaKind: MediaKind.episode,
  slot: slot,
);

final _missing = noon.subtract(const Duration(hours: 5));

const _pilot = 'Show - S01E01 - Pilot';

Future<void> _longPress(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title));
  await tester.pumpAndSettle();
  await tester.longPress(find.text(title));
  await tester.pumpAndSettle();
}

Finder get _customActions => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      (widget.properties.customSemanticsActions?.isNotEmpty ?? false),
);

List<String> _actionLabels(WidgetTester tester) => [
  for (final widget in tester.widgetList<Semantics>(_customActions))
    for (final action in widget.properties.customSemanticsActions!.keys)
      ?action.label,
];

Future<CalendarHarness> _start(
  WidgetTester tester,
  _Searches shows, {
  Size size = const Size(400, 800),
}) => CalendarHarness.start(
  tester,
  now: noon,
  names: const ['Shows'],
  size: size,
  commands: {'Shows': shows},
);

void main() {
  testWidgets('a long press on a missing episode offers both searches', (
    tester,
  ) async {
    final shows = _Searches();
    final calendar = await _start(tester, shows);
    _episode(calendar, _pilot, _missing, slotOf(), id: 7);
    await calendar.pump(tester);

    await _longPress(tester, _pilot);

    expect(find.widgetWithText(ListTile, 'Search'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Interactive search'), findsOneWidget);
    expect(shows.searched, isEmpty);
    await calendar.stop(tester);
  });

  testWidgets('Search sends this episode and says it was accepted', (
    tester,
  ) async {
    final shows = _Searches();
    final calendar = await _start(tester, shows);
    _episode(calendar, _pilot, _missing, slotOf(), id: 7);
    _episode(
      calendar,
      'Show - S01E02 - Second',
      _missing.add(const Duration(minutes: 5)),
      slotOf(),
      id: 8,
    );
    await calendar.pump(tester);

    await _longPress(tester, 'Show - S01E02 - Second');
    await tester.tap(find.widgetWithText(ListTile, 'Search'));
    await tester.pumpAndSettle();

    expect(shows.searched, hasLength(1));
    expect(shows.searched.single.single.item.remoteId, 8);
    expect(
      find.text('Shows accepted a search for Show - S01E02 - Second.'),
      findsOneWidget,
    );
    await calendar.stop(tester);
  });

  testWidgets('a failed search says why and stays on the row', (tester) async {
    final shows = _Searches()..answer = const Err(Unreachable());
    final calendar = await _start(tester, shows);
    _episode(calendar, _pilot, _missing, slotOf(), id: 7);
    await calendar.pump(tester);

    await _longPress(tester, _pilot);
    await tester.tap(find.widgetWithText(ListTile, 'Search'));
    await tester.pumpAndSettle();

    expect(find.textContaining('accepted a search'), findsNothing);
    expect(find.textContaining('Shows: '), findsOneWidget);
    expect(find.text(_pilot), findsOneWidget);
    await calendar.stop(tester);
  });

  testWidgets('a second search is not offered while one is sent', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final shows = _Searches()..held = Completer<void>();
    final calendar = await _start(tester, shows);
    _episode(calendar, _pilot, _missing, slotOf(), id: 7);
    await calendar.pump(tester);

    await _longPress(tester, _pilot);
    await tester.tap(find.widgetWithText(ListTile, 'Search'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));

    expect(_actionLabels(tester), isEmpty);
    expect(shows.searched, hasLength(1));
    shows.held!.complete();
    await tester.pumpAndSettle();
    expect(_actionLabels(tester), hasLength(2));
    await _longPress(tester, _pilot);
    expect(find.widgetWithText(ListTile, 'Search'), findsOneWidget);
    semantics.dispose();
    await calendar.stop(tester);
  });

  testWidgets('Interactive search opens the release page of the episode', (
    tester,
  ) async {
    final shows = _Searches();
    final calendar = await _start(tester, shows);
    _episode(calendar, _pilot, _missing, slotOf(), id: 7);
    await calendar.pump(tester);

    await _longPress(tester, _pilot);
    await tester.tap(find.widgetWithText(ListTile, 'Interactive search'));
    await tester.pumpAndSettle();

    expect(find.textContaining('releases of episode 7'), findsOneWidget);
    expect(shows.searched, isEmpty);
    await calendar.stop(tester);
  });

  testWidgets('a screen reader gets both searches named for the row', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final shows = _Searches();
    final calendar = await _start(tester, shows);
    _episode(calendar, _pilot, _missing, slotOf(), id: 7);
    await calendar.pump(tester);

    expect(_actionLabels(tester), [
      'Search for $_pilot',
      'Interactive search for $_pilot',
    ]);
    final widget = tester.widget<Semantics>(_customActions);
    widget.properties.customSemanticsActions!.values.first();
    await tester.pumpAndSettle();
    expect(shows.searched.single.single.item.remoteId, 7);
    semantics.dispose();
    await calendar.stop(tester);
  });

  testWidgets('rows that cannot be searched offer nothing', (tester) async {
    final semantics = tester.ensureSemantics();
    final shows = _Searches();
    final calendar = await _start(tester, shows);
    _episode(
      calendar,
      'Show - S01E01 - Downloaded',
      _missing,
      slotOf(hasFile: true),
      id: 1,
    );
    _episode(
      calendar,
      'Show - S01E02 - Unaired',
      noon.add(const Duration(hours: 2)),
      slotOf(),
      id: 2,
    );
    _episode(
      calendar,
      'Show - S01E03 - Ignored',
      _missing,
      slotOf(monitored: false),
      id: 3,
    );
    _episode(
      calendar,
      'Show - S01E04 - Coming',
      _missing,
      slotOf(downloading: true),
      id: 4,
    );
    await calendar.pump(tester);

    expect(_actionLabels(tester), isEmpty);
    await _longPress(tester, 'Show - S01E02 - Unaired');
    expect(find.text('Interactive search'), findsNothing);
    expect(shows.searched, isEmpty);
    semantics.dispose();
    await calendar.stop(tester);
  });

  testWidgets('only the service that can search offers it', (tester) async {
    final shows = _Searches();
    final calendar = await CalendarHarness.start(
      tester,
      now: noon,
      commands: {'Shows': shows},
    );
    _episode(calendar, _pilot, _missing, slotOf(), id: 7);
    calendar.release('Films', 'A Film', _missing.toUtc(), id: 9);
    await calendar.pump(tester);

    await _longPress(tester, _pilot);
    await tester.tap(find.widgetWithText(ListTile, 'Search'));
    await tester.pumpAndSettle();
    expect(shows.searched.single.single.item.instanceId, calendar.ids['Shows']);
    expect(shows.searched.single.single.item.remoteId, 7);
    await _longPress(tester, 'A Film');
    expect(find.text('Interactive search'), findsNothing);
    expect(find.text('placeholder of A Film'), findsOneWidget);
    await calendar.stop(tester);
  });

  testWidgets('a missing movie of a service that searches offers it', (
    tester,
  ) async {
    final films = _Searches();
    final calendar = await CalendarHarness.start(
      tester,
      now: noon,
      names: const ['Films'],
      commands: {'Films': films},
    );
    calendar.release('Films', 'A Film', _missing.toUtc(), id: 9);
    calendar.release(
      'Films',
      'Done Film',
      _missing.toUtc(),
      id: 10,
      state: ItemState.downloaded,
    );
    await calendar.pump(tester);

    await _longPress(tester, 'A Film');
    await tester.tap(find.widgetWithText(ListTile, 'Search'));
    await tester.pumpAndSettle();
    expect(films.searched.single.single.item.remoteId, 9);
    await _longPress(tester, 'Done Film');
    expect(find.text('Interactive search'), findsNothing);
    expect(films.searched, hasLength(1));
    await calendar.stop(tester);
  });

  testWidgets('a cell of the week guide opens the same menu', (tester) async {
    final shows = _Searches();
    final calendar = await _start(tester, shows);
    _episode(calendar, _pilot, _missing, slotOf(), id: 7);
    await calendar.pump(tester, tab: CalendarTab.week);

    await tester.ensureVisible(find.textContaining('Missing').first);
    await tester.pumpAndSettle();
    await tester.longPress(find.textContaining('Missing').first);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ListTile, 'Search'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Search'));
    await tester.pumpAndSettle();
    expect(shows.searched.single.single.item.remoteId, 7);
    await calendar.stop(tester);
  });

  for (final (scale, trueBlack) in [(1.0, false), (2.0, false), (3.0, true)]) {
    testWidgets('the menu is accessible at $scale text, black $trueBlack', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final shows = _Searches();
      final calendar = await _start(tester, shows, size: const Size(320, 640));
      _episode(calendar, _pilot, _missing, slotOf(), id: 7);
      await calendar.pump(tester, textScale: scale, trueBlack: trueBlack);

      await _longPress(tester, _pilot);

      for (final label in const ['Search', 'Interactive search']) {
        final entry = tester.getSize(find.widgetWithText(ListTile, label));
        expect(entry.height, greaterThanOrEqualTo(48));
      }
      await expectAccessible(tester);
      semantics.dispose();
      await calendar.stop(tester);
    });
  }
}
