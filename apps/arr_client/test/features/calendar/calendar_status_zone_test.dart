@TestOn('linux || mac-os')
library;

import 'package:arr_client/features/calendar/calendar_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'device_zone.dart';
import 'support.dart';

void main() {
  tearDown(() => setDeviceZone(startZone));

  for (final zone in [
    'Pacific/Kiritimati',
    'America/Los_Angeles',
    'Asia/Kathmandu',
  ]) {
    testWidgets('the slot of an episode is the same moment in $zone', (
      tester,
    ) async {
      setDeviceZone(zone);
      final now = DateTime.utc(2026, 11, 26, 12);
      final calendar = await CalendarHarness.start(tester, now: now);
      for (final (id, title, offset) in [
        (1, 'Airing', const Duration(minutes: -10)),
        (2, 'Just over', const Duration(minutes: -46)),
        (3, 'Just starting', const Duration(minutes: 1)),
      ]) {
        calendar.release(
          'Shows',
          title,
          now.add(offset),
          kind: CalendarDateKind.airDate,
          id: id,
          group: title,
          mediaKind: MediaKind.episode,
          slot: const EpisodeSlot(
            hasFile: false,
            downloading: false,
            monitored: true,
            runtime: Duration(minutes: 45),
          ),
        );
      }

      await calendar.pump(tester, tab: CalendarTab.month);
      await tester.tap(find.text('${now.toLocal().day}'));
      await tester.pumpAndSettle();

      expect(find.text('On air now'), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Missing'),
        findsOneWidget,
      );
      expect(find.text('Not yet aired'), findsOneWidget);
      await calendar.stop(tester);
    });
  }
}
