library;

import 'dart:io';

import 'package:arr_client/features/search/search_filter_row.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import 'search_screen_test.dart'
    show Search, Server, step, tab, title, typeAndWait;

const _both = {'Films': 'movies', 'Wishes': 'requests'};

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

MediaImage _face(int id) => MediaImage(
  type: MediaImageType.headshot,
  remoteUrl: Uri.parse('https://images.invalid/person-$id.jpg'),
);

class _Run {
  _Run(this.search);

  final Search search;

  Server get wishes => search['Wishes'];
}

PersonHit _person(
  Search search,
  int id,
  String name, {
  String? knownFor = 'Up',
  bool photo = false,
}) => PersonHit(
  id: id,
  name: name,
  knownFor: knownFor,
  photo: photo ? _face(id) : null,
  route: ModuleRoute(
    instanceId: search.ids['Wishes']!,
    path: 'requests/items/$id',
  ),
);

Future<_Run> _search(
  WidgetTester tester, {
  required List<PersonHit> Function(Search search) people,
  List<DiscoveryTitle>? titles,
  Size size = const Size(400, 900),
  double scale = 1,
  bool artwork = true,
  bool aware = true,
  LibraryLayout layout = LibraryLayout.list,
  Map<String, String> instances = _both,
  bool answer = true,
  Brightness? brightness,
}) async {
  if (scale != 1) useTextScale(tester, scale);
  if (brightness != null) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }
  final served = Server()..searchesPeople = aware;
  final search = await Search.start(
    tester,
    instances: instances,
    size: size,
    artwork: artwork,
    layout: layout,
    served: {'Wishes': served},
  );
  served.people = people(search);
  await typeAndWait(tester, 'keanu');
  final run = _Run(search);
  if (answer) {
    if (instances.containsKey('Films')) search['Films'].answer([]);
    if (instances.containsKey('Wishes')) {
      search['Wishes'].answerTitles(
        titles ?? [title('The Matrix', 603), title('John Wick', 245891)],
      );
    }
    await step(tester);
    await tester.pumpAndSettle();
  }
  return run;
}

Finder get _heading => find.text('People');

Finder get _faces =>
    find.byWidgetPredicate((w) => w is PersonFaceCard || w is PersonFaceRow);

void main() {
  group('People in search', () {
    testWidgets('a search with two people and three titles shows both rails', (
      tester,
    ) async {
      final run = await _search(
        tester,
        people: (s) => [
          _person(s, 7001, 'Ana Lee', knownFor: 'The Matrix'),
          _person(s, 7002, 'Bo Kim', knownFor: 'Heat'),
        ],
        titles: [
          title('The Matrix', 603),
          title('John Wick', 245891),
          title('Heat', 949),
        ],
      );

      expect(_heading, findsOneWidget);
      expect(_faces, findsNWidgets(2));
      expect(find.text('Ana Lee'), findsOneWidget);
      expect(find.text('Known for The Matrix'), findsOneWidget);
      expect(find.text('Bo Kim'), findsOneWidget);
      expect(find.text('Known for Heat'), findsOneWidget);
      expect(tab('Movies (3)'), findsOneWidget);
      expect(find.text('John Wick'), findsOneWidget);
      await run.search.stop(tester);
    });

    testWidgets('the People rail sits above the titles', (tester) async {
      final run = await _search(
        tester,
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      final heading = tester.getTopLeft(_heading).dy;
      expect(
        heading,
        lessThan(tester.getTopLeft(find.byType(SearchFilterRow)).dy),
      );
      expect(heading, lessThan(tester.getTopLeft(find.text('The Matrix')).dy));
      expect(
        tester.getTopLeft(find.text('Ana Lee')).dy,
        lessThan(tester.getTopLeft(find.text('The Matrix')).dy),
      );
      await run.search.stop(tester);
    });

    testWidgets('a search of only titles shows no People heading', (
      tester,
    ) async {
      final run = await _search(tester, people: (_) => []);

      expect(_heading, findsNothing);
      expect(find.byType(PeopleRail), findsNothing);
      expect(find.text('The Matrix'), findsOneWidget);
      await run.search.stop(tester);
    });

    testWidgets('a service that cannot find people shows no People heading', (
      tester,
    ) async {
      final run = await _search(
        tester,
        aware: false,
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      expect(_heading, findsNothing);
      expect(find.text('Ana Lee'), findsNothing);
      expect(find.text('The Matrix'), findsOneWidget);
      await run.search.stop(tester);
    });

    testWidgets('with no requests service connected there is no People row', (
      tester,
    ) async {
      final run = await _search(
        tester,
        instances: {'Films': 'movies'},
        people: (s) => [],
      );

      expect(_heading, findsNothing);
      expect(find.byType(PeopleRail), findsNothing);
      await run.search.stop(tester);
    });

    testWidgets('is asked of the service in the one search already made', (
      tester,
    ) async {
      final run = await _search(
        tester,
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      expect(run.search['Wishes'].terms, ['keanu']);
      expect(run.search['Films'].terms, ['keanu']);
      await run.search.stop(tester);
    });

    testWidgets('from two services are shown together, each from its own', (
      tester,
    ) async {
      final first = Server()..searchesPeople = true;
      final second = Server()..searchesPeople = true;
      final search = await Search.start(
        tester,
        instances: {
          'Films': 'movies',
          'Wishes': 'requests',
          'Wishes 4K': 'requests',
        },
        layout: LibraryLayout.list,
        served: {'Wishes': first, 'Wishes 4K': second},
      );
      first.people = [
        PersonHit(
          id: 7001,
          name: 'Ana Lee',
          route: ModuleRoute(
            instanceId: search.ids['Wishes']!,
            path: 'requests/items/7001',
          ),
        ),
      ];
      second.people = [
        PersonHit(
          id: 7002,
          name: 'Bo Kim',
          route: ModuleRoute(
            instanceId: search.ids['Wishes 4K']!,
            path: 'requests/items/7002',
          ),
        ),
      ];
      await typeAndWait(tester, 'keanu');
      search['Films'].answer([]);
      search['Wishes'].answerTitles([title('The Matrix', 603)]);
      search['Wishes 4K'].answerTitles([title('The Matrix', 603)]);
      await step(tester);
      await tester.pumpAndSettle();

      expect(_faces, findsNWidgets(2));
      await tester.tap(find.text('Bo Kim'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Wishes 4K item 7002'), findsOneWidget);
      await search.stop(tester);
    });

    testWidgets('shows at most ten faces', (tester) async {
      final run = await _search(
        tester,
        people: (s) => [
          for (var i = 0; i < 12; i++) _person(s, 7000 + i, 'Person $i'),
        ],
        size: const Size(400, 1400),
        scale: 3,
      );

      expect(_faces, findsNWidgets(10));
      expect(find.text('Person 9'), findsOneWidget);
      expect(find.text('Person 10', skipOffstage: false), findsNothing);
      expect(find.text('Person 11', skipOffstage: false), findsNothing);
      await run.search.stop(tester);
    });

    testWidgets('keeps the order the service gave', (tester) async {
      final run = await _search(
        tester,
        people: (s) => [
          _person(s, 7003, 'Cy'),
          _person(s, 7001, 'Ana Lee'),
          _person(s, 7002, 'Bo Kim'),
        ],
      );

      final lefts = [
        for (final name in ['Cy', 'Ana Lee', 'Bo Kim'])
          tester.getTopLeft(find.text(name)).dx,
      ];
      expect(lefts, [...lefts]..sort());
      await run.search.stop(tester);
    });

    testWidgets('shows the faces beside a search that found no titles', (
      tester,
    ) async {
      final run = await _search(
        tester,
        titles: [],
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      expect(_heading, findsOneWidget);
      expect(find.text('Ana Lee'), findsOneWidget);
      expect(find.textContaining('Nothing found'), findsWidgets);
      await run.search.stop(tester);
    });

    testWidgets('is on the first poster tab only', (tester) async {
      final run = await _search(
        tester,
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      await tester.tap(tab('Series (0)'));
      await tester.pumpAndSettle();
      expect(_heading, findsNothing);
      await tester.tap(tab('Movies (2)'));
      await tester.pumpAndSettle();
      expect(_heading, findsOneWidget);
      await run.search.stop(tester);
    });

    testWidgets('is on the poster wall as well as the list', (tester) async {
      final run = await _search(
        tester,
        layout: LibraryLayout.grid,
        size: const Size(840, 900),
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      expect(_heading, findsOneWidget);
      expect(find.text('Ana Lee'), findsOneWidget);
      expect(
        tester.getTopLeft(_heading).dy,
        lessThan(tester.getTopLeft(find.text('The Matrix').first).dy),
      );
      await run.search.stop(tester);
    });

    testWidgets('is not there while the search is still being answered', (
      tester,
    ) async {
      final run = await _search(
        tester,
        answer: false,
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      expect(_heading, findsNothing);
      run.search['Films'].answer([]);
      await step(tester);
      expect(_heading, findsNothing);
      run.wishes.answerTitles([title('The Matrix', 603)]);
      await tester.pumpAndSettle();
      expect(_heading, findsOneWidget);
      await run.search.stop(tester);
    });

    testWidgets('is not there when the service failed', (tester) async {
      final run = await _search(
        tester,
        answer: false,
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      run.search['Films'].answer([]);
      run.wishes.fail();
      await tester.pumpAndSettle();

      expect(_heading, findsNothing);
      expect(find.text('Ana Lee'), findsNothing);
      await run.search.stop(tester);
    });

    testWidgets('a new search clears the faces of the last one', (
      tester,
    ) async {
      final run = await _search(
        tester,
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );
      expect(_heading, findsOneWidget);

      run.wishes.people = [];
      await typeAndWait(tester, 'alien');
      expect(_heading, findsNothing);
      run.search['Films'].answer([]);
      run.wishes.answerTitles([title('Alien', 348)]);
      await tester.pumpAndSettle();

      expect(_heading, findsNothing);
      expect(find.text('Ana Lee'), findsNothing);
      await run.search.stop(tester);
    });
  });

  group('Tapping a face', () {
    testWidgets('opens that person and back returns to the same search', (
      tester,
    ) async {
      final run = await _search(
        tester,
        people: (s) => [
          _person(s, 7001, 'Ana Lee'),
          _person(s, 7002, 'Bo Kim'),
        ],
      );

      bool typing() =>
          tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus;
      expect(typing(), isTrue);
      await tester.tap(find.text('Bo Kim'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Wishes item 7002'), findsOneWidget);
      expect(find.text('Ana Lee'), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(typing(), isFalse);

      expect(find.widgetWithText(TextField, 'keanu'), findsOneWidget);
      expect(_heading, findsOneWidget);
      expect(find.text('The Matrix'), findsOneWidget);
      expect(run.search['Wishes'].terms, ['keanu']);
      await run.search.stop(tester);
    });

    testWidgets('opens the person from a row at text 3.0', (tester) async {
      final run = await _search(
        tester,
        scale: 3,
        size: const Size(400, 1400),
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      await tester.tap(find.text('Ana Lee'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Wishes item 7001'), findsOneWidget);
      await run.search.stop(tester);
    });

    testWidgets('is not a Hero, so a title poster never flies from a face', (
      tester,
    ) async {
      final run = await _search(
        tester,
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byType(Hero),
        ),
        findsNothing,
      );
      await run.search.stop(tester);
    });
  });

  group('People for a screen reader', () {
    testWidgets('are headed and each face reads name, known for, place', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final run = await _search(
        tester,
        people: (s) => [
          _person(s, 7001, 'Ana Lee', knownFor: 'The Matrix'),
          _person(s, 7002, 'Bo Kim', knownFor: null),
        ],
      );

      expect(tester.getSemantics(_heading).flagsCollection.isHeader, isTrue);
      expect(find.bySemanticsLabel('People, 2 titles'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Ana Lee, known for The Matrix, 1 of 2'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Bo Kim, 2 of 2'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Bo Kim, 2 of 2')),
        isSemantics(isButton: true, hasTapAction: true),
      );
      semantics.dispose();
      await run.search.stop(tester);
    });
  });

  group('People at large text', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fit at text $scale, ${brightness.name}, 320 dp wide', (
          tester,
        ) async {
          final run = await _search(
            tester,
            scale: scale,
            brightness: brightness,
            size: const Size(320, 1600),
            people: (s) => [
              _person(s, 7001, 'Ana Lee', knownFor: 'Up'),
              _person(s, 7002, 'Bo Kim', knownFor: 'Ran'),
            ],
          );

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
          await run.search.stop(tester);
        });
      }
    }

    testWidgets('meet the tap target guidelines at text 3.0', (tester) async {
      final semantics = tester.ensureSemantics();
      final run = await _search(
        tester,
        scale: 3,
        size: const Size(320, 1600),
        people: (s) => [_person(s, 7001, 'Ana Lee')],
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
      await run.search.stop(tester);
    });
  });

  group('People page margins', () {
    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      testWidgets('start at the page margin on a $width dp screen', (
        tester,
      ) async {
        final run = await _search(
          tester,
          size: Size(width, 900),
          people: (s) => [_person(s, 7001, 'Ana Lee')],
        );

        final margin = pageMargin(tester.element(find.byType(PeopleRail)));
        expect(tester.getTopLeft(_heading).dx, margin);
        await run.search.stop(tester);
      });
    }
  });

  group('People photos', () {
    bool network(Widget widget) =>
        widget is Image && widget.image is NetworkImage ||
        widget is Image && widget.image is ResizeImage;

    testWidgets('are asked for with artwork on', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final run = await _search(
        tester,
        people: (s) => [
          _person(s, 7001, 'Ana Lee', photo: true),
          _person(s, 7002, 'Bo Kim', photo: true),
        ],
      );
      await step(tester);

      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byWidgetPredicate(network, skipOffstage: false),
        ),
        findsWidgets,
      );
      await settle(tester);
      await tester.pump(const Duration(seconds: 11));
      await settle(tester);
      await tester.pump(const Duration(seconds: 11));
      await run.search.stop(tester);
    });

    testWidgets('are not asked for with artwork off', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final run = await _search(
        tester,
        artwork: false,
        people: (s) => [
          _person(s, 7001, 'Ana Lee', photo: true),
          _person(s, 7002, 'Bo Kim', photo: true),
        ],
      );

      expect(_faces, findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byType(Image, skipOffstage: false),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byType(FadeInImage, skipOffstage: false),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(PeopleRail),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).image != null,
            skipOffstage: false,
          ),
        ),
        findsNothing,
      );
      expect(counter.clients, 0);
      expect(find.text('AL'), findsOneWidget);
      await run.search.stop(tester);
    });
  });
}
