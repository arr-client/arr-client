import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import 'app.dart';

const _photo = MediaImage(type: MediaImageType.headshot);

class _Loader implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) =>
      NetworkImage('http://images.invalid/${image.type.name}.png');
}

class _Pixel implements ArtworkLoader {
  static final _bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
    '60e6kgAAAABJRU5ErkJggg==',
  );

  @override
  ImageProvider<Object>? image(MediaImage image) => MemoryImage(_bytes);
}

class _Off implements ArtworkLoader {
  final asked = <MediaImage>[];

  @override
  ImageProvider<Object>? image(MediaImage image) {
    asked.add(image);
    return null;
  }
}

class _Counting extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

PersonFace _face(
  int index, {
  String? knownFor = 'The Matrix',
  MediaImage? photo = _photo,
  ArtworkLoader? artwork,
  List<int>? opened,
  String? name,
}) => PersonFace(
  name: name ?? 'Person $index',
  knownFor: knownFor,
  photo: photo,
  artwork: artwork,
  onOpen: () => opened?.add(index),
);

Widget _page(
  List<PersonFace> faces, {
  double? textScale,
  TextDirection? direction,
}) {
  final body = ListView(children: [PeopleRail(faces: faces)]);
  return testApp(
    direction == null
        ? body
        : Directionality(textDirection: direction, child: body),
    textScale: textScale,
  );
}

Widget _themed(ThemeData theme, List<PersonFace> faces) => MaterialApp(
  theme: theme,
  localizationsDelegates: uiLocalizationsDelegates,
  supportedLocales: UiLocalizations.supportedLocales,
  home: Scaffold(
    body: ListView(children: [PeopleRail(faces: faces)]),
  ),
);

Finder get _cards => find.byType(PersonFaceCard);

Finder get _rows => find.byType(PersonFaceRow);

void main() {
  group('the People rail', () {
    testWidgets('shows a heading and one face per person, in order', (
      tester,
    ) async {
      await tester.pumpWidget(_page([for (var i = 0; i < 3; i++) _face(i)]));

      expect(find.byType(SectionHeading), findsOneWidget);
      expect(find.text('People'), findsOneWidget);
      expect(_cards, findsNWidgets(3));
      final names = [
        for (final card in tester.widgetList<PersonFaceCard>(_cards))
          card.face.name,
      ];
      expect(names, ['Person 0', 'Person 1', 'Person 2']);
      final lefts = [
        for (var i = 0; i < 3; i++) tester.getTopLeft(_cards.at(i)).dx,
      ];
      expect(lefts, [...lefts]..sort());
      expect(lefts.toSet(), hasLength(3));
    });

    testWidgets('names one known-for title under each name', (tester) async {
      await tester.pumpWidget(
        _page([_face(0, knownFor: 'The Matrix'), _face(1, knownFor: 'Heat')]),
      );

      expect(find.text('Known for The Matrix'), findsOneWidget);
      expect(find.text('Known for Heat'), findsOneWidget);
    });

    testWidgets('has no known-for line for a person without one', (
      tester,
    ) async {
      await tester.pumpWidget(_page([_face(0, knownFor: null)]));

      expect(find.textContaining('Known for'), findsNothing);
      expect(find.text('Person 0'), findsOneWidget);
    });

    testWidgets('shows at most ten faces and none beyond', (tester) async {
      await tester.pumpWidget(_page([for (var i = 0; i < 14; i++) _face(i)]));

      expect(peopleShown, 10);
      expect(tester.widget<PosterRail>(find.byType(PosterRail)).itemCount, 10);
      final rail = find.byType(Scrollable).last;
      await tester.dragUntilVisible(
        find.text('Person 9'),
        rail,
        const Offset(-200, 0),
      );
      expect(find.text('Person 9'), findsOneWidget);
      await tester.drag(rail, const Offset(-3000, 0));
      await tester.pumpAndSettle();
      expect(find.text('Person 10', skipOffstage: false), findsNothing);
      expect(find.text('Person 13', skipOffstage: false), findsNothing);
    });

    testWidgets('shows ten of exactly ten and nine of nine', (tester) async {
      await tester.pumpWidget(_page([for (var i = 0; i < 10; i++) _face(i)]));
      expect(tester.widget<PosterRail>(find.byType(PosterRail)).itemCount, 10);

      await tester.pumpWidget(_page([for (var i = 0; i < 9; i++) _face(i)]));
      expect(tester.widget<PosterRail>(find.byType(PosterRail)).itemCount, 9);
    });

    testWidgets('is nothing at all, not even a heading, with nobody to show', (
      tester,
    ) async {
      await tester.pumpWidget(_page(const []));

      expect(find.byType(PosterRail), findsNothing);
      expect(find.text('People'), findsNothing);
      expect(find.byType(SectionHeading), findsNothing);
      expect(_cards, findsNothing);
    });

    testWidgets('opens the person that was tapped', (tester) async {
      final opened = <int>[];
      await tester.pumpWidget(
        _page([for (var i = 0; i < 3; i++) _face(i, opened: opened)]),
      );

      await tester.tap(find.text('Person 1'));
      await tester.pump();

      expect(opened, [1]);
    });

    testWidgets('opens the person from the photo as well as the name', (
      tester,
    ) async {
      final opened = <int>[];
      await tester.pumpWidget(
        _page([for (var i = 0; i < 3; i++) _face(i, opened: opened)]),
      );

      await tester.tapAt(tester.getCenter(_cards.at(2)) - const Offset(0, 50));
      await tester.pump();

      expect(opened, [2]);
    });

    testWidgets('is not a Hero, so it never flies like a poster', (
      tester,
    ) async {
      await tester.pumpWidget(_page([_face(0), _face(1)]));

      expect(find.byType(Hero), findsNothing);
    });

    testWidgets('cleans a name that holds line breaks', (tester) async {
      await tester.pumpWidget(
        _page([_face(0, name: 'Keanu\nReeves', knownFor: 'The\nMatrix')]),
      );

      expect(find.text('Keanu Reeves'), findsOneWidget);
      expect(find.text('Known for The Matrix'), findsOneWidget);
    });
  });

  group('the People rail for a screen reader', () {
    testWidgets('is headed People and counts its faces', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_page([for (var i = 0; i < 3; i++) _face(i)]));

      expect(
        tester.getSemantics(find.text('People')).flagsCollection.isHeader,
        isTrue,
      );
      expect(find.bySemanticsLabel('People, 3 titles'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('reads each face as name, known for title, then its place', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _page([
          _face(0, name: 'Keanu Reeves', knownFor: 'The Matrix'),
          _face(1, name: 'Carrie-Anne Moss', knownFor: 'Memento'),
        ]),
      );

      expect(
        find.bySemanticsLabel('Keanu Reeves, known for The Matrix, 1 of 2'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Carrie-Anne Moss, known for Memento, 2 of 2'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('reads a face without a known-for title as its name only', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_page([_face(0, knownFor: null)]));

      expect(find.bySemanticsLabel('Person 0, 1 of 1'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('known for')), findsNothing);
      handle.dispose();
    });

    testWidgets('lists the faces in reading order, each a button', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_page([for (var i = 0; i < 3; i++) _face(i)]));

      final nodes = [
        for (var i = 0; i < 3; i++) tester.getSemantics(_cards.at(i)),
      ];
      for (final (index, node) in nodes.indexed) {
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.label, startsWith('Person $index,'));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      }
      final order = [
        for (var i = 0; i < 3; i++) tester.getTopLeft(_cards.at(i)).dx,
      ];
      expect(order, [...order]..sort());
      handle.dispose();
    });

    testWidgets('does not read the photo or the visible text a second time', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_page([_face(0)]));

      expect(find.bySemanticsLabel('Known for The Matrix'), findsNothing);
      expect(find.bySemanticsLabel('Person 0'), findsNothing);
      handle.dispose();
    });
  });

  group('the People rail tap target', () {
    testWidgets('is at least 48 dp each way, and the minimum is pinned', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_page([for (var i = 0; i < 3; i++) _face(i)]));

      expect(PersonFaceCard.minTarget, 48);
      for (var i = 0; i < 3; i++) {
        final ink = find.descendant(
          of: _cards.at(i),
          matching: find.byType(InkWell),
        );
        expect(tester.getSize(ink).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(ink).height, greaterThanOrEqualTo(48));
        final floor = tester.widget<ConstrainedBox>(
          find
              .descendant(
                of: _cards.at(i),
                matching: find.byType(ConstrainedBox),
              )
              .first,
        );
        expect(floor.constraints.minWidth, 48);
        expect(floor.constraints.minHeight, 48);
      }
    });

    testWidgets('meets the Android and labelled tap target guidelines', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(_page([for (var i = 0; i < 3; i++) _face(i)]));

      await expectAccessibleTargets(tester);
      handle.dispose();
    });

    testWidgets('stays at least 48 dp at text 3.0 on a narrow screen', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth);
      await tester.pumpWidget(
        _page([for (var i = 0; i < 3; i++) _face(i)], textScale: 3),
      );

      expect(_cards, findsNothing);
      expect(_rows, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        final ink = find.descendant(
          of: _rows.at(i),
          matching: find.byType(InkWell),
        );
        final size = tester.getSize(ink);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
        final floor = tester.widget<ConstrainedBox>(
          find
              .descendant(
                of: _rows.at(i),
                matching: find.byType(ConstrainedBox),
              )
              .first,
        );
        expect(floor.constraints.minHeight, 48);
      }
    });

    testWidgets('opens a person from a row at text 3.0', (tester) async {
      final opened = <int>[];
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(
        _page([
          for (var i = 0; i < 3; i++) _face(i, opened: opened),
        ], textScale: 3),
      );

      await tester.ensureVisible(find.text('Person 2'));
      await tester.pump();
      await tester.tap(find.text('Person 2'));
      await tester.pump();

      expect(opened, [2]);
    });
  });

  group('the People rail at large text', () {
    final themes = {
      'light': ArrTheme.light(),
      'dark': ArrTheme.dark(),
      'true black': ArrTheme.dark(trueBlack: true),
    };

    for (final MapEntry(key: label, value: theme) in themes.entries) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fits at text $scale, $label, 320 dp wide', (tester) async {
          useScreenSize(tester, narrowWidth, 900);
          useTextScale(tester, scale);
          await tester.pumpWidget(
            _themed(theme, [
              _face(0, name: 'Ana Lee', knownFor: 'Up'),
              _face(1, name: 'Bo Kim', knownFor: 'Ran'),
            ]),
          );
          await tester.pump();

          expect(
            MediaQuery.textScalerOf(tester.element(find.byType(PeopleRail)))
                .scale(14),
            closeTo(14 * scale, 0.001),
          );
          expect(_cards, scale < 1.5 ? findsNWidgets(2) : findsNothing);
          expect(_rows, scale < 1.5 ? findsNothing : findsNWidgets(2));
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

    testWidgets('keeps the whole rail inside a 320 dp screen at text 3.0', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth, 900);
      useTextScale(tester, 3);
      await tester.pumpWidget(
        _themed(ArrTheme.light(), [_face(0), _face(1), _face(2)]),
      );
      await tester.pump();

      expect(tester.getSize(find.byType(PeopleRail)).width, narrowWidth);
      expect(tester.takeException(), isNull);
    });
  });

  group('the People rail margins and direction', () {
    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      testWidgets('starts at the page margin on a $width dp screen', (
        tester,
      ) async {
        useScreenSize(tester, width, 900);
        await tester.pumpWidget(_page([for (var i = 0; i < 3; i++) _face(i)]));

        final margin = pageMargin(tester.element(find.byType(PeopleRail)));
        expect(tester.getTopLeft(find.text('People')).dx, margin);
        expect(tester.getTopLeft(_cards.first).dx, margin);
      });
    }

    testWidgets('mirrors for a right-to-left language', (tester) async {
      useScreenSize(tester, 600, 900);
      await tester.pumpWidget(
        _page([
          for (var i = 0; i < 3; i++) _face(i),
        ], direction: TextDirection.rtl),
      );

      final margin = pageMargin(tester.element(find.byType(PeopleRail)));
      expect(tester.getTopRight(find.byType(SectionHeading)).dx, 600 - margin);
      expect(
        tester.getTopRight(_cards.first).dx,
        lessThanOrEqualTo(600 - margin + 0.5),
      );
      expect(
        tester.getTopRight(_cards.first).dx,
        greaterThan(tester.getTopRight(_cards.at(1)).dx),
      );
    });
  });

  group('the People list at text 3.0', () {
    testWidgets('is headed People and counts its faces', (tester) async {
      final handle = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(
        _page([for (var i = 0; i < 3; i++) _face(i)], textScale: 3),
      );

      expect(
        tester.getSemantics(find.text('People')).flagsCollection.isHeader,
        isTrue,
      );
      expect(find.bySemanticsLabel('People, 3 titles'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('reads each row as name, known for title, then its place', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(
        _page([
          _face(0, name: 'Ana Lee', knownFor: 'Up'),
          _face(1, name: 'Bo Kim', knownFor: null),
        ], textScale: 3),
      );

      expect(
        find.bySemanticsLabel('Ana Lee, known for Up, 1 of 2'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Bo Kim, 2 of 2'), findsOneWidget);
      for (final label in ['Ana Lee, known for Up, 1 of 2', 'Bo Kim, 2 of 2']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(isButton: true, hasTapAction: true, label: label),
        );
      }
      handle.dispose();
    });

    testWidgets('lists the rows top to bottom in the order given', (
      tester,
    ) async {
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(
        _page([for (var i = 0; i < 4; i++) _face(i)], textScale: 3),
      );

      final tops = [
        for (var i = 0; i < 4; i++) tester.getTopLeft(_rows.at(i)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(tops.toSet(), hasLength(4));
    });

    testWidgets('caps at ten rows', (tester) async {
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(
        _page([for (var i = 0; i < 14; i++) _face(i)], textScale: 3),
      );

      expect(_rows, findsNWidgets(10));
      expect(find.text('Person 10', skipOffstage: false), findsNothing);
    });

    testWidgets('starts at the page margin, mirrored in right-to-left', (
      tester,
    ) async {
      useScreenSize(tester, 360, 900);
      await tester.pumpWidget(
        _page([_face(0)], textScale: 3, direction: TextDirection.rtl),
      );

      final margin = pageMargin(tester.element(find.byType(PeopleRail)));
      expect(tester.getTopRight(find.byType(SectionHeading)).dx, 360 - margin);
      expect(tester.getTopRight(_rows.first).dx, 360);
      final photo = find.descendant(
        of: _rows.first,
        matching: find.byType(ClipOval),
      );
      expect(tester.getTopRight(photo).dx, 360 - margin);
    });

    testWidgets('is nothing for nobody', (tester) async {
      await tester.pumpWidget(_page(const [], textScale: 3));

      expect(find.text('People'), findsNothing);
      expect(_rows, findsNothing);
    });

    testWidgets('meets the tap target guidelines in light and dark', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(
        _page([for (var i = 0; i < 3; i++) _face(i)], textScale: 3),
      );

      await expectAccessibleTargets(tester);
      handle.dispose();
    });
  });

  group('the People rail becomes rows from text 150%', () {
    for (final (scale, rows) in [
      (1.0, false),
      (1.2, false),
      (1.4, false),
      (1.49, false),
      (1.5, true),
      (1.51, true),
      (2.0, true),
    ]) {
      testWidgets('at text $scale it is ${rows ? 'rows' : 'cards'}', (
        tester,
      ) async {
        useScreenSize(tester, narrowWidth, 900);
        await tester.pumpWidget(_page([_face(0), _face(1)], textScale: scale));

        expect(_rows, rows ? findsNWidgets(2) : findsNothing);
        expect(_cards, rows ? findsNothing : findsNWidgets(2));
      });
    }

    testWidgets('a row photo is 56 dp across', (tester) async {
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(_page([_face(0)], textScale: 2));

      expect(PersonFaceRow.photo, 56);
      final photo = find.descendant(
        of: _rows.first,
        matching: find.byType(ClipOval),
      );
      expect(tester.getSize(photo), const Size(56, 56));
    });

    testWidgets('a row photo is asked for at text 2.0', (tester) async {
      final loader = _Off();
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(
        _page([
          for (var i = 0; i < 3; i++) _face(i, artwork: loader),
        ], textScale: 2),
      );

      expect(_rows, findsNWidgets(3));
      expect(loader.asked, hasLength(3));
      for (final image in loader.asked) {
        expect(image.type, MediaImageType.headshot);
      }
    });

    testWidgets('a row photo is built when artwork is on', (tester) async {
      useScreenSize(tester, narrowWidth, 900);
      await tester.pumpWidget(
        _page([
          for (var i = 0; i < 3; i++) _face(i, artwork: _Pixel()),
        ], textScale: 2),
      );
      await tester.pump();

      expect(_rows, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        expect(
          find.descendant(of: _rows.at(i), matching: find.byType(Image)),
          findsOneWidget,
        );
      }
    });

    testWidgets('with artwork off a row builds and fetches no photo', (
      tester,
    ) async {
      final counter = _Counting();
      final loader = _Off();
      useScreenSize(tester, narrowWidth, 900);
      await HttpOverrides.runWithHttpOverrides(() async {
        await tester.pumpWidget(
          _page([
            for (var i = 0; i < 3; i++) _face(i, artwork: loader),
          ], textScale: 2),
        );
        await tester.pump();

        expect(_rows, findsNWidgets(3));
        expect(find.byType(Image), findsNothing);
        expect(find.byType(FadeInImage), findsNothing);
        expect(counter.clients, 0);
      }, counter);
    });
  });

  group('the People rail artwork', () {
    testWidgets('asks the loader for each photo it shows', (tester) async {
      final loader = _Off();
      await tester.pumpWidget(
        _page([for (var i = 0; i < 3; i++) _face(i, artwork: loader)]),
      );

      expect(loader.asked, hasLength(3));
      for (final image in loader.asked) {
        expect(image.type, MediaImageType.headshot);
      }
    });

    testWidgets('with artwork off no image is built and no request is made', (
      tester,
    ) async {
      final counter = _Counting();
      final loader = _Off();
      await HttpOverrides.runWithHttpOverrides(() async {
        await tester.pumpWidget(
          _page([for (var i = 0; i < 3; i++) _face(i, artwork: loader)]),
        );
        await tester.pump();

        expect(find.byType(Image), findsNothing);
        expect(find.byType(FadeInImage), findsNothing);
        expect(find.byType(ResizeImage), findsNothing);
        final decorated = find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).image != null,
        );
        expect(decorated, findsNothing);
        expect(counter.clients, 0);
        expect(find.text('Person 0'), findsOneWidget);
      }, counter);
    });

    testWidgets('the counter does see a photo that is asked for', (
      tester,
    ) async {
      final counter = _Counting();
      await HttpOverrides.runWithHttpOverrides(() async {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _page([for (var i = 0; i < 3; i++) _face(i, artwork: _Loader())]),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump();

        expect(find.byType(Image), findsWidgets);
        expect(counter.clients, greaterThan(0));
      }, counter);
      tester.takeException();
    });

    testWidgets('shows initials in place of a person with no photo', (
      tester,
    ) async {
      await tester.pumpWidget(
        _page([_face(0, name: 'Keanu Reeves', photo: null)]),
      );

      expect(find.byType(Image), findsNothing);
      expect(find.text('KR'), findsOneWidget);
    });
  });
}
