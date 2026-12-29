import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

class _Layout implements DiscoverLayoutScope {
  _Layout(this.saved);

  LibraryLayout saved;

  @override
  Future<LibraryLayout> read() async => saved;

  @override
  Future<void> save(LibraryLayout layout) async => saved = layout;
}

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

final _all = results('search', Product.jellyseerr);

final _wirePeople = [
  for (final result in _all)
    if (result['mediaType'] == 'person') result,
];

final _wireTitles = [
  for (final result in _all)
    if (result['mediaType'] != 'person') result,
];

Map<String, Object?> _tvFor(String name) => {
  'id': 1,
  'mediaType': 'tv',
  'name': name,
};

Map<String, Object?> _person(
  int index, {
  String? name,
  String? known,
  bool photo = true,
}) => {
  ..._wirePeople[index % 3],
  'id': 5000 + index,
  'name': ?name,
  if (!photo) 'profilePath': null else 'profilePath': '/photo$index.jpg',
  'knownFor': [?known == null ? null : _tvFor(known)],
};

Map<String, Object?> _body({
  List<Map<String, Object?>> people = const [],
  int titles = 3,
  int pages = 7,
}) => {
  ...recorded('search', Product.jellyseerr),
  'totalPages': pages,
  'results': [..._wireTitles.take(titles), ...people],
};

FakeSeerr _server(Map<String, Object?> body) {
  final server = FakeSeerr()
    ..set('GET api/v1/search', json(body))
    ..set('GET api/v1/person/5000', ok(fixture('person')))
    ..set(
      'GET api/v1/person/5000/combined_credits',
      ok(fixture('person_credits')),
    )
    ..set('GET api/v1/person/5001', ok(fixture('person')))
    ..set(
      'GET api/v1/person/5001/combined_credits',
      ok(fixture('person_credits')),
    );
  return server;
}

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  Size size = const Size(400, 2400),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  ArtworkLoader? artwork,
  LibraryLayout layout = LibraryLayout.list,
  TextDirection? direction,
}) async {
  final router = await openSeerr(
    tester,
    server,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
    artwork: artwork,
    layout: _Layout(layout),
    wrap: direction == null
        ? (child) => child
        : (child) => Directionality(textDirection: direction, child: child),
  );
  return router;
}

Future<void> _search(WidgetTester tester, [String term = 'keanu']) async {
  await tester.enterText(find.byType(TextField), term);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await settle(tester);
}

Finder get _heading => find.text('People');

Finder get _faces => find.byWidgetPredicate(
  (widget) => widget is PersonFaceCard || widget is PersonFaceRow,
);

String _location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.last.matchedLocation;

void main() {
  group('People in the Seerr search box', () {
    testWidgets('show above the titles from the one search already made', (
      tester,
    ) async {
      final server = _server(_body(people: _wirePeople));
      await _open(tester, server);

      expect(_heading, findsNothing);
      await _search(tester);

      expect(_heading, findsOneWidget);
      expect(_faces, findsNWidgets(3));
      for (final person in _wirePeople) {
        expect(find.text(person['name']! as String), findsOneWidget);
      }
      final first =
          (_wirePeople.first['knownFor']! as List<Object?>).first!
              as Map<String, Object?>;
      expect(find.text('Known for ${first['name']}'), findsOneWidget);
      expect(find.text(_wireTitles.first['title']! as String), findsOneWidget);
      expect(
        tester.getTopLeft(_heading).dy,
        lessThan(
          tester
              .getTopLeft(find.text(_wireTitles.first['title']! as String))
              .dy,
        ),
      );
      expect(server.reads('search'), hasLength(1));
      final margin = pageMargin(tester.element(find.byType(PeopleRail)));
      final row = find
          .ancestor(
            of: find.text(_wireTitles.first['title']! as String),
            matching: find.byType(InkWell),
          )
          .first;
      expect(tester.getTopLeft(row).dx, margin);
    });

    testWidgets('show nothing, not even a heading, for a search of titles', (
      tester,
    ) async {
      final server = _server(_body());
      await _open(tester, server);

      await _search(tester);

      expect(_heading, findsNothing);
      expect(find.byType(PeopleRail), findsNothing);
      expect(find.text(_wireTitles.first['title']! as String), findsOneWidget);
    });

    testWidgets('show nothing when the search failed', (tester) async {
      final server = _server(_body(people: _wirePeople))
        ..set('GET api/v1/search', answered(500, '{"message":"no"}'));
      await _open(tester, server);

      await _search(tester);

      expect(_heading, findsNothing);
      expect(find.text('Ana Lee'), findsNothing);
    });

    testWidgets('are not shown on the lists that are not a search', (
      tester,
    ) async {
      final server = _server(_body(people: _wirePeople))
        ..set(
          'GET api/v1/discover/trending',
          ok(fixture('discover_trending', Product.jellyseerr)),
        );
      await _open(tester, server);

      expect(_heading, findsNothing);
      await _search(tester);
      expect(_heading, findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await settle(tester);

      expect(_heading, findsNothing);
    });

    testWidgets('show with a message when the search found only people', (
      tester,
    ) async {
      final server = _server(_body(people: _wirePeople, titles: 0, pages: 1));
      await _open(tester, server);

      await _search(tester);

      expect(_heading, findsOneWidget);
      expect(_faces, findsNWidgets(3));
      expect(find.textContaining('keanu'), findsWidgets);
    });

    testWidgets('are capped at ten faces', (tester) async {
      final server = _server(
        _body(
          people: [
            for (var i = 0; i < 12; i++)
              _person(i, name: 'Person $i', known: 'Up'),
          ],
        ),
      );
      await _open(tester, server, textScale: 3, size: const Size(400, 4000));

      await _search(tester);

      expect(_faces, findsNWidgets(10));
      expect(find.text('Person 9'), findsOneWidget);
      expect(find.text('Person 10', skipOffstage: false), findsNothing);
    });

    testWidgets('keep the order the server gave', (tester) async {
      final server = _server(
        _body(
          people: [
            for (final (index, name) in ['Cy', 'Ana Lee', 'Bo Kim'].indexed)
              _person(index, name: name),
          ],
        ),
      );
      await _open(tester, server);

      await _search(tester);

      final lefts = [
        for (final name in ['Cy', 'Ana Lee', 'Bo Kim'])
          tester.getTopLeft(find.text(name)).dx,
      ];
      expect(lefts, [...lefts]..sort());
    });

    testWidgets('show above the poster wall as well', (tester) async {
      final server = _server(_body(people: _wirePeople));
      await _open(tester, server, layout: LibraryLayout.grid);

      await _search(tester);

      expect(_heading, findsOneWidget);
      expect(_faces, findsNWidgets(3));
      expect(
        tester.getTopLeft(_heading).dy,
        lessThan(
          tester
              .getTopLeft(
                find.text(_wireTitles.first['title']! as String).first,
              )
              .dy,
        ),
      );
    });

    testWidgets('a person with no photo or no known-for title still shows', (
      tester,
    ) async {
      final server = _server(
        _body(
          people: [
            _person(0, name: 'Ana Lee', photo: false),
            _person(1, name: 'Bo Kim', known: 'Up'),
          ],
        ),
      );
      await _open(tester, server);

      await _search(tester);

      expect(find.text('Ana Lee'), findsOneWidget);
      expect(find.text('Bo Kim'), findsOneWidget);
      expect(find.text('Known for Up'), findsOneWidget);
      expect(find.textContaining('Known for'), findsOneWidget);
    });

    testWidgets('tapping a face opens that person and back returns', (
      tester,
    ) async {
      final server = _server(
        _body(
          people: [
            _person(0, name: 'Ana Lee', known: 'Up'),
            _person(1, name: 'Bo Kim', known: 'Ran'),
          ],
        ),
      );
      final router = await _open(tester, server);
      await _search(tester);

      await tapOn(tester, find.text('Bo Kim'));

      expect(_location(router), '/instances/i1/seerr/people/5001');
      expect(server.reads('person/5001'), hasLength(1));
      expect(_heading, findsNothing);

      router.pop();
      await settle(tester);

      expect(find.widgetWithText(TextField, 'keanu'), findsOneWidget);
      expect(_heading, findsOneWidget);
      expect(server.reads('search'), hasLength(1));
    });

    testWidgets('are not Heroes', (tester) async {
      final server = _server(_body(people: _wirePeople));
      await _open(tester, server);

      await _search(tester);

      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byType(Hero),
        ),
        findsNothing,
      );
    });
  });

  group('People for a screen reader in the Seerr search box', () {
    testWidgets('are headed and read name, known for, then place', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = _server(
        _body(
          people: [
            _person(0, name: 'Ana Lee', known: 'Up'),
            _person(1, name: 'Bo Kim'),
          ],
        ),
      );
      await _open(tester, server);

      await _search(tester);

      expect(tester.getSemantics(_heading).flagsCollection.isHeader, isTrue);
      expect(find.bySemanticsLabel('People, 2 titles'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Ana Lee, known for Up, 1 of 2'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Bo Kim, 2 of 2'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('People at large text in the Seerr search box', () {
    for (final (label, brightness, black) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fit at text $scale, $label, 320 dp wide', (tester) async {
          final server = _server(
            _body(
              people: [
                _person(0, name: 'Ana Lee', known: 'Up'),
                _person(1, name: 'Bo Kim', known: 'Ran'),
              ],
            ),
          );
          await _open(
            tester,
            server,
            size: const Size(320, 3000),
            textScale: scale,
            brightness: brightness,
            trueBlack: black,
          );
          await _search(tester);

          expect(
            MediaQuery.textScalerOf(tester.element(find.byType(PeopleRail)))
                .scale(14),
            closeTo(14 * scale, 0.001),
          );
          final text = find.descendant(
            of: find.byType(PeopleRail),
            matching: find.byType(RichText),
          );
          expectTextFits(text);
          for (final element in text.evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: '"${paragraph.text.toPlainText()}" is cut off',
            );
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('meet the tap target guidelines at text 3.0', (tester) async {
      final semantics = tester.ensureSemantics();
      final server = _server(
        _body(
          people: [_person(0, name: 'Ana Lee', known: 'Up')],
        ),
      );
      await _open(tester, server, size: const Size(320, 3000), textScale: 3);
      await _search(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  });

  group('People margins and direction in the Seerr search box', () {
    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      testWidgets('start at the page margin on a $width dp screen', (
        tester,
      ) async {
        final server = _server(_body(people: _wirePeople));
        await _open(tester, server, size: Size(width, 2400));

        await _search(tester);

        final margin = pageMargin(tester.element(find.byType(PeopleRail)));
        expect(tester.getTopLeft(_heading).dx, margin);
      });
    }

    testWidgets('mirror for a right-to-left language', (tester) async {
      final server = _server(_body(people: _wirePeople));
      await _open(
        tester,
        server,
        size: const Size(600, 2400),
        direction: TextDirection.rtl,
      );

      await _search(tester);

      final margin = pageMargin(tester.element(find.byType(PeopleRail)));
      expect(tester.getTopRight(find.byType(SectionHeading)).dx, 600 - margin);
    });
  });

  group('People photos in the Seerr search box', () {
    testWidgets('are asked for through the loader with artwork on', (
      tester,
    ) async {
      final artwork = RecordingArtwork(on: true);
      final server = _server(_body(people: _wirePeople));
      await _open(tester, server, artwork: artwork);

      await _search(tester);

      final heads = [
        for (final image in artwork.asked)
          if (image.type == MediaImageType.headshot) image,
      ];
      expect(heads, isNotEmpty);
      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byType(Image),
        ),
        findsWidgets,
      );
    });

    testWidgets('are not built or requested with artwork off', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final artwork = RecordingArtwork(on: false);
      final server = _server(_body(people: _wirePeople));
      await _open(tester, server, artwork: artwork);

      await _search(tester);

      expect(_faces, findsNWidgets(3));
      for (final type in [Image, FadeInImage]) {
        expect(
          find.descendant(
            of: find.byType(PeopleRail),
            matching: find.byType(type),
          ),
          findsNothing,
        );
      }
      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).image != null,
          ),
        ),
        findsNothing,
      );
      expect(counter.clients, 0);
    });
  });
}
