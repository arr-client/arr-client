import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:bazarr/bazarr_module.dart';
import 'package:bazarr/src/api/bazarr_api.dart';
import 'package:bazarr/src/screens/bazarr_source.dart';
import 'package:bazarr/src/screens/wanted_batch.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

class _Server extends FakeBazarr {
  final answers = <int, Result<ServiceResponse, HttpError>>{};

  final held = <int, Completer<void>>{};

  var patches = 0;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    if (asked(request) != 'PATCH movies/subtitles') return answer;
    final number = ++patches;
    await held[number]?.future;
    return answers[number] ?? answer;
  }
}

const _main = '/instances/$instanceId/bazarr/subtitles';

Future<Harness> _open(
  WidgetTester tester, {
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final harness = Harness(latest, server);
  final module = BazarrModule();
  final router = GoRouter(
    initialLocation: _main,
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
        theme: theme ?? ArrTheme.light(),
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
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<ServiceRequest> _writes(Harness harness) => [
  for (final request in harness.server.requests)
    if (request.method != HttpMethod.get) request,
];

List<String> _searched(Harness harness) => [
  for (final request in _writes(harness))
    '${queryOf(request)['radarrid']}:${formOf(request)['language']}'
        ':${formOf(request)['forced']}:${formOf(request)['hi']}',
];

String _title(int movie) =>
    records('movies_wanted')
            .singleWhere((r) => r['radarrId'] == movie)['title']!
        as String;

List<Map<String, Object?>> _many(int count, {int languages = 1}) {
  final template = records('movies_wanted').first;
  final missing = (template['missing_subtitles']! as List<Object?>)
      .take(languages)
      .toList();
  return [
    for (var index = 0; index < count; index++)
      {
        ...template,
        'radarrId': 100 + index,
        'title': 'M$index',
        'missing_subtitles': missing,
      },
  ];
}

FakeBazarr _wanted(List<Map<String, Object?>> data, {int? total}) {
  final server = _Server();
  server.routes['GET movies/wanted'] = jsonAnswer({
    'data': data,
    'total': total ?? data.length,
  });
  return server;
}

Future<void> _select(WidgetTester tester, List<String> titles) async {
  await _tap(tester, find.text('Select titles'));
  for (final title in titles) {
    await _tap(tester, find.text(title));
  }
}

void main() {
  testWidgets('shows how many titles are wanted', (tester) async {
    await _open(tester);

    expect(find.text('3 movies are missing subtitles'), findsOneWidget);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Episodes'));

    expect(find.text('4 episodes are missing subtitles'), findsOneWidget);
  });

  testWidgets('says how many are loaded of all', (tester) async {
    final first = records('movies_wanted').first;
    await _open(tester, server: _wanted([first], total: 60));

    expect(find.text('1 of 60 loaded'), findsOneWidget);
    expect(find.text('60 movies are missing subtitles'), findsOneWidget);
  });

  testWidgets('reads nothing but the list on opening', (tester) async {
    final harness = await _open(tester);

    expect(harness.server.sent, ['GET movies/wanted']);
  });

  testWidgets('words and colours a row by what is missing', (tester) async {
    final wanted = records('movies_wanted');
    wanted.last['missing_subtitles'] = [
      (wanted.last['missing_subtitles']! as List<Object?>)[1],
      (wanted.last['missing_subtitles']! as List<Object?>)[2],
    ];
    final server = _wanted(wanted);
    final semantics = tester.ensureSemantics();
    await _open(tester, server: server);

    expect(find.text('Missing 4'), findsNWidgets(2));
    expect(find.text('Only forced or hearing impaired missing'), findsOne);
    expect(
      find.textContaining('Missing: de (hearing impaired), it (forced)'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp('^Only forced or hearing impaired missing: ${_title(1)}'),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    expect(find.byIcon(Icons.subtitles_off_outlined), findsWidgets);
    semantics.dispose();
  });

  testWidgets('labels each search button with the title and the language', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);

    expect(find.text('Search fr'), findsNWidgets(2));
    expect(find.text('Search de (hearing impaired)'), findsNWidgets(3));
    expect(find.text('Search it (forced)'), findsNWidgets(3));
    expect(
      find.bySemanticsLabel('Search and download en for ${_title(1)}'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('names the cost on the list and asks before one search', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(find.textContaining('Some providers limit searches'), findsOne);
    await _tap(tester, find.text('Search fr').first);

    expect(find.text('Search for fr?'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('every provider it has'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('limit searches and downloads'), findsWidgets);
    expect(find.textContaining('not repeated'), findsOneWidget);
    expect(_writes(harness), isEmpty);

    await _tap(tester, find.text('Cancel'));

    expect(_writes(harness), isEmpty);
  });

  testWidgets('sends one search for the language of the row once confirmed', (
    tester,
  ) async {
    final harness = await _open(tester);

    await _tap(tester, find.text('Search de (hearing impaired)').first);
    await _tap(tester, find.text('Search and download'));

    expect(_searched(harness), ['3:de:False:True']);
    expect(find.text('Search request sent to Home.'), findsOneWidget);
    expect(find.textContaining('Home took the request.'), findsOneWidget);
    expect(
      harness.server.sent.where((s) => s == 'GET movies/wanted'),
      hasLength(1),
    );
  });

  testWidgets('does not repeat a search with no answer', (tester) async {
    final server = _Server();
    server.answers[1] = failedAnswer(const OutcomeUnknown());
    final harness = await _open(tester, server: server);

    await _tap(tester, find.text('Search fr').first);
    await _tap(tester, find.text('Search and download'));

    expect(
      find.textContaining('No answer from Home in time.'),
      findsNWidgets(2),
    );
    expect(_writes(harness), hasLength(1));
  });

  testWidgets('does not send a second request for a title under way', (
    tester,
  ) async {
    final server = _Server();
    server.held[1] = Completer();
    final harness = await _open(tester, server: server);

    await _tap(tester, find.text('Search fr').first);
    await tester.tap(find.text('Search and download'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('Sending the request to Home.'), findsOneWidget);
    final first = tester.widget<TextButton>(
      find.ancestor(
        of: find.text('Search fr').first,
        matching: find.bySubtype<TextButton>(),
      ),
    );
    expect(first.onPressed, isNull);
    expect(_writes(harness), hasLength(1));
    server.held.remove(1)!.complete();
    await tester.pumpAndSettle();
    expect(_writes(harness), hasLength(1));
  });

  group('several titles', () {
    testWidgets('counts the requests and sends nothing until confirmed', (
      tester,
    ) async {
      final harness = await _open(tester);

      await _select(tester, [_title(1), _title(2)]);

      expect(find.text('2 of 10 titles selected, 7 requests'), findsOneWidget);
      expect(
        find.text('At most 10 titles and 20 requests at once.'),
        findsOneWidget,
      );
      expect(find.text('Search fr'), findsNothing);

      await _tap(tester, find.text('Search selected'));

      expect(find.text('Search 2 titles?'), findsOneWidget);
      expect(find.textContaining('This sends 7 requests to Home'), findsOne);
      expect(find.textContaining('one after another, each once'), findsOne);
      expect(find.textContaining('not sent again'), findsOneWidget);
      expect(find.textContaining('${_title(1)}: en, de'), findsOneWidget);
      expect(find.text('Send 7 requests'), findsOneWidget);
      expect(_writes(harness), isEmpty);

      await _tap(tester, find.text('Cancel'));

      expect(_writes(harness), isEmpty);
    });

    testWidgets('sends each request once in order and lists the answers', (
      tester,
    ) async {
      final harness = await _open(tester);
      await _select(tester, [_title(1), _title(2)]);

      await _tap(tester, find.text('Search selected'));
      await _tap(tester, find.text('Send 7 requests'));

      expect(_searched(harness), [
        '2:fr:False:False',
        '2:de:False:True',
        '2:es:False:False',
        '2:it:True:False',
        '1:en:False:False',
        '1:de:False:True',
        '1:it:True:False',
      ]);
      expect(find.text('Search finished'), findsOneWidget);
      expect(
        find.text(
          '7 requested, 0 refused, 0 with no answer, 0 not sent, 0 left out',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('not that a subtitle was found'), findsOne);
      expect(find.text('fr: Requested'), findsOneWidget);
      for (final movie in [1, 2]) {
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(_title(movie)),
          ),
          findsOneWidget,
        );
      }

      await _tap(tester, find.text('Close'));

      expect(find.text('Search finished'), findsNothing);
      expect(find.text('Select titles'), findsOneWidget);
      expect(_writes(harness), hasLength(7));
    });

    testWidgets('waits for each answer before the next request', (
      tester,
    ) async {
      final server = _Server();
      server.held[1] = Completer();
      final harness = await _open(tester, server: server);
      await _select(tester, [_title(1)]);
      await _tap(tester, find.text('Search selected'));
      await tester.tap(find.text('Send 3 requests'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Searching'), findsOneWidget);
      expect(find.text('0 of 3 requests answered'), findsOneWidget);
      expect(_writes(harness), hasLength(1));
      expect(find.text('Close'), findsNothing);
      expect(find.text('Stop after this request'), findsOneWidget);
      expect(find.textContaining('Keep the app open'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Searching'), findsOneWidget);

      server.held.remove(1)!.complete();
      await tester.pumpAndSettle();

      expect(_writes(harness), hasLength(3));
      expect(find.text('Search finished'), findsOneWidget);
    });

    testWidgets('stops at a request with no answer and never sends it again', (
      tester,
    ) async {
      final server = _Server();
      server.answers[2] = failedAnswer(const OutcomeUnknown());
      final harness = await _open(tester, server: server);
      await _select(tester, [_title(1), _title(2)]);

      await _tap(tester, find.text('Search selected'));
      await _tap(tester, find.text('Send 7 requests'));

      expect(_writes(harness), hasLength(2));
      expect(
        find.text(
          '1 requested, 0 refused, 1 with no answer, 5 not sent, 0 left out',
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('may still be running'),
        ),
        findsOneWidget,
      );
      expect(find.text('es: Not sent'), findsOneWidget);
      expect(
        find.text('The run stopped, and what was not sent is marked.'),
        findsOne,
      );

      await _tap(tester, find.text('Close'));
      await _tap(tester, find.textContaining('No answer from Home in time.'));

      expect(_writes(harness), hasLength(2));
    });

    testWidgets('goes on after a refusal and says which was refused', (
      tester,
    ) async {
      final server = _Server();
      server.answers[1] = failedAnswer(const Validation([]), status: 400);
      final harness = await _open(tester, server: server);
      await _select(tester, [_title(1)]);

      await _tap(tester, find.text('Search selected'));
      await _tap(tester, find.text('Send 3 requests'));

      expect(_writes(harness), hasLength(3));
      expect(
        find.text(
          '2 requested, 1 refused, 0 with no answer, 0 not sent, 0 left out',
        ),
        findsOneWidget,
      );
      expect(find.text('en: Refused by Bazarr'), findsOneWidget);
    });

    testWidgets('names a failure that sent nothing and stops', (tester) async {
      final server = _Server();
      server.answers[1] = failedAnswer(const AuthFailed(), status: 401);
      final harness = await _open(tester, server: server);
      await _select(tester, [_title(1)]);

      await _tap(tester, find.text('Search selected'));
      await _tap(tester, find.text('Send 3 requests'));

      expect(_writes(harness), hasLength(1));
      expect(
        find.text(
          '0 requested, 0 refused, 0 with no answer, 3 not sent, 0 left out',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('en: Not sent: '), findsOneWidget);
    });

    testWidgets('leaves out a title whose earlier request had no answer', (
      tester,
    ) async {
      final server = _Server();
      server.answers[1] = failedAnswer(const OutcomeUnknown());
      final harness = await _open(tester, server: server);
      await _tap(tester, find.text('Search en').first);
      await _tap(tester, find.text('Search and download'));
      expect(_writes(harness), hasLength(1));

      await _select(tester, [_title(1), _title(2)]);
      await _tap(tester, find.text('Search selected'));
      await _tap(tester, find.text('Send 7 requests'));

      expect(_writes(harness), hasLength(5));
      expect(
        find.text(
          '4 requested, 0 refused, 0 with no answer, 0 not sent, 3 left out',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('Left out: an earlier request'),
        findsNWidgets(3),
      );
    });

    testWidgets('allows at most 10 titles', (tester) async {
      final harness = await _open(tester, server: _wanted(_many(12)));

      await _select(tester, [for (var i = 0; i < 12; i++) 'M$i']);

      expect(
        find.text('10 of 10 titles selected, 10 requests'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Search selected'));
      expect(find.text('Send 10 requests'), findsOneWidget);
      await _tap(tester, find.text('Send 10 requests'));
      expect(_writes(harness), hasLength(10));
    });

    testWidgets('allows at most 20 requests', (tester) async {
      await _open(tester, server: _wanted(_many(8, languages: 3)));

      await _select(tester, [for (var i = 0; i < 8; i++) 'M$i']);

      expect(find.text('6 of 10 titles selected, 18 requests'), findsOneWidget);
    });

    testWidgets('keeps nothing selected when selecting stops', (tester) async {
      await _open(tester);
      await _select(tester, [_title(1)]);

      await _tap(tester, find.text('Stop selecting'));
      await _tap(tester, find.text('Select titles'));

      expect(find.text('0 of 10 titles selected, 0 requests'), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Search selected'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('says a title is selected before its name', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(tester);
      await _select(tester, [_title(1)]);

      final node = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Select Missing 3: ${_title(1)}')),
      );
      expect(node.flagsCollection.isChecked, CheckedState.isTrue);
      semantics.dispose();
    });
  });

  for (final (name, theme) in [
    ('light', ArrTheme.light()),
    ('dark', ArrTheme.dark()),
    ('true black', ArrTheme.dark(trueBlack: true)),
  ]) {
    testWidgets('fits 320 dp at 300% text: $name', (tester) async {
      final semantics = tester.ensureSemantics();
      await _open(
        tester,
        size: const Size(320, 9000),
        textScale: 3,
        theme: theme,
      );

      expect(tester.takeException(), isNull);
      expectTextFits(find.byType(Text));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await _select(tester, [_title(1), _title(2)]);
      await _tap(tester, find.text('Search selected'));

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await _tap(tester, find.text('Send 7 requests'));

      expect(find.text('Search finished'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expectTextFits(find.byType(Text));
      semantics.dispose();
    });
  }

  testWidgets('builds only the rows in view', (tester) async {
    await _open(tester, server: _wanted(_many(50)), size: const Size(400, 800));

    expect(find.text('M0'), findsOneWidget);
    expect(find.text('M49', skipOffstage: false), findsNothing);
  });

  group('stopping a run', () {
    Future<_Server> startHeld(
      WidgetTester tester, {
      Size size = const Size(400, 3000),
      double textScale = 1,
    }) async {
      final server = _Server();
      server.held[1] = Completer();
      await _open(tester, server: server, size: size, textScale: textScale);
      await _select(tester, [_title(1), _title(2)]);
      await _tap(tester, find.text('Search selected'));
      await tester.tap(find.text('Send 7 requests'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      return server;
    }

    testWidgets('lets the request under way finish and sends no more', (
      tester,
    ) async {
      final server = await startHeld(tester);
      expect(server.patches, 1);

      await tester.tap(find.text('Stop after this request'));
      await tester.pump();

      expect(find.text('Stopping after this request'), findsOneWidget);
      expect(find.text('Close'), findsNothing);
      server.held.remove(1)!.complete();
      await tester.pumpAndSettle();

      expect(server.patches, 1);
      expect(find.text('Search finished'), findsOneWidget);
      expect(
        find.text(
          '1 requested, 0 refused, 0 with no answer, 6 not sent, 0 left out',
        ),
        findsOneWidget,
      );
      expect(find.text('fr: Requested'), findsOneWidget);
      expect(
        find.text('de (hearing impaired): Not sent: you stopped the run'),
        findsNWidgets(2),
      );
      expect(
        find.text('The run stopped, and what was not sent is marked.'),
        findsOneWidget,
      );
    });

    testWidgets('still reports a request with no answer after the stop', (
      tester,
    ) async {
      final server = _Server();
      server.held[1] = Completer();
      server.answers[1] = failedAnswer(const OutcomeUnknown());
      await _open(tester, server: server);
      await _select(tester, [_title(1)]);
      await _tap(tester, find.text('Search selected'));
      await tester.tap(find.text('Send 3 requests'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('Stop after this request'));
      server.held.remove(1)!.complete();
      await tester.pumpAndSettle();

      expect(server.patches, 1);
      expect(
        find.text(
          '0 requested, 0 refused, 1 with no answer, 2 not sent, 0 left out',
        ),
        findsOneWidget,
      );
    });

    testWidgets('names the stop button for TalkBack and fits 320 dp at 300%', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = await startHeld(
        tester,
        size: const Size(320, 9000),
        textScale: 3,
      );

      expect(
        find.bySemanticsLabel(
          'Stop the run after the request being sent. '
          'That request is not cancelled and its outcome is shown.',
        ),
        findsOneWidget,
      );
      expectTextFits(find.byType(Text));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Stop after this request'));
      server.held.remove(1)!.complete();
      await tester.pumpAndSettle();
      expectTextFits(find.byType(Text));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  });

  testWidgets('does not stack two confirmations on a double activation', (
    tester,
  ) async {
    final harness = await _open(tester);
    final button = tester.widget<TextButton>(
      find.ancestor(
        of: find.text('Search fr').first,
        matching: find.bySubtype<TextButton>(),
      ),
    );

    button.onPressed!();
    button.onPressed!();
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    await _tap(tester, find.text('Search and download'));
    expect(_writes(harness), hasLength(1));
  });

  testWidgets('does not stack two confirmations of a run', (tester) async {
    final harness = await _open(tester);
    await _select(tester, [_title(1)]);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Search selected'),
    );

    button.onPressed!();
    button.onPressed!();
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    await _tap(tester, find.text('Send 3 requests'));
    expect(_writes(harness), hasLength(3));
  });

  testWidgets('leaves out a title whose earlier request was sent', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _tap(tester, find.text('Search en').first);
    await _tap(tester, find.text('Search and download'));
    expect(_writes(harness), hasLength(1));

    await _select(tester, [_title(1), _title(2)]);
    await _tap(tester, find.text('Search selected'));
    await _tap(tester, find.text('Send 7 requests'));

    expect(_writes(harness), hasLength(5));
    expect(
      find.text(
        '4 requested, 0 refused, 0 with no answer, 0 not sent, 3 left out',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('already under way, was sent, or has no answer'),
      findsNWidgets(3),
    );
  });

  testWidgets('forgets what was sent when the list is refreshed', (
    tester,
  ) async {
    final harness = await _open(tester);
    await _tap(tester, find.text('Search en').first);
    await _tap(tester, find.text('Search and download'));
    await _tap(tester, find.text('Refresh'));

    await _select(tester, [_title(1)]);
    await _tap(tester, find.text('Search selected'));
    await _tap(tester, find.text('Send 3 requests'));

    expect(_writes(harness), hasLength(4));
  });

  group('the guard of searchSelected', () {
    SubtitleWant want(int id, int languages) => SubtitleWant(
      media: SubtitleMedia.movie(id),
      title: 'W$id',
      missing: [
        for (var index = 0; index < languages; index++)
          SubtitleLanguage(code: 'l$index'),
      ],
    );

    Future<(Harness, List<bool>)> call(
      WidgetTester tester,
      List<SubtitleWant> wants,
    ) async {
      final harness = Harness(latest);
      final source = BazarrSource(
        instanceId: instanceId,
        provider: harness.subtitles,
        api: BazarrApi(harness.context.http),
        logger: harness.context.logger,
        cache: harness.context.cache,
      );
      final results = <bool>[];
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: ArrTheme.light(),
            localizationsDelegates: const [
              BazarrLocalizations.delegate,
              ...uiLocalizationsDelegates,
            ],
            home: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async => results.add(
                  await searchSelected(context, ref, source, 'Home', wants),
                ),
                child: const Text('Go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      return (harness, results);
    }

    testWidgets('refuses more than 10 titles', (tester) async {
      final (harness, results) = await call(tester, [
        for (var id = 0; id < 11; id++) want(id, 1),
      ]);

      expect(find.byType(AlertDialog), findsNothing);
      expect(results, [false]);
      expect(harness.server.requests, isEmpty);
    });

    testWidgets('refuses more than 20 requests', (tester) async {
      final (harness, results) = await call(tester, [
        want(1, 8),
        want(2, 8),
        want(3, 5),
      ]);

      expect(find.byType(AlertDialog), findsNothing);
      expect(results, [false]);
      expect(harness.server.requests, isEmpty);
    });

    testWidgets('refuses nothing to search', (tester) async {
      final (_, results) = await call(tester, const []);

      expect(find.byType(AlertDialog), findsNothing);
      expect(results, [false]);
    });

    testWidgets('asks for a list at the limits', (tester) async {
      final (harness, results) = await call(tester, [want(1, 10), want(2, 10)]);

      expect(find.text('Search 2 titles?'), findsOneWidget);
      expect(results, isEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(results, [false]);
      expect(harness.server.requests, isEmpty);
    });
  });

  testWidgets('keeps a request in flight marked when the list is refreshed', (
    tester,
  ) async {
    final server = _Server();
    server.held[1] = Completer();
    final harness = await _open(tester, server: server);
    await _tap(tester, find.text('Search fr').first);
    await tester.tap(find.text('Search and download'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(server.patches, 1);

    await tester.tap(find.text('Refresh'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final first = tester.widget<TextButton>(
      find.ancestor(
        of: find.text('Search fr').first,
        matching: find.bySubtype<TextButton>(),
      ),
    );
    expect(first.onPressed, isNull);
    await _select(tester, [_title(3), _title(1)]);
    await _tap(tester, find.text('Search selected'));
    await _tap(tester, find.text('Send 7 requests'));

    expect(server.patches, 4);
    expect(
      find.text(
        '3 requested, 0 refused, 0 with no answer, 0 not sent, 4 left out',
      ),
      findsOneWidget,
    );
    await _tap(tester, find.text('Close'));
    server.held.remove(1)!.complete();
    await tester.pumpAndSettle();
    expect(_writes(harness), hasLength(4));
  });

  testWidgets('does not say anything was left unsent after the last request', (
    tester,
  ) async {
    final server = _Server();
    server.held[3] = Completer();
    await _open(tester, server: server);
    await _select(tester, [_title(1)]);
    await _tap(tester, find.text('Search selected'));
    await tester.tap(find.text('Send 3 requests'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(server.patches, 3);

    await tester.tap(find.text('Stop after this request'));
    await tester.pump();
    server.held.remove(3)!.complete();
    await tester.pumpAndSettle();

    expect(find.text('Search finished'), findsOneWidget);
    expect(
      find.text(
        '3 requested, 0 refused, 0 with no answer, 0 not sent, 0 left out',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('what was not sent is marked'), findsNothing);
  });
}
