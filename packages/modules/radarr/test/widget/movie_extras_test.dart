import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';

List<Map<String, Object?>> _extras() =>
    (jsonDecode(
              File('test/fixtures/versions/7.0.3.10918/extrafile.json')
                  .readAsStringSync(),
            )!
            as List<Object?>)
        .cast<Map<String, Object?>>();

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

class _Radarr extends FakeRadarr {
  List<Map<String, Object?>> extras = _extras();

  Result<ServiceResponse, HttpError>? extrasAnswer;

  int get extraReads =>
      requests.where((request) => request.path == 'api/v3/extrafile').length;

  List<String> get writes => [
    for (final request in requests)
      if (request.method != HttpMethod.get) request.path,
  ];

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.path == 'api/v3/extrafile') {
      requests.add(request);
      return extrasAnswer ?? jsonAnswer(extras);
    }
    return super.send(request);
  }
}

void main() {
  late _Radarr server;

  setUp(() {
    server = _Radarr();
  });

  Future<void> open(
    WidgetTester tester, {
    double width = 400,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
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

  testWidgets('lists each extra file with its name and kind, and only reads', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Extra files'), findsOneWidget);
    expect(find.text('redacted-49.txt'), findsOneWidget);
    expect(find.text('redacted-52.srt'), findsOneWidget);
    expect(find.text('redacted-54.srt'), findsOneWidget);
    expect(find.text('TXT file'), findsOneWidget);
    expect(find.text('SRT file'), findsNWidgets(2));
    final read = server.requests.singleWhere(
      (request) => request.path == 'api/v3/extrafile',
    );
    expect(read.query, {
      'movieId': ['1'],
    });
    expect(server.writes, isEmpty);
  });

  testWidgets('names the languages when the server does', (tester) async {
    server.extras = [
      {
        ..._extras().first,
        'languageTags': ['en', 'fr'],
      },
    ];

    await open(tester);

    expect(find.text('Language: en, fr'), findsOneWidget);
  });

  testWidgets('a movie with no extra file shows no section', (tester) async {
    server.extras = [];

    await open(tester);

    expect(find.text('Extra files'), findsNothing);
    expect(server.extraReads, 1);
  });

  testWidgets('a failed read says so and offers a retry, and the movie '
      'stays', (tester) async {
    server.extrasAnswer = failedAnswer(const ServerError(), status: 500);

    await open(tester);

    expect(find.text('Extra files could not be loaded.'), findsOneWidget);
    expect(find.text('File'), findsOneWidget);
    server.extrasAnswer = null;
    await tester.ensureVisible(find.text('Retry extra files'));
    await tester.tap(find.text('Retry extra files'));
    await tester.pumpAndSettle();
    expect(find.text('redacted-49.txt'), findsOneWidget);
    expect(find.text('Extra files could not be loaded.'), findsNothing);
  });

  testWidgets('the refresh button reads the extra files again', (tester) async {
    await open(tester);

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(server.extraReads, 2);
  });

  for (final (width, scale) in const [(320.0, 2.0), (412.0, 1.0)]) {
    testWidgets('is accessible at $width dp and ${scale * 100}% text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      server.extras = [
        {
          ..._extras().first,
          'relativePath': 'a-very-long-name-for-a-subtitle-file.en.forced.srt',
          'extension': '.srt',
          'languageTags': ['en', 'fr'],
        },
        ..._extras().skip(1),
      ];
      await open(tester, width: width, textScale: scale);
      await tester.scrollUntilVisible(
        find.text('Extra files'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      await expectAccessibleThroughout(tester);
      expect(
        find.bySemanticsLabel(
          RegExp('a-very-long-name.*SRT file.*Language: en, fr', dotAll: true),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });
  }
}
