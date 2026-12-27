import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/src/screens/title_rails.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/155';

typedef _Map = Map<String, Object?>;

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

ImageProvider<Object> _unwrap(ImageProvider<Object> provider) =>
    provider is ResizeImage ? _unwrap(provider.imageProvider) : provider;

bool _network(ImageProvider<Object>? provider) =>
    provider != null && _unwrap(provider) is NetworkImage;

bool _fromNetwork(Widget widget) => switch (widget) {
  Image() => _network(widget.image),
  FadeInImage() => _network(widget.image) || _network(widget.placeholder),
  DecoratedBox(decoration: final BoxDecoration decoration) => _network(
    decoration.image?.image,
  ),
  _ => false,
};

Answer _page(List<_Map> results) => json({
  'page': 1,
  'totalPages': 1,
  'totalResults': results.length,
  'results': results,
});

_Map _standing(_Map result, {int? status, int? requestStatus}) => {
  ...result,
  'mediaInfo': {
    'id': 1,
    'mediaType': 'movie',
    'status': ?status,
    'status4k': 1,
    'requests': [
      if (requestStatus != null) {'id': 1, 'status': requestStatus},
    ],
  },
};

HeldServer _server({
  List<_Map>? similar,
  List<_Map>? recommended,
  Answer? me,
}) => HeldServer()
  ..set('GET api/v1/auth/me', me ?? ok(fixture('auth_me_admin')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
  ..set('GET api/v1/movie/155', ok(fixture('movie_credits')))
  ..set(
    'GET api/v1/movie/155/similar',
    similar == null ? ok(fixture('similar_movie')) : _page(similar),
  )
  ..set(
    'GET api/v1/movie/155/recommendations',
    recommended == null
        ? ok(fixture('recommendations_movie'))
        : _page(recommended),
  );

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  ArtworkLoader? artwork,
}) => openSeerr(
  tester,
  server,
  at: _movie,
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
  artwork: artwork,
);

String _titleOf(_Map result) => result['title']! as String;

List<_Map> _only(List<_Map> these, List<_Map> others) => [
  for (final result in these)
    if (!others.any((other) => _titleOf(other) == _titleOf(result))) result,
];

final _similar = results('similar_movie');

final _recommended = results('recommendations_movie');

class _Rail {
  const _Rail(this.name, this.titles);

  final String name;

  final List<_Map> titles;

  Finder card(String title) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is TitleRail && widget.heading == name,
    ),
    matching: find.byWidgetPredicate(
      (widget) => widget is PosterCard && widget.title == title,
    ),
  );
}

final _rails = [
  _Rail('More like this', _only(_similar, _recommended)),
  _Rail('Recommended', _only(_recommended, _similar)),
];

Future<void> _reveal(WidgetTester tester, Finder card) async {
  for (var drag = 0; drag < 200; drag++) {
    if (card.evaluate().isNotEmpty) break;
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await settle(tester);
  await tester.ensureVisible(card.first);
  await settle(tester);
}

Future<void> _longPress(WidgetTester tester, Finder card) async {
  await _reveal(tester, card);
  await tester.longPress(card.first);
  await settle(tester);
}

Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(BottomSheet), matching: finder);

Finder get _sheetRequest =>
    _inSheet(find.widgetWithText(FilledButton, 'Request'));

Finder get _sheetOpen =>
    _inSheet(find.widgetWithText(OutlinedButton, 'Open page'));

String _where(GoRouter router) =>
    router.routerDelegate.currentConfiguration.last.matchedLocation;

Map<String, int> _actions(WidgetTester tester, String title) {
  final data = tester
      .getSemantics(find.bySemanticsLabel(RegExp('^${RegExp.escape(title)},')))
      .getSemanticsData();
  return {
    for (final id in data.customSemanticsActionIds ?? const <int>[])
      CustomSemanticsAction.getAction(id)!.label!: id,
  };
}

Future<void> _pressRefresh(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.refresh));
  await settle(tester);
}

void main() {
  for (final rail in _rails) {
    final first = _titleOf(rail.titles.first);
    final second = _titleOf(rail.titles[1]);

    group('the ${rail.name} rail quick sheet', () {
      testWidgets('a long press opens the sheet with Request and Open page', (
        tester,
      ) async {
        await _open(tester, _server());
        expect(find.byType(BottomSheet), findsNothing);

        await _longPress(tester, rail.card(first));

        expect(find.byType(BottomSheet), findsOneWidget);
        expect(_inSheet(find.text(first)), findsOneWidget);
        expect(_inSheet(find.text('Not in library')), findsOneWidget);
        expect(_inSheet(find.byIcon(Icons.add_circle_outline)), findsOneWidget);
        expect(tester.widget<FilledButton>(_sheetRequest).onPressed, isNotNull);
        expect(_sheetOpen, findsOneWidget);
        for (final button in [_sheetRequest, _sheetOpen]) {
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
        }
      });

      testWidgets('Request opens the request form once and the rail reads '
          'again after', (tester) async {
        final server = _server();
        final router = await _open(tester, server);
        final reads = server.reads(
          'movie/155/${rail.name == 'Recommended' ? 'recommendations' : 'similar'}',
        );
        final before = reads.length;

        await _longPress(tester, rail.card(first));
        await tapOn(tester, _sheetRequest);

        expect(
          _where(router),
          matches(RegExp(r'^/instances/i1/seerr/titles/movie/\d+/request$')),
        );
        expect(find.byType(BottomSheet), findsNothing);
        router.pop();
        await settle(tester);

        expect(_where(router), '/instances/i1/$_movie');
        expect(
          server
              .reads(
                'movie/155/${rail.name == 'Recommended' ? 'recommendations' : 'similar'}',
              )
              .length,
          before + 1,
        );
      });

      testWidgets('Open page goes to the title page', (tester) async {
        final router = await _open(tester, _server());

        await _longPress(tester, rail.card(first));
        await tapOn(tester, _sheetOpen);

        expect(
          _where(router),
          matches(RegExp(r'^/instances/i1/seerr/titles/movie/\d+$')),
        );
      });

      testWidgets('a tap still opens the page and not the sheet', (
        tester,
      ) async {
        final router = await _open(tester, _server());

        await _reveal(tester, rail.card(first));
        await tapOn(tester, rail.card(first).first);

        expect(find.byType(BottomSheet), findsNothing);
        expect(
          _where(router),
          matches(RegExp(r'^/instances/i1/seerr/titles/movie/\d+$')),
        );
      });

      for (final (name, status, request, word) in [
        ('available', 5, null, 'Available'),
        ('partly available', 4, null, 'Partly available'),
        ('requested', null, 1, 'Waiting for approval'),
      ]) {
        testWidgets('a $name title says so in words and offers Open page '
            'only', (tester) async {
          final marked = _standing(
            rail.titles.first,
            status: status,
            requestStatus: request,
          );
          final titles = [marked, ...rail.titles.skip(1).take(5)];
          final server = rail.name == 'Recommended'
              ? _server(recommended: titles)
              : _server(similar: titles);
          await _open(tester, server);

          await _longPress(tester, rail.card(first));

          expect(_inSheet(find.text(word)), findsOneWidget);
          expect(_sheetRequest, findsNothing);
          expect(_sheetOpen, findsOneWidget);
        });
      }

      testWidgets('an account that may not request cannot send from the '
          'sheet', (tester) async {
        final server = _server(
          me: json({
            ...recorded('auth_me_member'),
            'permissions': Bits.requestView,
          }),
        );
        await _open(tester, server);

        await _longPress(tester, rail.card(first));

        expect(
          _inSheet(find.text('This account may not request it.')),
          findsOneWidget,
        );
        expect(tester.widget<FilledButton>(_sheetRequest).onPressed, isNull);
        expect(_sheetOpen, findsOneWidget);
      });

      testWidgets('an account that could not be read cannot send from the '
          'sheet', (tester) async {
        final server = _server();
        await _open(tester, server);
        server.set('GET api/v1/auth/me', answered(500, '{"message":"x"}'));

        await _longPress(tester, rail.card(first));

        expect(
          _inSheet(find.textContaining('Could not check whether this account')),
          findsOneWidget,
        );
        expect(tester.widget<FilledButton>(_sheetRequest).onPressed, isNull);
      });

      testWidgets('a rail that could not be read again says it is old and '
          'withholds Request', (tester) async {
        final server = _server();
        await _open(tester, server);
        server.set(
          'GET api/v1/movie/155/${rail.name == 'Recommended' ? 'recommendations' : 'similar'}',
          answered(500, '{"message":"x"}'),
        );
        await _pressRefresh(tester);

        await _longPress(tester, rail.card(first));

        expect(
          _inSheet(find.textContaining('could not be refreshed')),
          findsOneWidget,
        );
        expect(tester.widget<FilledButton>(_sheetRequest).onPressed, isNull);
        expect(_sheetOpen, findsOneWidget);
      });

      testWidgets('the account is read only when the sheet opens', (
        tester,
      ) async {
        final server = _server();
        await _open(tester, server);
        final before = server.reads('auth/me').length;

        await _reveal(tester, rail.card(first));
        expect(server.reads('auth/me').length, before);
        await _longPress(tester, rail.card(first));

        expect(server.reads('auth/me').length, before + 1);
      });

      testWidgets('the poster has a screen reader action for the sheet', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final held = _standing(rail.titles[1], status: 5);
        final titles = [rail.titles.first, held, ...rail.titles.skip(2)];
        final server = rail.name == 'Recommended'
            ? _server(recommended: titles)
            : _server(similar: titles);
        await _open(tester, server);
        await _reveal(tester, rail.card(first));

        final labels = _actions(tester, first);
        expect(labels.keys, ['Quick request']);
        expect(_actions(tester, second).keys, ['Quick look']);
        final data = tester
            .getSemantics(
              find.bySemanticsLabel(RegExp('^${RegExp.escape(first)},')),
            )
            .getSemanticsData();
        expect(data.hasAction(SemanticsAction.longPress), isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        tester.semantics.performAction(
          find.semantics.byPredicate(
            (node) =>
                node.label.startsWith('$first,') &&
                (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                    false),
          ),
          SemanticsAction.customAction,
          args: labels['Quick request'],
        );
        await settle(tester);

        expect(find.byType(BottomSheet), findsOneWidget);
        expect(_sheetRequest, findsOneWidget);
        semantics.dispose();
      });

      testWidgets('with artwork off no picture is asked for or fetched, '
          'sheet included', (tester) async {
        final counter = _CountingHttp();
        final previous = HttpOverrides.current;
        HttpOverrides.global = counter;
        addTearDown(() => HttpOverrides.global = previous);
        final loader = RecordingArtwork(on: false);
        await _open(tester, _server(), artwork: loader);

        await _longPress(tester, rail.card(first));

        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.byType(Image, skipOffstage: false), findsNothing);
        expect(
          find.byWidgetPredicate(_fromNetwork, skipOffstage: false),
          findsNothing,
        );
        expect(counter.clients, 0);
        expect(find.text(first), findsWidgets);
      });

      for (final (mode, brightness, black) in [
        ('light', Brightness.light, false),
        ('dark', Brightness.dark, false),
        ('true black', Brightness.dark, true),
      ]) {
        for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
          testWidgets('the sheet at 320 dp and ${scale * 100}% text in $mode '
              'fits and is accessible', (tester) async {
            final semantics = tester.ensureSemantics();
            await _open(
              tester,
              _server(),
              size: const Size(320, 640),
              textScale: scale,
              brightness: brightness,
              trueBlack: black,
            );

            await _longPress(tester, rail.card(first));

            expect(tester.takeException(), isNull);
            expect(_sheetRequest, findsOneWidget);
            expectTextFits(
              find.descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(RichText),
              ),
            );
            await expectAccessible(tester, bothThemes: false);
            for (var drag = 0; drag < 30; drag++) {
              if (tester.getBottomLeft(_sheetOpen).dy <= 640) break;
              await tester.drag(
                _inSheet(find.byType(Scrollable)).first,
                const Offset(0, -100),
              );
              await tester.pump();
            }
            expect(tester.getBottomLeft(_sheetOpen).dy, lessThanOrEqualTo(640));
            for (final button in [_sheetRequest, _sheetOpen]) {
              expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
              expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
            }
            semantics.dispose();
          });
        }
      }
    });
  }
}
