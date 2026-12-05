import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'rename_support.dart';
import 'support.dart';

final _series = ModuleRoute(instanceId: instanceId, path: 'sonarr/series/1');

void main() {
  for (final (width, scale) in [
    (narrowWidth, largestTextScale),
    (412.0, 1.0),
  ]) {
    for (final (theme, mode) in [
      (ArrTheme.light(), 'light'),
      (ArrTheme.dark(), 'dark'),
      (ArrTheme.dark(trueBlack: true), 'true black'),
    ]) {
      group('the rename preview at $scale x text on $width dp, $mode', () {
        late RenameServer server;
        late Screens screens;

        setUp(() {
          server = RenameServer();
          screens = Screens(server: server)..theme = theme;
        });

        void check(String name, Future<void> Function(WidgetTester) body) =>
            testWidgets(name, (tester) async {
              final semantics = tester.ensureSemantics();
              try {
                useScreenSize(tester, width);
                await screens.open(tester, _series, textScale: scale);
                await tester.tap(find.byTooltip('More actions'));
                await tester.pumpAndSettle();
                await tester.tap(find.text('Rename files'));
                await tester.pumpAndSettle();
                await body(tester);
              } finally {
                semantics.dispose();
              }
            });

        Future<void> startRename(WidgetTester tester) async {
          await tester.tap(find.textContaining(RegExp(r'^Rename \d+ files?$')));
          await tester.pumpAndSettle();
        }

        Future<void> confirm(WidgetTester tester) async {
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Rename'),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }

        check('the list', (tester) async {
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 80,
          );
        });

        check('a row reads as one sentence', (tester) async {
          final row = tester.getSemantics(
            find.bySemanticsLabel(
              RegExp('rename Season 1/Pioneer.One.S01E01.mkv to'),
            ),
          );
          expect(
            row.label,
            'Season 1, episode 1: rename Season 1/Pioneer.One.S01E01.mkv to '
            'Season 1/Pioneer One - S01E01 - Earthfall.mkv',
          );
          expect(
            row,
            isSemantics(
              hasCheckedState: true,
              isChecked: true,
              hasTapAction: true,
              hasEnabledState: true,
              isEnabled: true,
              label: row.label,
            ),
          );
          expect(tester.getSize(find.byType(Checkbox).first).height, 48);
          final button = tester.getSize(
            find.ancestor(
              of: find.text('Rename 3 files'),
              matching: find.bySubtype<FilledButton>(),
            ),
          );
          expect(button.height, greaterThanOrEqualTo(48));
        });

        check('with a file unticked', (tester) async {
          await tester.tap(find.byType(Checkbox).first);
          await tester.pumpAndSettle();
          expect(find.text('2 files selected'), findsOneWidget);
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 80,
          );
        });

        check('the confirmation', (tester) async {
          await startRename(tester);
          expect(find.text('Rename 3 files?'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });

        check('the progress of the command', (tester) async {
          await startRename(tester);
          await confirm(tester);
          expect(
            find.text('Renaming files is waiting on the server'),
            findsOneWidget,
          );
          await expectAccessible(tester, bothThemes: false);
        });

        check('the result of the command', (tester) async {
          await startRename(tester);
          await confirm(tester);
          server
            ..commandStatus = 'completed'
            ..commandResult = 'successful'
            ..preview = [];
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpAndSettle();
          expect(find.text('Files renamed'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });

        check('a command that failed', (tester) async {
          await startRename(tester);
          await confirm(tester);
          server
            ..commandStatus = 'completed'
            ..commandResult = 'unsuccessful';
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpAndSettle();
          expect(find.text('Renaming files failed'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });

        check('a preview that is out of date', (tester) async {
          await startRename(tester);
          server.preview = [server.preview.first];
          await confirm(tester);
          await tester.pumpAndSettle();
          expect(find.textContaining('out of date'), findsOneWidget);
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 80,
          );
        });

        check('nothing to rename, and a failure to read', (tester) async {
          server.preview = [];
          await tester.tap(find.byTooltip('Check again'));
          await tester.pumpAndSettle();
          expect(find.text('Nothing to rename'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
          server.goOffline();
          await tester.tap(find.byTooltip('Check again'));
          await tester.pumpAndSettle();
          expect(find.text('Retry'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });
      });
    }
  }
}
