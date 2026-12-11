import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _movie2 = '/instances/$instanceId/bazarr/subtitles/movies/2';
const _episode3 = '/instances/$instanceId/bazarr/subtitles/series/1/episodes/3';
const _post = 'POST movies/subtitles';

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

class _Picker implements FileChooser {
  _Picker([this.answer]);

  ChosenFileResult? answer;
  Completer<void>? held;
  var calls = 0;
  List<String>? extensions;
  List<String>? mimeTypes;
  int? maxBytes;

  @override
  Future<ChosenFileResult?> choose({
    required List<String> extensions,
    required List<String> mimeTypes,
    required int maxBytes,
  }) async {
    calls++;
    this.extensions = extensions;
    this.mimeTypes = mimeTypes;
    this.maxBytes = maxBytes;
    await held?.future;
    return answer;
  }
}

Uint8List _text([String text = '1\n00:00:01,000 --> 00:00:02,000\nHi\n']) =>
    Uint8List.fromList(utf8.encode(text));

ChosenFileResult _file([String name = 'film.nl.srt']) =>
    ChosenFile(name, _text());

Future<Harness> _open(
  WidgetTester tester,
  _Picker? picker, {
  String location = _movie2,
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server, null, picker);
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: location,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(
            context,
            harness.context,
            {...state.pathParameters, ...state.uri.queryParameters},
          ),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: _theme(look),
        localizationsDelegates: const [
          BazarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return harness;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  if (find.byType(AlertDialog).evaluate().isEmpty &&
      find.byType(ListView).evaluate().isNotEmpty) {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      ),
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

final _upload = find.widgetWithText(OutlinedButton, 'Upload subtitle file');
final _continue = find.widgetWithText(FilledButton, 'Continue');

Finder get _confirm => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.bySubtype<FilledButton>(),
);

List<ServiceRequest> _writes(Harness harness) => [
  for (final request in harness.server.requests)
    if (request.method != HttpMethod.get) request,
];

String _dialogText(WidgetTester tester) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(Text))
    .evaluate()
    .map((element) => (element.widget as Text).data ?? '')
    .join('\n');

Future<void> _choose(
  WidgetTester tester, {
  String language = 'Dutch',
  bool forced = false,
  bool hi = false,
}) async {
  await _tap(tester, _upload);
  await _tap(tester, find.text(language));
  if (forced) await _tap(tester, find.text('Forced'));
  if (hi) await _tap(tester, find.text('Hearing impaired'));
  await _tap(tester, _continue);
}

void main() {
  group('the button', () {
    testWidgets('is not there when the app offers no file picker', (
      tester,
    ) async {
      await _open(tester, null);

      expect(_upload, findsNothing);
    });

    testWidgets('is on a movie and on an episode', (tester) async {
      await _open(tester, _Picker());
      expect(_upload, findsOneWidget);
    });

    testWidgets('is on an episode', (tester) async {
      await _open(tester, _Picker(), location: _episode3);
      expect(_upload, findsOneWidget);
    });

    testWidgets('says what it does and that the file is not kept', (
      tester,
    ) async {
      await _open(tester, _Picker());

      expect(find.textContaining('does not keep the file'), findsOneWidget);
    });

    testWidgets('is spoken as a button', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester, _Picker());

      expect(find.bySemanticsLabel('Upload subtitle file'), findsWidgets);
      semantics.dispose();
    });

    testWidgets('asks the picker for the endings Bazarr takes', (tester) async {
      final picker = _Picker();
      await _open(tester, picker);

      await _tap(tester, _upload);

      expect(picker.extensions, uploadExtensions);
      expect(picker.mimeTypes, uploadMimeTypes);
      expect(picker.maxBytes, uploadMaxBytes);
    });

    testWidgets('sends nothing when the picker is closed', (tester) async {
      final picker = _Picker();
      final harness = await _open(tester, picker);

      await _tap(tester, _upload);

      expect(find.byType(AlertDialog), findsNothing);
      expect(_writes(harness), isEmpty);
    });

    testWidgets('opens one picker for two quick taps', (tester) async {
      final picker = _Picker()..held = Completer<void>();
      await _open(tester, picker);

      await tester.ensureVisible(_upload);
      await tester.tap(_upload);
      await tester.pump();
      await tester.tap(_upload, warnIfMissed: false);
      await tester.pump();

      expect(picker.calls, 1);
      picker.held!.complete();
      await tester.pumpAndSettle();
    });
  });

  group('a file that is refused before anything is asked', () {
    for (final (name, choice, message) in <(String, ChosenFileResult, String)>[
      (
        'with another ending',
        ChosenFile('movie.mkv', Uint8List.fromList([1])),
        'movie.mkv is not a file Bazarr takes as a subtitle. It takes these '
            'file name endings: .srt .sub .smi .txt .ssa .ass .mpl .vtt. '
            'Nothing was sent.',
      ),
      (
        'with no ending',
        ChosenFile('srt', Uint8List.fromList([1])),
        'srt is not a file Bazarr takes as a subtitle.',
      ),
      (
        'that is empty',
        ChosenFile('film.srt', Uint8List(0)),
        'film.srt is empty. Nothing was sent.',
      ),
      (
        'that is too large',
        const FileTooLarge('film.srt'),
        'film.srt is larger than 10 MB, too large for a subtitle file. '
            'Nothing was sent.',
      ),
    ]) {
      testWidgets(name, (tester) async {
        final harness = await _open(tester, _Picker(choice));

        await _tap(tester, _upload);

        expect(find.textContaining(message), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(_writes(harness), isEmpty);
      });
    }

    testWidgets('takes an ending in capitals', (tester) async {
      await _open(tester, _Picker(_file('FILM.SRT')));

      await _tap(tester, _upload);

      expect(find.text('Upload a subtitle file'), findsOneWidget);
    });
  });

  group('the language', () {
    testWidgets('lists the languages Bazarr has turned on', (tester) async {
      final harness = await _open(tester, _Picker(_file()));
      harness.server.requests.clear();

      await _tap(tester, _upload);

      expect(harness.server.sent, ['GET system/languages']);
      expect(find.text('Dutch'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('French'), findsOneWidget);
      expect(find.text('Afrikaans'), findsNothing);
      expect(find.text('File: film.nl.srt'), findsOneWidget);
    });

    testWidgets('must be chosen before one can go on', (tester) async {
      await _open(tester, _Picker(_file()));

      await _tap(tester, _upload);

      expect(tester.widget<FilledButton>(_continue).onPressed, isNull);
      await _tap(tester, find.text('English'));
      expect(tester.widget<FilledButton>(_continue).onPressed, isNotNull);
    });

    testWidgets('sends nothing when cancelled', (tester) async {
      final harness = await _open(tester, _Picker(_file()));
      await _tap(tester, _upload);

      await _tap(tester, find.text('Cancel'));

      expect(find.byType(AlertDialog), findsNothing);
      expect(_writes(harness), isEmpty);
    });

    testWidgets('that cannot be read says so and can be read again', (
      tester,
    ) async {
      final server = FakeBazarr();
      server.routes['GET system/languages'] = failedAnswer(const Unreachable());
      final harness = await _open(tester, _Picker(_file()), server: server);
      await _tap(tester, _upload);

      expect(
        find.textContaining('Could not read the languages Bazarr offers'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(_continue).onPressed, isNull);

      server.routes['GET system/languages'] = textAnswer(
        recorded('system_languages'),
      );
      await _tap(tester, find.text('Refresh').last);

      expect(find.text('Dutch'), findsOneWidget);
      expect(_writes(harness), isEmpty);
    });

    testWidgets('that are none say so', (tester) async {
      final server = FakeBazarr();
      server.routes['GET system/languages'] = jsonAnswer([
        {'name': 'Dutch', 'code2': 'nl', 'code3': 'nld', 'enabled': false},
      ]);
      await _open(tester, _Picker(_file()), server: server);

      await _tap(tester, _upload);

      expect(find.textContaining('no language turned on'), findsOneWidget);
    });

    testWidgets('that Bazarr answers badly are not guessed', (tester) async {
      final server = FakeBazarr();
      server.routes['GET system/languages'] = jsonAnswer({'data': <Object?>[]});
      await _open(tester, _Picker(_file()), server: server);

      await _tap(tester, _upload);

      expect(
        find.textContaining('Could not read the languages Bazarr offers'),
        findsOneWidget,
      );
    });
  });

  group('the confirmation', () {
    testWidgets(
      'names the file, language, forced, hearing impaired and video',
      (tester) async {
        await _open(tester, _Picker(_file()));

        await _choose(tester, forced: true, hi: true);

        final text = _dialogText(tester);
        expect(find.text('Upload this subtitle file?'), findsOneWidget);
        final title = records('movies').firstWhere((r) => r['radarrId'] == 2);
        expect(
          text,
          contains(
            'film.nl.srt as Dutch (forced, hearing impaired) for '
            '${title['title']}',
          ),
        );
        expect(text, contains('Sends film.nl.srt (1 KB) to Home'));
        expect(text, contains('saves it next to'));
        expect(text, contains('The app does not keep the file'));
        expect(text, contains('sent once and is not repeated'));
        expect(text, contains('Bazarr checks the ending of the file name'));
      },
    );

    testWidgets('says a listed file of that language is replaced', (
      tester,
    ) async {
      await _open(tester, _Picker(_file('film.en.srt')));

      await _choose(tester, language: 'English');

      final text = _dialogText(tester);
      expect(text, contains('already lists a English subtitle file'));
      expect(text, contains('Bazarr replaces it, and this cannot be undone.'));
      expect(
        find.widgetWithText(FilledButton, 'Upload and replace'),
        findsOneWidget,
      );
    });

    testWidgets('does not say replaced when the flags differ', (tester) async {
      await _open(tester, _Picker(_file('film.en.srt')));

      await _choose(tester, language: 'English', hi: true);

      final text = _dialogText(tester);
      expect(text, contains('lists no English (hearing impaired) subtitle'));
      expect(text, isNot(contains('Bazarr replaces it')));
      expect(find.widgetWithText(FilledButton, 'Upload'), findsOneWidget);
    });

    testWidgets('says nothing listed is replaced for a new language', (
      tester,
    ) async {
      await _open(tester, _Picker(_file()));

      await _choose(tester);

      final text = _dialogText(tester);
      expect(text, contains('lists no Dutch subtitle file'));
      expect(text, contains('nothing listed is replaced'));
      expect(find.widgetWithText(FilledButton, 'Upload'), findsOneWidget);
    });

    testWidgets('says it could not check when the files are not known', (
      tester,
    ) async {
      final server = FakeBazarr();
      final picker = _Picker(_file())..held = Completer<void>();
      await _open(tester, picker, server: server);
      await tester.ensureVisible(_upload);
      await tester.tap(_upload);
      await tester.pump();
      server.routes['GET movies'] = failedAnswer(const Unreachable());
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      picker.held!.complete();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Dutch'));
      await _tap(tester, _continue);

      final text = _dialogText(tester);
      expect(text, contains('Could not check whether'));
      expect(text, contains('If it has one, Bazarr replaces it'));
      expect(
        find.widgetWithText(FilledButton, 'Upload and replace'),
        findsOneWidget,
      );
    });

    testWidgets('sends nothing when cancelled', (tester) async {
      final harness = await _open(tester, _Picker(_file()));
      await _choose(tester);

      await _tap(tester, find.text('Cancel'));

      expect(_writes(harness), isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('never shows the text of the file', (tester) async {
      await _open(
        tester,
        _Picker(ChosenFile('film.nl.srt', _text('secret words'))),
      );
      await _choose(tester);

      expect(find.textContaining('secret'), findsNothing);
    });
  });

  group('the upload', () {
    testWidgets('sends one multipart request, once', (tester) async {
      final harness = await _open(
        tester,
        _Picker(ChosenFile('film.nl.srt', _text('Goedendag'))),
      );
      await _choose(tester, forced: true);

      await _tap(tester, _confirm);

      final writes = _writes(harness);
      expect(writes, hasLength(1));
      expect(asked(writes.single), _post);
      expect(queryOf(writes.single), {'radarrid': '2'});
      final body = multipartOf(writes.single);
      expect(body.fields, {'language': 'nl', 'forced': 'true', 'hi': 'false'});
      expect(utf8.decode(body.file.bytes), 'Goedendag');
      expect(body.file.filename, 'film.nl.srt');
    });

    testWidgets('says the request was taken, not that it worked', (
      tester,
    ) async {
      await _open(tester, _Picker(_file()));
      await _choose(tester);

      await _tap(tester, _confirm);

      expect(find.text('Upload requested from Home.'), findsOneWidget);
      expect(find.textContaining('took the request'), findsOneWidget);
      expect(find.textContaining('does not mean it worked'), findsOneWidget);
      expect(find.text('Check Tasks'), findsOneWidget);
    });

    testWidgets('on an episode goes to the episode', (tester) async {
      final harness = await _open(
        tester,
        _Picker(_file()),
        location: _episode3,
      );
      await _choose(tester);

      await _tap(tester, _confirm);

      final write = _writes(harness).single;
      expect(asked(write), 'POST episodes/subtitles');
      expect(queryOf(write), {'seriesid': '1', 'episodeid': '3'});
    });

    testWidgets('keeps the file nowhere', (tester) async {
      final harness = await _open(
        tester,
        _Picker(ChosenFile('film.nl.srt', _text('secret words'))),
      );
      await _choose(tester);

      await _tap(tester, _confirm);

      expect(
        harness.cache.documents.values.map((cached) => cached.value).join(),
        isNot(contains('secret')),
      );
      expect(
        harness.cache.used.where((use) => use.startsWith('write')),
        isNot(contains(contains('film.nl'))),
      );
    });

    testWidgets('is refused while another request to the title runs', (
      tester,
    ) async {
      final server = _Held();
      final harness = await _open(tester, _Picker(_file()), server: server);
      await _choose(tester);
      server.held[_post] = Completer<void>();
      await tester.ensureVisible(_confirm);
      await tester.tap(_confirm);
      await tester.pump();
      await tester.pump();

      expect(_writes(harness), hasLength(1));
      expect(tester.widget<OutlinedButton>(_upload).onPressed, isNull);
      server.held[_post]!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('with no answer is not sent again and says so', (tester) async {
      final server = FakeBazarr();
      server.routes[_post] = failedAnswer(const OutcomeUnknown());
      final harness = await _open(tester, _Picker(_file()), server: server);
      await _choose(tester);

      await _tap(tester, _confirm);

      expect(_writes(harness), hasLength(1));
      expect(find.textContaining('No answer from Home in time'), findsWidgets);
      expect(find.textContaining('It was not sent again'), findsWidgets);
    });

    testWidgets('a 500 says what Bazarr said', (tester) async {
      final server = FakeBazarr();
      server.routes[_post] = failedAnswer(
        const ServerError(
          statusCode: 500,
          message: 'Movie file not found. Path mapping issue?',
        ),
        status: 500,
      );
      final harness = await _open(tester, _Picker(_file()), server: server);
      await _choose(tester);

      await _tap(tester, _confirm);

      expect(
        find.textContaining('Movie file not found. Path mapping issue?'),
        findsOneWidget,
      );
      expect(_writes(harness), hasLength(1));
    });

    testWidgets('a 409 says what Bazarr said', (tester) async {
      final server = FakeBazarr();
      server.routes[_post] = failedAnswer(
        const Conflict([
          'Unable to save subtitles file. Permission or path mapping issue?',
        ]),
        status: 409,
      );
      final harness = await _open(tester, _Picker(_file()), server: server);
      await _choose(tester);

      await _tap(tester, _confirm);

      expect(
        find.textContaining(
          'Unable to save subtitles file. Permission or path mapping issue?',
        ),
        findsOneWidget,
      );
      expect(_writes(harness), hasLength(1));
    });

    testWidgets('a refusal is worded as a refusal and not repeated', (
      tester,
    ) async {
      final server = FakeBazarr();
      server.routes[_post] = failedAnswer(const Validation([]), status: 400);
      final harness = await _open(tester, _Picker(_file()), server: server);
      await _choose(tester);

      await _tap(tester, _confirm);

      expect(find.textContaining('Home refused the request'), findsOneWidget);
      expect(_writes(harness), hasLength(1));
    });
  });

  group('at 320 dp', () {
    for (final look in _Look.values) {
      for (final scale in const [1.0, 2.0, 3.0]) {
        testWidgets('the whole flow fits at ${scale * 100}% in $look', (
          tester,
        ) async {
          await _open(
            tester,
            _Picker(_file()),
            size: const Size(320, 640),
            textScale: scale,
            look: look,
          );

          await _tap(tester, _upload);
          expect(tester.takeException(), isNull);
          await _tap(tester, find.text('English'));
          await _tap(tester, find.text('Forced'));
          await _tap(tester, _continue);
          expect(tester.takeException(), isNull);
          expect(find.text('Upload this subtitle file?'), findsOneWidget);
          await tester.ensureVisible(_confirm);
          expect(tester.takeException(), isNull);
          await _tap(tester, _confirm);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}

class _Held extends FakeBazarr {
  final held = <String, Completer<void>>{};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    await held[asked(request)]?.future;
    return answer;
  }
}
