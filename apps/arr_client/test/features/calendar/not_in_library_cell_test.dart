library;

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/features/calendar/merge.dart';
import 'package:arr_client/features/calendar/not_in_library_tiles.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import 'support.dart';

Future<void> _pump(WidgetTester tester, double width) async {
  final release = (
    title: upcoming(7, 'Far', DateTime(2026, 11, 28)),
    instanceId: 'seerr',
    service: 'Seerr',
  );
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: ArrTheme.light(),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: NotInLibraryCell(release: release),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a cell with a short title is still 48 dp tall to tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, 320);

    final cell = find.byType(NotInLibraryCell);
    expect(tester.getSize(cell).height, greaterThanOrEqualTo(48));
    expect(
      tester.getSize(find.descendant(of: cell, matching: find.byType(InkWell))),
      isNot(const Size(0, 0)),
    );
    await expectAccessible(tester, bothThemes: false);
    semantics.dispose();
  });

  testWidgets('a cell keeps the 48 dp tap target where it is wide', (
    tester,
  ) async {
    await _pump(tester, 600);

    expect(
      tester.getSize(find.byType(NotInLibraryCell)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(NotInLibraryCell),
              matching: find.byType(InkWell),
            ),
          )
          .height,
      greaterThanOrEqualTo(48),
    );
  });
}
