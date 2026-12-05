import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'files_test.dart' show FilesServer;
import 'support.dart';

const _files = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/files',
);

const _empty = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/0/files',
);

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
      group('the episode files at $scale x text on $width dp, $mode', () {
        late FilesServer server;
        late Screens screens;

        setUp(() {
          server = FilesServer();
          screens = Screens(server: server)..theme = theme;
        });

        void check(String name, Future<void> Function(WidgetTester) body) =>
            testWidgets(name, (tester) async {
              final semantics = tester.ensureSemantics();
              try {
                useScreenSize(tester, width);
                await screens.open(tester, _files, textScale: scale);
                await body(tester);
              } finally {
                semantics.dispose();
              }
            });

        Future<void> tick(WidgetTester tester, String name) async {
          final box = find.byWidgetPredicate(
            (widget) =>
                widget is Checkbox && widget.semanticLabel == 'Select $name',
          );
          await tester.scrollUntilVisible(
            box,
            100,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(box);
          await tester.pumpAndSettle();
          await tester.tap(box);
          await tester.pumpAndSettle();
        }

        Future<void> tapText(WidgetTester tester, String text) async {
          await tester.ensureVisible(find.text(text).first);
          await tester.tap(find.text(text).first);
          await tester.pumpAndSettle();
        }

        check('the list', (tester) async {
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 80,
          );
        });

        check('a row reads as one sentence with its state in words', (
          tester,
        ) async {
          final row = tester.getSemantics(find.text('redacted-60'));
          expect(
            row.label,
            allOf(
              contains('redacted-60'),
              contains('Season 1, episode 1'),
              contains('HDTV-720p'),
              contains('Cutoff not met'),
            ),
          );
          final box = tester.getSemantics(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Checkbox &&
                  widget.semanticLabel == 'Select redacted-60',
            ),
          );
          expect(
            box,
            isSemantics(
              label: 'Select redacted-60',
              hasCheckedState: true,
              hasTapAction: true,
            ),
          );
          final info = tester.getSemantics(
            find.byTooltip('Details of redacted-60'),
          );
          expect(
            info,
            isSemantics(
              tooltip: 'Details of redacted-60',
              hasTapAction: true,
            ),
          );
        });

        check('with a selection and its actions', (tester) async {
          await tick(tester, 'redacted-60');
          await tick(tester, 'redacted-65');
          await expectAccessible(tester, bothThemes: false);
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 80,
          );
        });

        check('the facts of a file', (tester) async {
          await tester.tap(find.byTooltip('Details of redacted-60'));
          await tester.pumpAndSettle();
          expect(find.text('File details'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });

        check('the form that changes files', (tester) async {
          await tick(tester, 'redacted-60');
          await tapText(tester, 'Change quality, language or release group');
          await expectAccessible(tester, bothThemes: false);
          await tester.tap(find.byType(SwitchListTile));
          await tester.pumpAndSettle();
          await expectAccessible(tester, bothThemes: false);
          await tester.enterText(find.byType(TextField), 'GROUP');
          await tester.scrollUntilVisible(
            find.text('German'),
            100,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(find.text('German'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('German'));
          await tester.pumpAndSettle();
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 80,
          );
        });

        check('the confirmation of a change', (tester) async {
          await tick(tester, 'redacted-60');
          await tapText(tester, 'Change quality, language or release group');
          await tester.enterText(find.byType(TextField), 'GROUP');
          await tester.pump();
          await tapText(tester, 'Review changes');
          expect(find.text('Change these files?'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });

        check('the confirmation of a deletion', (tester) async {
          await tick(tester, 'redacted-60');
          await tick(tester, 'redacted-65');
          await tapText(tester, 'Delete selected files');
          expect(find.text('Delete 2 files?'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });

        check('files an action failed for', (tester) async {
          server.writeAnswer = FakeSonarr.body(
            '{"message":"Access denied"}',
            status: 500,
            write: true,
          );
          await tick(tester, 'redacted-76');
          await tapText(tester, 'Delete selected files');
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Delete selected files'),
            ),
          );
          await tester.pumpAndSettle();
          await expectAccessible(tester, bothThemes: false);
          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text('Last action failed'),
            100,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('Last action failed'), findsOneWidget);
          await expectAccessibleThroughout(
            tester,
            bothThemes: false,
            pages: 80,
          );
        });

        check('a season without files, and a failure to read', (tester) async {
          await screens.open(tester, _empty, textScale: scale);
          expect(find.text('No episode files'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
          await screens.back(tester);
          server.goOffline();
          await tester.tap(find.byTooltip('Refresh'));
          await tester.pumpAndSettle();
          expect(find.text('Retry'), findsOneWidget);
          await expectAccessible(tester, bothThemes: false);
        });
      });
    }
  }
}
