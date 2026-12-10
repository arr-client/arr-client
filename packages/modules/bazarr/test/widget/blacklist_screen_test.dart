import 'package:bazarr/bazarr_module.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _main = '/instances/$instanceId/bazarr/subtitles';
const _secret = 'SECRETsubsid0123456789';

enum _Look { light, dark, trueBlack }

ThemeData _theme(_Look look) => switch (look) {
  _Look.light => ArrTheme.light(),
  _Look.dark => ArrTheme.dark(),
  _Look.trueBlack => ArrTheme.dark(trueBlack: true),
};

Future<Harness> _open(
  WidgetTester tester, {
  FakeBazarr? server,
  Size size = const Size(400, 3000),
  double textScale = 1,
  _Look look = _Look.light,
  bool onBlacklist = true,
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
  if (onBlacklist) {
    await tester.tap(find.text('Blacklist'));
    await tester.pumpAndSettle();
  }
  return harness;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

FakeBazarr _poisoned() {
  Map<String, Object?> poison(Map<String, Object?> record) => {
    ...record,
    'subs_id': _secret,
    'subtitles_path': '/media/$_secret.srt',
  };
  return FakeBazarr()
    ..routes['GET movies/blacklist'] = jsonAnswer({
      'data': records('movies_blacklist').map(poison).toList(),
    })
    ..routes['GET episodes/blacklist'] = jsonAnswer({
      'data': records('episodes_blacklist').map(poison).toList(),
    });
}

void main() {
  testWidgets('lists the blacklisted movie subtitles, worded', (tester) async {
    final harness = await _open(tester, server: _poisoned());
    final wire = records('movies_blacklist');

    expect(find.byType(ListTile), findsNWidgets(wire.length));
    for (final record in wire) {
      expect(find.text(record['title']! as String), findsWidgets);
      expect(
        find.textContaining('Provider: ${record['provider']}'),
        findsWidgets,
      );
      expect(
        find.textContaining(record['parsed_timestamp']! as String),
        findsOneWidget,
      );
    }
    expect(find.textContaining('(forced)'), findsOneWidget);
    expect(find.textContaining('(hearing impaired)'), findsOneWidget);
    expect(find.textContaining(_secret), findsNothing);
    expect(find.textContaining('/media/'), findsNothing);
    expect(harness.server.sent, contains('GET movies/blacklist'));
  });

  testWidgets('says the blacklist is changed in Bazarr and offers no change', (
    tester,
  ) async {
    final harness = await _open(tester);

    expect(
      find.text(
        'These subtitles will not be used again. The blacklist is changed in '
        'Bazarr, not here.',
      ),
      findsOneWidget,
    );
    expect(find.byType(IconButton), findsNWidgets(2));
    expect(find.byType(Dismissible), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.textContaining('Remove'), findsNothing);
    expect(find.textContaining('Delete'), findsNothing);
    for (final request in harness.server.requests) {
      expect(request.method, HttpMethod.get);
    }
  });

  testWidgets('lists the blacklisted episode subtitles', (tester) async {
    final harness = await _open(tester, server: _poisoned());

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Episodes'));

    final wire = records('episodes_blacklist');
    expect(find.byType(ListTile), findsNWidgets(wire.length));
    expect(find.textContaining('${wire.first['seriesTitle']}'), findsWidgets);
    expect(find.textContaining(_secret), findsNothing);
    expect(harness.server.sent, contains('GET episodes/blacklist'));
  });

  testWidgets('opens the movie screen of an entry', (tester) async {
    await _open(tester);

    await _tap(tester, find.byType(ListTile).first);

    expect(find.text('Missing languages'), findsOneWidget);
  });

  testWidgets('opens the series screen of an episode entry', (tester) async {
    final harness = await _open(tester);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Episodes'));

    await _tap(tester, find.byType(ListTile).first);

    final read = harness.server.requests.lastWhere(
      (request) => asked(request) == 'GET episodes',
    );
    expect(
      queryOf(read)['seriesid[]'],
      '${records('episodes_blacklist').first['sonarrSeriesId']}',
    );
  });

  testWidgets('says nothing is blacklisted', (tester) async {
    final server = FakeBazarr()
      ..routes['GET movies/blacklist'] = jsonAnswer({'data': <Object?>[]})
      ..routes['GET episodes/blacklist'] = jsonAnswer({'data': <Object?>[]});
    await _open(tester, server: server);

    expect(find.text('No movie subtitles are blacklisted.'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Episodes'));

    expect(find.text('No episode subtitles are blacklisted.'), findsOneWidget);
  });

  testWidgets('reads the next page of episodes when asked', (tester) async {
    final server = FakeBazarr();
    final record = records('episodes_blacklist').first;
    server.routes['GET episodes/blacklist'] = jsonAnswer({
      'data': List.filled(50, record),
    });
    final harness = await _open(tester, server: server);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Episodes'));
    server.routes['GET episodes/blacklist'] = jsonAnswer({
      'data': [record],
    });

    await tester.dragUntilVisible(
      find.text('Show more'),
      find.byType(ListView).last,
      const Offset(0, -500),
    );
    await _tap(tester, find.text('Show more'));

    expect(queryOf(harness.server.requests.last)['start'], '50');
    expect(find.text('Show more'), findsNothing);
  });

  testWidgets('builds a long blacklist lazily', (tester) async {
    final server = FakeBazarr();
    final record = records('movies_blacklist').first;
    server.routes['GET movies/blacklist'] = jsonAnswer({
      'data': List.filled(400, record),
    });
    await _open(tester, server: server, size: const Size(400, 600));

    expect(find.byType(ListTile).evaluate().length, lessThan(40));
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('shows the failure and lets it be tried again', (tester) async {
    final server = FakeBazarr()
      ..routes['GET movies/blacklist'] = failedAnswer(
        const ServerError(statusCode: 500),
        status: 500,
      );
    await _open(tester, server: server);

    expect(find.byType(ListTile), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  for (final look in _Look.values) {
    for (final (size, scale) in const [
      (Size(320, 640), 2.0),
      (Size(320, 640), 3.0),
    ]) {
      testWidgets(
        'fits ${size.width}dp at ${scale * 100}% text: ${look.name}',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await _open(tester, size: size, textScale: scale, look: look);

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expect(tester.takeException(), isNull);
          expect(find.text('Blacklist'), findsWidgets);
          semantics.dispose();
        },
      );
    }
  }

  testWidgets('shows the whole of the tab label at large text', (tester) async {
    await _open(tester, size: const Size(320, 640), textScale: 3);

    final text = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.text('Blacklist').first,
        matching: find.byType(RichText),
      ),
    );
    expect(
      text.size.width,
      greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)),
    );
  });

  testWidgets('keeps the media chip labels whole at 300% text', (tester) async {
    await _open(tester, size: const Size(320, 3000), textScale: 3);

    expectChipLabelsFit(['Movies', 'Episodes']);
  });

  testWidgets('reads an entry as one item with its title first', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);

    final title = records('movies_blacklist').first['title']! as String;
    expect(find.bySemanticsLabel(RegExp(title)), findsWidgets);
    semantics.dispose();
  });
}
