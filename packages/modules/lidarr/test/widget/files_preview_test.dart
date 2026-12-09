import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'artist_screens_test.dart' show named;
import 'support.dart';

const _artistScreen = ModuleRoute(
  instanceId: instanceId,
  path: 'lidarr/artists/1',
);

const _albumScreen = ModuleRoute(
  instanceId: instanceId,
  path: 'lidarr/albums/1',
);

const _first = '/music/The Artist/First/01 song one.mp3';
const _second = '/music/The Artist/First/song two.mp3';
const _third = '/music/The Artist/Second/Song 188.mp3';

const _firstNew = '/music/The Artist/First/01 - Song 1.mp3';

List<Map<String, Object?>> _pairs() {
  final shape = records('rename_preview_artist').first;
  return [
    for (final (file, album, track, from, to) in [
      (13, 1, 1, _first, _firstNew),
      (14, 1, 2, _second, '/music/The Artist/First/02 - Song 2.mp3'),
      (1, 2, 1, _third, '/music/The Artist/Second/01 - Song 188.mp3'),
    ])
      {
        ...shape,
        'artistId': 1,
        'albumId': album,
        'trackNumbers': [track],
        'trackFileId': file,
        'existingPath': from,
        'newPath': to,
      },
  ];
}

List<Map<String, Object?>> _tags() {
  final shape = records('retag_preview_artist').first;
  return [
    for (final (file, album, track, path) in [
      (13, 1, 1, _first),
      (14, 1, 2, _second),
    ])
      {
        ...shape,
        'artistId': 1,
        'albumId': album,
        'trackNumbers': [track],
        'trackFileId': file,
        'path': path,
        'changes': [
          {'field': 'Disc', 'oldValue': '0', 'newValue': '1'},
          {'field': 'Genres', 'oldValue': '', 'newValue': 'Rock'},
          {'field': 'Label', 'newValue': 'Parlophone'},
        ],
      },
  ];
}

class _Server extends FakeLidarr {
  Completer<void>? hold;

  Completer<void>? holdPreview;

  String status = 'queued';

  String result = 'unknown';

  var fixture = 'rename_command_files';

  Map<String, Object?> get running => {
    ...record(fixture),
    'status': status,
    'result': result,
  };

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method == HttpMethod.post && request.path == 'api/v1/command') {
      final sent = sentBody(request)! as Map<String, Object?>;
      fixture = commandFixtures[sent['name']]!;
      await hold?.future;
    }
    if (request.method == HttpMethod.get && request.path == 'api/v1/rename') {
      await holdPreview?.future;
    }
    command = running;
    return super.send(request);
  }
}

void expectTextFits(Finder text) {
  expect(text, findsWidgets);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    final plain = paragraph.text.toPlainText();
    var widest = 0.0;
    for (final word in RegExp(r'\S+').allMatches(plain)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      for (final box in boxes) {
        if (box.right > widest) widest = box.right;
      }
    }
    expect(
      widest,
      lessThanOrEqualTo(paragraph.size.width + 0.5),
      reason: 'a line of "$plain" is wider than its box',
    );
  }
}

void main() {
  late _Server server;
  late Screens screens;

  setUp(() {
    server = _Server();
    named(server);
    server.renames = _pairs();
    server.retags = _tags();
    screens = Screens(server: server);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
  }

  Future<void> open(
    WidgetTester tester,
    String entry, {
    ModuleRoute route = _artistScreen,
    double width = 400,
    double textScale = 1,
  }) async {
    useScreenSize(tester, width, 4000);
    await screens.open(tester, route, textScale: textScale);
    await tester.tap(find.byTooltip('More actions'));
    await pump(tester);
    await tester.tap(find.text(entry));
    await tester.pumpAndSettle();
  }

  Finder path(String text) => find.text(text, findRichText: true);

  Finder box(String label) => find.descendant(
    of: find.bySemanticsLabel(RegExp(RegExp.escape(label))),
    matching: find.byType(Checkbox),
  );

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text(label)),
    );
    await tester.pump();
    await tester.pump();
  }

  List<Map<String, Object?>> commands() => [
    for (final request in server.writes)
      sentBody(request)! as Map<String, Object?>,
  ];

  int reads(String path) => server.requests
      .where(
        (request) =>
            request.method == HttpMethod.get && request.path == 'api/v1/$path',
      )
      .length;

  FilledButton runButton(WidgetTester tester, String verb) => tester.widget(
    find.ancestor(
      of: find.textContaining(RegExp('^$verb \\d+ files?\$')),
      matching: find.bySubtype<FilledButton>(),
    ),
  );

  group('the rename preview', () {
    testWidgets('an artist lists each file with its tracks, its path now and '
        'the path the server would give it, all ticked', (tester) async {
      await open(tester, 'Preview rename');

      expect(find.text('Preview rename'), findsOneWidget);
      expect(find.text('1. Song 1 on First'), findsOneWidget);
      expect(find.text('2. Song 2 on First'), findsOneWidget);
      expect(find.text('1. Song 188 on Second'), findsOneWidget);
      expect(find.text('Current path'), findsNWidgets(3));
      expect(find.text('New path'), findsNWidgets(3));
      expect(path(_first), findsOneWidget);
      expect(path(_firstNew), findsOneWidget);
      expect(find.text('3 files selected'), findsOneWidget);
      expect(find.text('Rename 3 files'), findsOneWidget);
      expect(
        tester
            .widgetList<Checkbox>(find.byType(Checkbox))
            .every((box) => box.value == true),
        isTrue,
      );
      final read = server.requests.singleWhere(
        (request) => request.path == 'api/v1/rename',
      );
      expect(read.query, {
        'artistId': ['1'],
      });
      expect(server.writes, isEmpty);
    });

    testWidgets('an album asks with the artist and the album', (tester) async {
      await open(tester, 'Preview rename', route: _albumScreen);

      expect(find.text('2 files selected'), findsOneWidget);
      expect(find.text('1. Song 188 on Second'), findsNothing);
      final read = server.requests.singleWhere(
        (request) => request.path == 'api/v1/rename',
      );
      expect(read.query, {
        'artistId': ['1'],
        'albumId': ['1'],
      });
    });

    testWidgets('a file whose track the app does not have is named by its '
        'track number', (tester) async {
      server.renames = [
        {
          ..._pairs().first,
          'trackFileId': 99,
          'trackNumbers': [7, 8],
        },
      ];
      await open(tester, 'Preview rename');

      expect(find.text('Tracks 7, 8'), findsOneWidget);
    });

    testWidgets('nothing to rename says so and offers no rename', (
      tester,
    ) async {
      server.renames = records('rename_preview_empty');
      await open(tester, 'Preview rename');

      expect(find.text('Nothing to rename'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(server.writes, isEmpty);
    });

    testWidgets('a preview that cannot be read offers to retry', (
      tester,
    ) async {
      server.overrides['rename'] = FakeLidarr.body('{}', status: 500);
      await open(tester, 'Preview rename');

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Nothing to rename'), findsNothing);
      server.overrides.clear();
      await tap(tester, 'Retry');
      expect(path(_first), findsOneWidget);
    });

    testWidgets('is read again each time it is opened', (tester) async {
      await open(tester, 'Preview rename');
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      server.renames = [server.renames.last];

      await tester.tap(find.byTooltip('More actions'));
      await pump(tester);
      await tester.tap(find.text('Preview rename'));
      await tester.pumpAndSettle();

      expect(path(_first), findsNothing);
      expect(path(_third), findsOneWidget);
      expect(reads('rename'), 2);
    });

    testWidgets('speaks each row with its track and both paths', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await open(tester, 'Preview rename');

      final rows = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .map((semantics) => semantics.properties.label)
          .whereType<String>()
          .where((label) => label.contains(': rename '))
          .toList();
      expect(rows, [
        '1. Song 1 on First: rename $_first to $_firstNew',
        '2. Song 2 on First: rename $_second to '
            '/music/The Artist/First/02 - Song 2.mp3',
        '1. Song 188 on Second: rename $_third to '
            '/music/The Artist/Second/01 - Song 188.mp3',
      ]);
      handle.dispose();
    });
  });

  group('choosing', () {
    testWidgets('unticking a file leaves it out of the count', (tester) async {
      await open(tester, 'Preview rename');

      await tester.tap(box('1. Song 1 on First'));
      await tester.pumpAndSettle();

      expect(find.text('2 files selected'), findsOneWidget);
      expect(find.text('Rename 2 files'), findsOneWidget);
      await tap(tester, 'Clear selection');
      expect(find.text('No file selected'), findsOneWidget);
      expect(runButton(tester, 'Rename').onPressed, isNull);
      await tap(tester, 'Select all');
      expect(find.text('Rename 3 files'), findsOneWidget);
    });
  });

  group('renaming', () {
    testWidgets('asks first, naming the count and the files, and sends '
        'nothing when declined', (tester) async {
      await open(tester, 'Preview rename');

      await tap(tester, 'Rename 3 files');

      expect(find.text('Rename 3 files?'), findsOneWidget);
      expect(find.textContaining('The server renames 3 files'), findsOneWidget);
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
      expect(reads('rename'), 1);
    });

    testWidgets('names one file in the singular', (tester) async {
      server.renames = [server.renames.first];
      await open(tester, 'Preview rename');

      await tap(tester, 'Rename 1 file');

      expect(find.text('Rename 1 file?'), findsOneWidget);
      expect(
        find.textContaining('The server renames 1 file on'),
        findsOneWidget,
      );
    });

    testWidgets('sends RenameFiles with the artist and the ticked file ids '
        'only, follows it to its end and reads the files again', (
      tester,
    ) async {
      await open(tester, 'Preview rename');
      await tester.tap(box('1. Song 188 on Second'));
      await tester.pumpAndSettle();
      await tap(tester, 'Rename 2 files');

      await confirm(tester, 'Rename');

      expect(commands(), [
        {
          'name': 'RenameFiles',
          'artistId': 1,
          'files': [13, 14],
        },
      ]);
      expect(
        find.text('Renaming files is waiting on the server'),
        findsOneWidget,
      );
      expect(runButton(tester, 'Rename').onPressed, isNull);

      server.status = 'started';
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('Renaming files'), findsOneWidget);

      final previews = reads('rename');
      final files = reads('trackfile') + reads('track');
      server
        ..status = 'completed'
        ..result = 'successful'
        ..renames = [server.renames.last];
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Files renamed'), findsOneWidget);
      expect(path(_first), findsNothing);
      expect(path(_third), findsOneWidget);
      expect(reads('rename'), greaterThan(previews));
      expect(reads('trackfile') + reads('track'), greaterThan(files));
      expect(commands(), hasLength(1));
    });

    testWidgets('says a failed command failed, in words', (tester) async {
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');
      await confirm(tester, 'Rename');
      server
        ..status = 'completed'
        ..result = 'unsuccessful';

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Renaming files failed'), findsOneWidget);
    });

    testWidgets('refuses a stale preview and asks to check again, sending '
        'nothing', (tester) async {
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');
      server.renames = [
        {..._pairs().first, 'newPath': '/music/The Artist/First/Other.mp3'},
        ..._pairs().skip(1),
      ];

      await confirm(tester, 'Rename');
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      const message =
          'Nothing was renamed: the preview is out of date. Check again.';
      expect(find.text(message), findsOneWidget);
      expect(path('/music/The Artist/First/Other.mp3'), findsOneWidget);
      await tap(tester, 'Check again');
      expect(find.text(message), findsNothing);
      expect(runButton(tester, 'Rename').onPressed, isNotNull);
    });

    testWidgets('refuses when a ticked file is gone from the server', (
      tester,
    ) async {
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');
      server.renames = [server.renames.first];

      await confirm(tester, 'Rename');
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(find.text('Check again'), findsWidgets);
    });

    testWidgets('refuses when the preview cannot be read again', (
      tester,
    ) async {
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');
      server.always = const Err(HttpError(Unreachable()));

      await confirm(tester, 'Rename');
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
    });

    testWidgets('cannot be sent twice while the first is on its way', (
      tester,
    ) async {
      server.hold = Completer<void>();
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');
      await confirm(tester, 'Rename');

      await tester.pump(const Duration(milliseconds: 500));
      expect(runButton(tester, 'Rename').onPressed, isNull);
      await tester.tap(find.text('Rename 3 files'), warnIfMissed: false);
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      server.hold!.complete();
      await tester.pump();
      await tester.pump();

      expect(commands(), hasLength(1));
    });

    testWidgets('a second press before the question is answered opens no '
        'second question and sends one command', (tester) async {
      await open(tester, 'Preview rename');
      final press = runButton(tester, 'Rename').onPressed!;

      await tester.tap(find.text('Rename 3 files'));
      press();
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      await confirm(tester, 'Rename');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AlertDialog), findsNothing);
      expect(commands(), hasLength(1));
    });

    testWidgets('a second press while the preview is read again before '
        'sending opens no second question and sends one command', (
      tester,
    ) async {
      await open(tester, 'Preview rename');
      final press = runButton(tester, 'Rename').onPressed!;
      server.holdPreview = Completer<void>();
      await tester.tap(find.text('Rename 3 files'));
      await tester.pumpAndSettle();
      await confirm(tester, 'Rename');
      await tester.pump();

      press();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(commands(), isEmpty);
      server.holdPreview!.complete();
      await tester.pump();
      await tester.pump();

      expect(find.byType(AlertDialog), findsNothing);
      expect(commands(), hasLength(1));
    });

    testWidgets('does not retry a command whose outcome is unknown, and reads '
        'the preview again', (tester) async {
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');
      server.writeAnswer = FakeLidarr.body('', status: 504, write: true);
      final before = reads('rename');

      await confirm(tester, 'Rename');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();

      expect(commands(), hasLength(1));
      expect(reads('rename'), greaterThan(before));
      expect(find.text('Files renamed'), findsNothing);
    });

    testWidgets('closing the page while a command runs stops following it', (
      tester,
    ) async {
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');
      await confirm(tester, 'Rename');

      await tester.tap(find.byType(CloseButton));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(CloseButton), findsNothing);
      final polls = server.requests.length;
      await tester.pump(const Duration(seconds: 10));

      expect(
        server.requests
            .skip(polls)
            .where((request) => request.path.startsWith('api/v1/command/')),
        isEmpty,
      );
    });
  });

  group('the retag preview', () {
    testWidgets('lists each file with every tag change, old and new, and '
        'speaks it', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, 'Preview retag');

      expect(find.text('Preview retag'), findsOneWidget);
      expect(find.text('1. Song 1 on First'), findsOneWidget);
      expect(find.text('Disc'), findsNWidgets(2));
      expect(find.text('Genres'), findsNWidgets(2));
      expect(path('Current: 0'), findsNWidgets(2));
      expect(path('New: 1'), findsNWidgets(2));
      expect(path('Current: empty'), findsNWidgets(4));
      expect(path('New: Rock'), findsNWidgets(2));
      expect(path('New: Parlophone'), findsNWidgets(2));
      expect(find.text('2 files selected'), findsOneWidget);
      expect(find.text('Retag 2 files'), findsOneWidget);
      final rows = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .map((semantics) => semantics.properties.label)
          .whereType<String>()
          .where((label) => label.contains(': retag '))
          .toList();
      expect(rows, [
        '1. Song 1 on First: retag $_first, Disc: 0 to 1; '
            'Genres: empty to Rock; Label: empty to Parlophone',
        '2. Song 2 on First: retag $_second, Disc: 0 to 1; '
            'Genres: empty to Rock; Label: empty to Parlophone',
      ]);
      final read = server.requests.singleWhere(
        (request) => request.path == 'api/v1/retag',
      );
      expect(read.query, {
        'artistId': ['1'],
      });
      expect(server.writes, isEmpty);
      handle.dispose();
    });

    testWidgets('an album asks with the artist and the album', (tester) async {
      await open(tester, 'Preview retag', route: _albumScreen);

      final read = server.requests.singleWhere(
        (request) => request.path == 'api/v1/retag',
      );
      expect(read.query, {
        'artistId': ['1'],
        'albumId': ['1'],
      });
    });

    testWidgets('nothing to retag says so', (tester) async {
      server.retags = records('retag_preview_empty');
      await open(tester, 'Preview retag');

      expect(find.text('Nothing to retag'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('asks first and says the audio files are rewritten', (
      tester,
    ) async {
      await open(tester, 'Preview retag');

      await tap(tester, 'Retag 2 files');

      expect(find.text('Retag 2 files?'), findsOneWidget);
      expect(
        find.textContaining('The server rewrites 2 audio files'),
        findsOneWidget,
      );
      await tap(tester, 'Cancel');
      expect(server.writes, isEmpty);
    });

    testWidgets('sends RetagFiles with the artist and the ticked file ids, '
        'follows it and reads the preview again', (tester) async {
      await open(tester, 'Preview retag');
      await tester.tap(box('2. Song 2 on First'));
      await tester.pumpAndSettle();
      await tap(tester, 'Retag 1 file');

      await confirm(tester, 'Retag');

      expect(commands(), [
        {
          'name': 'RetagFiles',
          'artistId': 1,
          'files': [13],
        },
      ]);
      expect(find.text('Retagging files'), findsOneWidget);
      final before = reads('retag');
      server
        ..status = 'completed'
        ..result = 'successful'
        ..retags = [];
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(find.text('Files retagged'), findsOneWidget);
      expect(reads('retag'), greaterThan(before));
      expect(find.text('Nothing to retag'), findsOneWidget);
    });

    testWidgets('refuses a stale preview and sends nothing', (tester) async {
      await open(tester, 'Preview retag');
      await tap(tester, 'Retag 2 files');
      server.retags = [server.retags.first];

      await confirm(tester, 'Retag');
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(
        find.text(
          'Nothing was retagged: the preview is out of date. Check again.',
        ),
        findsOneWidget,
      );
    });
  });

  group('the menu', () {
    testWidgets('offers both previews on an artist and on an album', (
      tester,
    ) async {
      useScreenSize(tester, 400, 4000);
      for (final route in [_artistScreen, _albumScreen]) {
        await screens.open(tester, route);
        await tester.tap(find.byTooltip('More actions'));
        await pump(tester);
        expect(find.text('Preview rename'), findsOneWidget);
        expect(find.text('Preview retag'), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
      }
    });
  });

  group('at 320 dp and twice the text size', () {
    const longName =
        'A.Very.Long.File.Name.That.Never.Breaks.Anywhere.At.All.Because.It.Is.'
        'One.Single.Word.Of.Dots.mp3';

    void longNames() {
      server.renames = [
        {
          ..._pairs().first,
          'existingPath': '/music/The Artist/First/$longName',
          'newPath': '/music/The Artist/First/New.$longName',
        },
        ..._pairs().skip(1),
      ];
      server.retags = [
        {..._tags().first, 'path': '/music/The Artist/First/$longName'},
        ..._tags().skip(1),
      ];
    }

    for (final (label, entry, trueBlack) in [
      ('rename in light and dark', 'Preview rename', false),
      ('rename in true black', 'Preview rename', true),
      ('retag in light and dark', 'Preview retag', false),
      ('retag in true black', 'Preview retag', true),
    ]) {
      testWidgets('$label is readable and reachable', (tester) async {
        final handle = tester.ensureSemantics();
        longNames();
        if (trueBlack) {
          screens.darkTheme = ArrTheme.dark(trueBlack: true);
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await open(
          tester,
          entry,
          width: narrowWidth,
          textScale: largestTextScale,
        );

        expect(tester.takeException(), isNull);
        expectTextFits(find.textContaining('A.Very.Long.File.Name'));
        await expectAccessibleThroughout(tester, bothThemes: !trueBlack);
        handle.dispose();
      });
    }

    testWidgets('the question and a command in progress', (tester) async {
      final handle = tester.ensureSemantics();
      longNames();
      await open(
        tester,
        'Preview rename',
        width: narrowWidth,
        textScale: largestTextScale,
      );
      await tester.tap(find.text('Rename 3 files'));
      await tester.pumpAndSettle();
      expect(find.text('Rename 3 files?'), findsOneWidget);
      await expectAccessible(tester);
      await confirm(tester, 'Rename');
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.text('Renaming files is waiting on the server'),
        findsOneWidget,
      );
      await expectAccessible(tester);
      handle.dispose();
    });

    testWidgets('nothing to rename', (tester) async {
      final handle = tester.ensureSemantics();
      server.renames = records('rename_preview_empty');
      await open(
        tester,
        'Preview rename',
        width: narrowWidth,
        textScale: largestTextScale,
      );
      expect(find.text('Nothing to rename'), findsOneWidget);
      await expectAccessibleThroughout(tester);
      handle.dispose();
    });
  });

  group('a server with renaming off', () {
    void turnOff() => server.overrides['config/naming'] = FakeLidarr.body(
      jsonEncode(record('naming_off')),
    );

    for (final (name, route) in [
      ('artist', _artistScreen),
      ('album', _albumScreen),
    ]) {
      testWidgets('is explained from the $name, without a preview or a '
          'rename', (tester) async {
        turnOff();

        await open(tester, 'Preview rename', route: route);

        expect(
          find.textContaining('Renaming files is turned off'),
          findsOneWidget,
        );
        expect(path(_first), findsNothing);
        expect(
          find.textContaining(RegExp(r'^Rename \d+ files?$')),
          findsNothing,
        );
        expect(reads('rename'), 0);
        expect(commands(), isEmpty);
      });
    }

    testWidgets('sends nothing when it is turned off while the preview is '
        'open', (tester) async {
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');
      turnOff();

      await confirm(tester, 'Rename');
      await tester.pumpAndSettle();

      expect(commands(), isEmpty);
      expect(find.textContaining('Renaming files is turned off'), findsWidgets);
      expect(path(_first), findsNothing);
    });

    testWidgets('that cannot be asked says why and offers no rename', (
      tester,
    ) async {
      server.overrides['config/naming'] = FakeLidarr.body('{}', status: 500);

      await open(tester, 'Preview rename');

      expect(
        find.textContaining(
          'The naming settings of this server could not be read',
        ),
        findsOneWidget,
      );
      expect(reads('rename'), 0);
    });

    testWidgets('still offers the retag preview', (tester) async {
      turnOff();

      await open(tester, 'Preview retag');

      expect(find.textContaining('Renaming files is turned off'), findsNothing);
      expect(reads('retag'), 1);
      expect(reads('config/naming'), 0);
    });
  });

  group('a retag on a server that removes tags first', () {
    const warning = 'This server first removes every tag';
    const unknown = 'The app could not read whether this server removes';

    void scrubs(String name) => server.overrides['config/metadataprovider'] =
        FakeLidarr.body(jsonEncode(record(name)));

    Future<void> ask(WidgetTester tester) async {
      await open(tester, 'Preview retag');
      await tester.tap(find.textContaining(RegExp(r'^Retag \d+ files?$')).last);
      await tester.pumpAndSettle();
    }

    testWidgets('says so in the confirmation', (tester) async {
      scrubs('metadataprovider_scrub_on');

      await ask(tester);

      expect(find.textContaining(warning), findsOneWidget);
      expect(find.textContaining(unknown), findsNothing);
      await confirm(tester, 'Retag');
      await pump(tester);
      expect(commands().single['name'], 'RetagFiles');
    });

    testWidgets('is not warned about when the server keeps them', (
      tester,
    ) async {
      await ask(tester);

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining(warning), findsNothing);
      expect(find.textContaining(unknown), findsNothing);
    });

    testWidgets('warns when the setting cannot be read', (tester) async {
      server.overrides['config/metadataprovider'] = FakeLidarr.body(
        '{}',
        status: 500,
      );

      await ask(tester);

      expect(find.textContaining(unknown), findsOneWidget);
      await confirm(tester, 'Retag');
      await pump(tester);
      expect(commands(), hasLength(1));
    });

    testWidgets('asks again when the setting is turned on while it asks', (
      tester,
    ) async {
      await ask(tester);
      scrubs('metadataprovider_scrub_on');

      await confirm(tester, 'Retag');
      await tester.pumpAndSettle();

      expect(commands(), isEmpty);
      expect(find.textContaining(warning), findsOneWidget);
      await confirm(tester, 'Retag');
      await pump(tester);
      expect(commands(), hasLength(1));
    });

    testWidgets('is not read for a rename', (tester) async {
      await open(tester, 'Preview rename');
      await tap(tester, 'Rename 3 files');

      expect(reads('config/metadataprovider'), 0);
    });
  });
}
