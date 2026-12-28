library;

import 'dart:async';

import 'package:arr_client/features/home/home_section.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'services_strip_test.dart' show noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

Finder _skeleton() => find.byWidgetPredicate(
  (widget) => widget.runtimeType.toString() == '_SkeletonRail',
);

void main() {
  for (final width in [360.0, 600.0]) {
    final margin = width < 600 ? 16.0 : 24.0;
    for (final rtl in [false, true]) {
      testWidgets(
        'the loading rail on Home starts at the page edge, ${width.round()} '
        'dp ${rtl ? 'right to left' : 'left to right'}, 24 dp under the '
        'section above',
        (tester) async {
          final hold = Completer<void>();
          final home = await HomeHarness.start(
            tester,
            now: noon,
            size: Size(width, 900),
            offers: _offers,
          );
          home.server('Films').held = hold;
          home.server('Shows').held = hold;
          await home.pump(tester, rtl: rtl);
          await tester.pump(const Duration(milliseconds: 100));

          final rail = tester.getRect(_skeleton());
          final box = tester.getRect(
            find
                .descendant(
                  of: _skeleton(),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          );
          if (rtl) {
            expect(rail.right - box.right, margin);
          } else {
            expect(box.left - rail.left, margin);
          }
          expect(box.top - rail.top, 24);
          hold.complete();
          await tester.pumpAndSettle();
          await home.stop(tester);
        },
      );
    }
  }

  testWidgets('a Home section leaves 8 dp between its heading and content', (
    tester,
  ) async {
    useScreenSize(tester, 400);
    await tester.pumpWidget(
      MaterialApp(
        theme: ArrTheme.light(),
        localizationsDelegates: uiLocalizationsDelegates,
        supportedLocales: UiLocalizations.supportedLocales,
        home: const Scaffold(
          body: CustomScrollView(
            slivers: [
              HomeSection(
                title: 'Health',
                children: [SizedBox(key: ValueKey('row'), height: 20)],
              ),
            ],
          ),
        ),
      ),
    );
    final heading = tester.getRect(find.byType(SectionHeading));
    final row = tester.getRect(find.byKey(const ValueKey('row')));
    expect(row.top - heading.bottom, 8);
    expect(heading.top, 16);
  });
}
