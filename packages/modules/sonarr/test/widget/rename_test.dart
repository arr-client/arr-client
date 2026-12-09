import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../contract/support.dart';
import 'rename_support.dart';
import 'support.dart';

final _series = ModuleRoute(instanceId: instanceId, path: 'sonarr/series/1');

const _first = 'Season 1/Pioneer.One.S01E01.mkv';
const _second = 'Season 1/pioneer one s01e02e03 hdtv.mkv';
const _third = 'Season 01/Pioneer.One.S01E04.mkv';

void main() {
  late RenameServer server;
  late Screens screens;

  setUp(() {
    server = RenameServer();
    screens = Screens(server: server);
  });

  Future<void> openSeries(WidgetTester tester, {double width = 400}) async {
    useScreenSize(tester, width, 4000);
    await screens.open(tester, _series);
  }

  Future<void> openFromSeries(WidgetTester tester) async {
    await openSeries(tester);
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename files'));
    await tester.pumpAndSettle();
  }

  Future<void> openFromSeason(WidgetTester tester, int number) async {
    await openSeries(tester);
    await tester.tap(find.byTooltip('Actions for Season $number'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Preview rename'));
    await tester.pumpAndSettle();
  }

  Finder path(String text) => find.text(text, findRichText: true);

  Finder rowBox(String existing) => find.descendant(
    of: find.bySemanticsLabel(RegExp('rename ${RegExp.escape(existing)} to')),
    matching: find.byType(Checkbox),
  );

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tap(find.byType(CloseButton));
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
    await tester.pump();
  }

  FilledButton renameButton(WidgetTester tester) => tester.widget(
    find.ancestor(
      of: find.textContaining(RegExp(r'^Rename \d+ files?$')),
      matching: find.bySubtype<FilledButton>(),
    ),
  );

  group('opening', () {
    testWidgets('the series menu lists what the server would rename, all '
        'ticked, exactly as the server returned it', (tester) async {
      await openFromSeries(tester);

      expect(find.text('Preview rename'), findsOneWidget);
      expect(path(_first), findsOneWidget);
      expect(path(_second), findsOneWidget);
      expect(path(_third), findsOneWidget);
      expect(
        path('Season 1/Pioneer One - S01E01 - Earthfall.mkv'),
        findsOneWidget,
      );
      expect(
        path('Season 1/Pioneer One - S01E04 - Triangular Diplomacy.mkv'),
        findsOneWidget,
      );
      expect(find.text('Season 1, episode 1'), findsOneWidget);
      expect(find.text('Season 1, episodes 2, 3'), findsOneWidget);
      expect(find.text('3 files selected'), findsOneWidget);
      expect(find.text('Rename 3 files'), findsOneWidget);
      final boxes = tester.widgetList<Checkbox>(find.byType(Checkbox));
      expect(boxes.every((box) => box.value == true), isTrue);
      final read = server.requests.singleWhere(
        (request) => request.path == 'api/v3/rename',
      );
      expect(read.query, {
        'seriesId': ['1'],
      });
      expect(server.writes, isEmpty);
    });

    testWidgets('the season menu previews that season only', (tester) async {
      await openFromSeason(tester, 1);

      expect(find.text('Preview rename · Season 1'), findsOneWidget);
      final read = server.requests.singleWhere(
        (request) => request.path == 'api/v3/rename',
      );
      expect(read.query, {
        'seriesId': ['1'],
        'seasonNumber': ['1'],
      });
      expect(path(_first), findsOneWidget);
    });

    testWidgets('nothing to rename says so and offers no rename', (
      tester,
    ) async {
      server.preview = [];
      await openFromSeries(tester);

      expect(find.text('Nothing to rename'), findsOneWidget);
      expect(find.textContaining('Rename 0'), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('a preview that cannot be read offers to retry', (
      tester,
    ) async {
      server.overrides['rename'] = FakeSonarr.body('{}', status: 500);
      await openFromSeries(tester);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Nothing to rename'), findsNothing);
      server.overrides.clear();
      await tap(tester, 'Retry');
      expect(path(_first), findsOneWidget);
    });

    testWidgets('is read again each time, never kept from before', (
      tester,
    ) async {
      await openFromSeries(tester);
      expect(path(_first), findsOneWidget);
      await close(tester);
      server.preview = [server.preview.last];

      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename files'));
      await tester.pumpAndSettle();

      expect(path(_first), findsNothing);
      expect(path(_third), findsOneWidget);
      expect(server.previews, 2);
    });
  });

  group('choosing', () {
    testWidgets('unticking a file leaves it out of the count', (tester) async {
      await openFromSeries(tester);

      await tester.tap(rowBox(_second));
      await tester.pumpAndSettle();

      expect(find.text('2 files selected'), findsOneWidget);
      expect(find.text('Rename 2 files'), findsOneWidget);
      await tap(tester, 'Clear selection');
      expect(find.text('No file selected'), findsOneWidget);
      expect(renameButton(tester).onPressed, isNull);
      await tap(tester, 'Select all');
      expect(find.text('Rename 3 files'), findsOneWidget);
    });
  });

  group('renaming', () {
    testWidgets('asks first, naming the count, and sends nothing when '
        'declined', (tester) async {
      await openFromSeries(tester);

      await tap(tester, 'Rename 3 files');

      expect(find.text('Rename 3 files?'), findsOneWidget);
      expect(find.textContaining('The server renames 3 files'), findsOneWidget);
      expect(find.textContaining('another season folder'), findsOneWidget);
      expect(find.textContaining('cannot undo this'), findsOneWidget);
      await tap(tester, 'Cancel');

      expect(server.writes, isEmpty);
      expect(server.previews, 1);
    });

    testWidgets('sends RenameFiles with the ticked file ids only and follows '
        'it to its end', (tester) async {
      await openFromSeries(tester);
      await tester.tap(rowBox(_second));
      await tester.pumpAndSettle();
      await tap(tester, 'Rename 2 files');

      await confirm(tester);

      expect(server.commandBodies, [
        {
          'name': 'RenameFiles',
          'seriesId': 1,
          'files': [11, 14],
        },
      ]);
      expect(
        find.text('Renaming files is waiting on the server'),
        findsOneWidget,
      );
      expect(renameButton(tester).onPressed, isNull);

      server
        ..commandStatus = 'started'
        ..preview = [server.preview[1]];
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('Renaming files'), findsOneWidget);

      server
        ..commandStatus = 'completed'
        ..commandResult = 'successful';
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Files renamed'), findsOneWidget);
      expect(path(_first), findsNothing);
      expect(path(_second), findsOneWidget);
      expect(server.commandBodies, hasLength(1));
    });

    testWidgets('says a failed command failed, in words', (tester) async {
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      await confirm(tester);
      server
        ..commandStatus = 'completed'
        ..commandResult = 'unsuccessful';

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Renaming files failed'), findsOneWidget);
    });

    testWidgets('refuses a stale preview and asks to check again, sending '
        'nothing', (tester) async {
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      server.preview = [
        {
          ...server.preview.first,
          'newPath': 'Season 1/Pioneer One - S01E01 - Other.mkv',
        },
        ...server.preview.skip(1),
      ];

      await confirm(tester);
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(
        find.text(
          'Nothing was renamed: the preview is out of date. Check again.',
        ),
        findsOneWidget,
      );
      expect(path('Season 1/Pioneer One - S01E01 - Other.mkv'), findsOneWidget);
      await tap(tester, 'Check again');
      expect(
        find.text(
          'Nothing was renamed: the preview is out of date. Check again.',
        ),
        findsNothing,
      );
      expect(renameButton(tester).onPressed, isNotNull);
    });

    testWidgets('refuses when a ticked file is gone from the server', (
      tester,
    ) async {
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      server.preview = [server.preview.first];

      await confirm(tester);
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(find.text('Check again'), findsWidgets);
    });

    testWidgets('refuses when the preview cannot be read again', (
      tester,
    ) async {
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      server.always = const Err(HttpError(Unreachable()));

      await confirm(tester);
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
    });

    testWidgets('cannot be sent twice while the first is on its way', (
      tester,
    ) async {
      server.holdCommand = Completer<void>();
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      await confirm(tester);

      await tester.pump(const Duration(milliseconds: 500));
      expect(renameButton(tester).onPressed, isNull);
      await tester.tap(find.text('Rename 3 files'), warnIfMissed: false);
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      server.holdCommand!.complete();
      await tester.pump();
      await tester.pump();

      expect(server.commandBodies, hasLength(1));
    });

    testWidgets('does not retry a command whose outcome is unknown, and '
        'reads the preview again', (tester) async {
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      server.writeAnswer = const Err(HttpError(OutcomeUnknown()));
      final before = server.previews;

      await confirm(tester);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();

      expect(server.commandBodies, hasLength(1));
      expect(server.previews, greaterThan(before));
      expect(find.text('Files renamed'), findsNothing);
    });

    testWidgets('reports a refusal of the server and keeps the files '
        'listed', (tester) async {
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      server.writeAnswer = FakeSonarr.body(
        '{"message":"Access denied"}',
        status: 500,
        write: true,
      );

      await confirm(tester);
      await tester.pumpAndSettle();

      expect(server.commandBodies, hasLength(1));
      expect(path(_first), findsOneWidget);
      expect(find.text('Files renamed'), findsNothing);
    });

    testWidgets('closing the page while a command runs stops following it', (
      tester,
    ) async {
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      await confirm(tester);
      final polls = server.requests.length;

      await close(tester);
      await tester.pump(const Duration(seconds: 10));

      expect(
        server.requests
            .skip(polls)
            .where((request) => request.path == 'api/v3/command/5'),
        isEmpty,
      );
    });
  });

  group('a server with renaming off', () {
    void turnOff() => server.overrides['config/naming'] = FakeSonarr.body(
      jsonEncode(record('naming_off')),
    );

    void expectNothingOffered() {
      expect(
        find.textContaining('Renaming files is turned off'),
        findsOneWidget,
      );
      expect(path(_first), findsNothing);
      expect(find.textContaining(RegExp(r'^Rename \d+ files?$')), findsNothing);
    }

    testWidgets('is explained from the series menu, without a preview or a '
        'rename', (tester) async {
      turnOff();

      await openFromSeries(tester);

      expectNothingOffered();
      expect(server.previews, 0);
      expect(server.commandBodies, isEmpty);
    });

    testWidgets('is explained from a season', (tester) async {
      turnOff();

      await openFromSeason(tester, 1);

      expectNothingOffered();
      expect(server.previews, 0);
    });

    testWidgets('sends nothing when it is turned off while the preview is '
        'open', (tester) async {
      await openFromSeries(tester);
      await tap(tester, 'Rename 3 files');
      turnOff();

      await confirm(tester);
      await tester.pumpAndSettle();

      expect(server.commandBodies, isEmpty);
      expect(find.textContaining('Renaming files is turned off'), findsWidgets);
      expect(path(_first), findsNothing);
    });

    testWidgets('that cannot be asked says why and offers no rename', (
      tester,
    ) async {
      server.overrides['config/naming'] = FakeSonarr.body('{}', status: 500);

      await openFromSeries(tester);

      expect(
        find.textContaining(
          'The naming settings of this server could not be read',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(server.previews, 0);
      expect(find.textContaining(RegExp(r'^Rename \d+ files?$')), findsNothing);
    });
  });
}
