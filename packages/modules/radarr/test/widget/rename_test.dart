import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';
import '../contract/manage_support.dart';

const _first = 'The.Long.Voyage.Home.2008.1080p.BluRay.x264-GRP.mkv';
const _second = 'the long voyage home 2008 extras.mkv';
const _third = 'Voyage.Trailer.mkv';

List<Map<String, Object?>> _pairs() => [
  {
    'movieId': 1,
    'movieFileId': 11,
    'existingPath': _first,
    'newPath': 'The Long Voyage Home (2008) Bluray-1080p.mkv',
  },
  {
    'movieId': 1,
    'movieFileId': 12,
    'existingPath': _second,
    'newPath': 'The Long Voyage Home (2008) Bluray-720p.mkv',
  },
  {
    'movieId': 1,
    'movieFileId': 14,
    'existingPath': _third,
    'newPath': 'The Long Voyage Home (2008) Trailer.mkv',
  },
];

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

class _Leaving extends NavigatorObserver {
  final changes = ValueNotifier<int>(0);

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      changes.value++;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      changes.value++;
}

class _Radarr extends FakeRadarr {
  List<Map<String, Object?>> preview = _pairs();

  Result<ServiceResponse, HttpError>? previewAnswer;

  Result<ServiceResponse, HttpError>? writeAnswer;

  final commandBodies = <Map<String, Object?>>[];

  Completer<void>? holdCommand;

  String commandStatus = 'queued';

  String commandResult = 'unknown';

  int get previews => requests
      .where(
        (request) =>
            request.method == HttpMethod.get && request.path == 'api/v3/rename',
      )
      .length;

  int count(String key) =>
      requests.where((request) => asked(request) == key).length;

  List<String> get writes => [
    for (final request in requests)
      if (request.method != HttpMethod.get) asked(request),
  ];

  Map<String, Object?> get renameCommand => {
    ...manageObject('manage_command_search'),
    'id': 9,
    'name': 'RenameFiles',
    'status': commandStatus,
    'result': commandResult,
  };

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method == HttpMethod.get && request.path == 'api/v3/rename') {
      requests.add(request);
      return down ?? previewAnswer ?? jsonAnswer(preview);
    }
    if (request.method == HttpMethod.get &&
        request.path == 'api/v3/command/9') {
      requests.add(request);
      return down ?? jsonAnswer(renameCommand);
    }
    if (request.method == HttpMethod.post && request.path == 'api/v3/command') {
      requests.add(request);
      commandBodies.add(sentBody(request)! as Map<String, Object?>);
      await holdCommand?.future;
      return down ?? writeAnswer ?? replyJson(renameCommand, status: 201);
    }
    return super.send(request);
  }
}

Map<String, Object?> _movie() => {
  ...fixture('movie_1')! as Map<String, Object?>,
  'title': 'The Long Voyage Home',
};

_Radarr _server() => _Radarr()
  ..answers['api/v3/movie/1'] = jsonAnswer(_movie())
  ..answers['api/v3/moviefile'] = jsonAnswer(
    records(fixture('moviefile'))
        .where((file) => file['movieId'] == 1)
        .toList(),
  );

void main() {
  late _Radarr server;
  late _Leaving leaving;

  setUp(() {
    leaving = _Leaving();
    server = _server();
  });

  Future<void> openMovie(
    WidgetTester tester, {
    double width = 400,
    double textScale = 1,
  }) async {
    useScreenSize(tester, width, 4000);
    final harness = Harness(server);
    final context = harness.context;
    final instance = InstanceContext(
      instance: context.instance,
      http: context.http,
      artwork: _NoArtwork(),
      navigator: context.navigator,
      cache: context.cache,
      logger: context.logger,
    );
    final screen = RadarrModule().routes().first;
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        child: MaterialApp(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(),
          localizationsDelegates: const [
            RadarrLocalizations.delegate,
            ...uiLocalizationsDelegates,
          ],
          navigatorObservers: [leaving],
          builder: (context, child) => ScreenMessages(
            changes: leaving.changes,
            screen: () => leaving.changes.value,
            child: MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
          ),
          home: Builder(
            builder: (context) =>
                screen.builder(context, instance, {'movieId': '1'}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openRename(
    WidgetTester tester, {
    double width = 400,
    double textScale = 1,
  }) async {
    await openMovie(tester, width: width, textScale: textScale);
    await tester.tap(find.byTooltip('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename files'));
    await tester.pumpAndSettle();
  }

  Finder path(String text) => find.text(text, findRichText: true);

  Finder rowBox(String existing) => find.descendant(
    of: find.bySemanticsLabel(RegExp('Rename ${RegExp.escape(existing)} to')),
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
    testWidgets('the movie menu lists what the server would rename, all '
        'ticked, exactly as the server returned it', (tester) async {
      await openRename(tester);

      expect(find.text('Preview rename'), findsOneWidget);
      expect(path(_first), findsOneWidget);
      expect(path(_second), findsOneWidget);
      expect(path(_third), findsOneWidget);
      expect(
        path('The Long Voyage Home (2008) Bluray-1080p.mkv'),
        findsOneWidget,
      );
      expect(path('The Long Voyage Home (2008) Trailer.mkv'), findsOneWidget);
      expect(find.text('3 files selected'), findsOneWidget);
      expect(find.text('Rename 3 files'), findsOneWidget);
      final boxes = tester.widgetList<Checkbox>(find.byType(Checkbox));
      expect(boxes.every((box) => box.value == true), isTrue);
      final read = server.requests.singleWhere(
        (request) => request.path == 'api/v3/rename',
      );
      expect(read.query, {
        'movieId': ['1'],
      });
      expect(server.writes, isEmpty);
    });

    testWidgets('a single file reads as one file', (tester) async {
      server.preview = [server.preview.first];
      await openRename(tester);

      expect(find.text('1 file selected'), findsOneWidget);
      expect(find.text('Rename 1 file'), findsOneWidget);
    });

    testWidgets('nothing to rename says so and offers no rename', (
      tester,
    ) async {
      server.preview = [];
      await openRename(tester);

      expect(find.text('Nothing to rename'), findsOneWidget);
      expect(find.textContaining('Rename 0'), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('a movie without a file says there is nothing to rename', (
      tester,
    ) async {
      server
        ..preview = []
        ..answers['api/v3/moviefile'] = jsonAnswer(<Object>[]);
      await openRename(tester);

      expect(find.text('Nothing to rename'), findsWidgets);
      expect(find.byType(FilledButton), findsNothing);
      expect(server.writes, isEmpty);
    });

    testWidgets('a preview that cannot be read offers to retry', (
      tester,
    ) async {
      server.previewAnswer = replyJson({}, status: 500);
      await openRename(tester);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Nothing to rename'), findsNothing);
      server.previewAnswer = null;
      await tap(tester, 'Retry');
      expect(path(_first), findsOneWidget);
    });

    testWidgets('is read again each time, never kept from before', (
      tester,
    ) async {
      await openRename(tester);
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
      await openRename(tester);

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
    testWidgets('asks first, naming the count and the files, and sends '
        'nothing when declined', (tester) async {
      await openRename(tester);

      await tap(tester, 'Rename 3 files');

      expect(find.text('Rename 3 files?'), findsOneWidget);
      expect(find.textContaining('The server renames 3 files'), findsOneWidget);
      expect(
        find.textContaining('may move them from a subfolder into the movie'),
        findsOneWidget,
      );
      expect(find.textContaining('cannot undo this'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining(_first),
        ),
        findsOneWidget,
      );
      await tap(tester, 'Cancel');

      expect(server.writes, isEmpty);
      expect(server.previews, 1);
    });

    testWidgets('names the count of one file in the singular', (tester) async {
      server.preview = [server.preview.first];
      await openRename(tester);

      await tap(tester, 'Rename 1 file');

      expect(find.text('Rename 1 file?'), findsOneWidget);
      expect(
        find.textContaining('The server renames 1 file on'),
        findsOneWidget,
      );
      expect(find.textContaining('may move it from'), findsOneWidget);
    });

    testWidgets('sends RenameFiles with the movie and the ticked file ids '
        'only, and follows it to its end', (tester) async {
      await openRename(tester);
      await tester.tap(rowBox(_second));
      await tester.pumpAndSettle();
      await tap(tester, 'Rename 2 files');

      await confirm(tester);

      expect(server.commandBodies, [
        {
          'name': 'RenameFiles',
          'movieId': 1,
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

    testWidgets('reads the movie again once the command has ended', (
      tester,
    ) async {
      await openRename(tester);
      await tap(tester, 'Rename 3 files');
      await confirm(tester);
      final reads = server.count('GET movie/1');

      server
        ..commandStatus = 'completed'
        ..commandResult = 'successful';
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(server.count('GET movie/1'), greaterThan(reads));
    });

    testWidgets('says a failed command failed, in words', (tester) async {
      await openRename(tester);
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
      await openRename(tester);
      await tap(tester, 'Rename 3 files');
      server.preview = [
        {
          ...server.preview.first,
          'newPath': 'The Long Voyage Home (2008) Other.mkv',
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
      expect(path('The Long Voyage Home (2008) Other.mkv'), findsOneWidget);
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
      await openRename(tester);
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
      await openRename(tester);
      await tap(tester, 'Rename 3 files');
      server.down = failedAnswer(const Unreachable());

      await confirm(tester);
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
    });

    testWidgets('cannot be sent twice while the first is on its way', (
      tester,
    ) async {
      server.holdCommand = Completer<void>();
      await openRename(tester);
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
      await openRename(tester);
      await tap(tester, 'Rename 3 files');
      server.writeAnswer = failedAnswer(const OutcomeUnknown());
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
      await openRename(tester);
      await tap(tester, 'Rename 3 files');
      server.writeAnswer = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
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
      await openRename(tester);
      await tap(tester, 'Rename 3 files');
      await confirm(tester);
      final polls = server.requests.length;

      await close(tester);
      await tester.pump(const Duration(seconds: 10));

      expect(
        server.requests
            .skip(polls)
            .where((request) => request.path == 'api/v3/command/9'),
        isEmpty,
      );
    });
  });

  group('accessibility', () {
    for (final (width, scale) in [
      (narrowWidth, largestTextScale),
      (412.0, 1.0),
    ]) {
      group('at $scale x text on $width dp', () {
        testWidgets('the preview', (tester) async {
          final semantics = tester.ensureSemantics();
          await openRename(tester, width: width, textScale: scale);
          expect(path(_first), findsOneWidget);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
        });

        testWidgets('the question', (tester) async {
          final semantics = tester.ensureSemantics();
          await openRename(tester, width: width, textScale: scale);
          await tester.tap(find.text('Rename 3 files'));
          await tester.pumpAndSettle();
          expect(find.text('Rename 3 files?'), findsOneWidget);
          await expectAccessible(tester);
          semantics.dispose();
        });

        testWidgets('nothing to rename', (tester) async {
          final semantics = tester.ensureSemantics();
          server.preview = [];
          await openRename(tester, width: width, textScale: scale);
          expect(find.text('Nothing to rename'), findsWidgets);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
        });

        testWidgets('a preview that cannot be read', (tester) async {
          final semantics = tester.ensureSemantics();
          server.previewAnswer = replyJson({}, status: 500);
          await openRename(tester, width: width, textScale: scale);
          expect(find.text('Retry'), findsOneWidget);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
        });

        testWidgets('a stale preview', (tester) async {
          final semantics = tester.ensureSemantics();
          await openRename(tester, width: width, textScale: scale);
          await tester.tap(find.text('Rename 3 files'));
          await tester.pumpAndSettle();
          server.preview = [server.preview.first];
          await confirm(tester);
          await tester.pumpAndSettle();
          expect(find.text('Check again'), findsWidgets);
          await expectAccessibleThroughout(tester);
          semantics.dispose();
        });

        testWidgets('a command in progress', (tester) async {
          final semantics = tester.ensureSemantics();
          await openRename(tester, width: width, textScale: scale);
          await tester.tap(find.text('Rename 3 files'));
          await tester.pumpAndSettle();
          await confirm(tester);
          await tester.pump(const Duration(milliseconds: 600));
          expect(
            find.text('Renaming files is waiting on the server'),
            findsOneWidget,
          );
          await expectAccessible(tester);
          semantics.dispose();
        });
      });
    }
  });

  group('a server with renaming off', () {
    void turnOff() => server.answers['api/v3/config/naming'] = jsonAnswer(
      namingFixture('7.0.3.10918', 'naming_off'),
    );

    testWidgets('is explained, without a preview or a rename', (tester) async {
      turnOff();

      await openRename(tester);

      expect(
        find.textContaining('Renaming files is turned off'),
        findsOneWidget,
      );
      expect(path(_first), findsNothing);
      expect(find.textContaining(RegExp(r'^Rename \d+ files?$')), findsNothing);
      expect(server.previews, 0);
      expect(server.writes, isEmpty);
    });

    testWidgets('sends nothing when it is turned off while the preview is '
        'open', (tester) async {
      await openRename(tester);
      await tester.tap(find.text('Rename 3 files'));
      await tester.pumpAndSettle();
      turnOff();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Rename'),
        ),
      );
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(find.textContaining('Renaming files is turned off'), findsWidgets);
      expect(path(_first), findsNothing);
    });

    testWidgets('that could not be asked is asked again by itself', (
      tester,
    ) async {
      server.answers['api/v3/config/naming'] = failedAnswer(
        const Unreachable(),
      );
      await openRename(tester);
      expect(path(_first), findsNothing);

      server.answers.remove('api/v3/config/naming');
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();

      expect(path(_first), findsOneWidget);
      expect(server.writes, isEmpty);
    });

    testWidgets('that cannot be asked says why and offers no rename', (
      tester,
    ) async {
      server.answers['api/v3/config/naming'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );

      await openRename(tester);

      expect(
        find.textContaining(
          'The naming settings of this server could not be read',
        ),
        findsOneWidget,
      );
      expect(server.previews, 0);
      expect(find.textContaining(RegExp(r'^Rename \d+ files?$')), findsNothing);
    });
  });
}
