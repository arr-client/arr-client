library;

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/home/rails_data.dart';
import 'package:arr_client/features/home/tonight_sheet.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../text_fits.dart';
import 'services_strip_test.dart' show location, noon;
import 'support.dart';

const _offers = {
  CapabilityKind.calendar,
  CapabilityKind.health,
  CapabilityKind.queue,
  CapabilityKind.wanted,
  CapabilityKind.library,
  CapabilityKind.lookup,
  CapabilityKind.history,
};

final _now = DateTime(2026, 11, 26, 12);

ItemRef _ref(MediaKind kind, int id, {String instance = 'a'}) =>
    ItemRef(instanceId: instance, kind: kind, remoteId: id);

ImportedItem _episode(
  int series,
  int number,
  DateTime at, {
  String instance = 'a',
  bool withParent = true,
  List<MediaImage> images = const [],
}) => ImportedItem(
  title: 'Show $series - S01E$number - Pilot',
  groupTitle: 'Show $series',
  importedAt: at,
  itemRef: _ref(MediaKind.episode, series * 1000 + number, instance: instance),
  parentRef: withParent
      ? _ref(MediaKind.series, series, instance: instance)
      : null,
  images: images,
);

ImportedItem _movie(int id, DateTime at, {String instance = 'a'}) =>
    ImportedItem(
      title: 'Film $id',
      importedAt: at,
      itemRef: _ref(MediaKind.movie, id, instance: instance),
    );

ImportedItem _album(int id, int artist, DateTime at) => ImportedItem(
  title: 'Album $id',
  importedAt: at,
  itemRef: _ref(MediaKind.album, id),
  parentRef: _ref(MediaKind.artist, artist),
);

ServiceAnswer<ImportedItem> _answer(
  List<ImportedItem> items, {
  String instance = 'a',
  ImportCoverage? coverage,
}) => ServiceAnswer(
  instanceId: instance,
  name: instance,
  loading: false,
  value: coverage == null ? items : RecentImports(items, coverage: coverage),
);

List<(String, int, bool)> _summary(List<ImportGroup> groups) => [
  for (final group in groups) (group.title, group.count, group.atLeast),
];

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

void main() {
  group('grouping', () {
    final day = DateTime(2026, 11, 25, 18);

    test('many episodes of one series are one group with their count', () {
      final groups = recentlyAddedGroups([
        _answer([
          for (var i = 1; i <= 6; i++)
            _episode(1, i, day.add(Duration(minutes: i))),
        ]),
      ], _now);

      expect(_summary(groups), [('Show 1', 6, false)]);
      expect(groups.single.target, _ref(MediaKind.series, 1));
      expect(
        groups.single.latest.value.importedAt,
        day.add(const Duration(minutes: 6)),
      );
    });

    test('one busy series does not push the others off the rail', () {
      final groups = recentlyAddedGroups([
        _answer([
          for (var i = 1; i <= 40; i++)
            _episode(1, i, day.add(Duration(minutes: i))),
          for (var s = 2; s <= 10; s++)
            _movie(s, day.subtract(Duration(hours: s))),
        ]),
      ], _now);

      expect(groups, hasLength(10));
      expect(groups.first.count, 40);
      expect(groups.skip(1).every((group) => group.count == 1), isTrue);
    });

    test('two series are two groups, newest latest import first', () {
      final groups = recentlyAddedGroups([
        _answer([
          _episode(1, 1, day),
          _episode(2, 1, day.add(const Duration(hours: 2))),
          _episode(1, 2, day.add(const Duration(hours: 1))),
          _episode(2, 2, day.subtract(const Duration(hours: 3))),
          _episode(1, 3, day.subtract(const Duration(hours: 1))),
        ]),
      ], _now);

      expect(_summary(groups), [('Show 2', 2, false), ('Show 1', 3, false)]);
    });

    test(
      'a series of one episode is a group of one, a film is never grouped',
      () {
        final groups = recentlyAddedGroups([
          _answer([
            _episode(1, 1, day),
            _movie(5, day.subtract(const Duration(hours: 1))),
            _movie(6, day.subtract(const Duration(hours: 2))),
          ]),
        ], _now);

        expect(_summary(groups), [
          ('Show 1 - S01E1 - Pilot', 1, false),
          ('Film 5', 1, false),
          ('Film 6', 1, false),
        ]);
        expect(groups.map((group) => group.several), [false, false, false]);
        expect(groups[1].target, _ref(MediaKind.movie, 5));
      },
    );

    test('an episode without its series stays on its own', () {
      final groups = recentlyAddedGroups([
        _answer([
          _episode(1, 1, day, withParent: false),
          _episode(
            1,
            2,
            day.subtract(const Duration(hours: 1)),
            withParent: false,
          ),
        ]),
      ], _now);

      expect(groups, hasLength(2));
      expect(groups.map((group) => group.target?.kind), [
        MediaKind.episode,
        MediaKind.episode,
      ]);
    });

    test('only an episode under a series is grouped', () {
      ImportedItem item(int id, MediaKind kind, MediaKind parent) =>
          ImportedItem(
            title: 'Item $id',
            importedAt: day,
            itemRef: _ref(kind, id),
            parentRef: _ref(parent, 50),
          );
      final groups = recentlyAddedGroups([
        _answer([
          item(1, MediaKind.movie, MediaKind.series),
          item(2, MediaKind.movie, MediaKind.series),
          item(3, MediaKind.episode, MediaKind.artist),
          item(4, MediaKind.episode, MediaKind.artist),
          item(5, MediaKind.episode, MediaKind.series),
          item(6, MediaKind.episode, MediaKind.series),
        ]),
      ], _now);

      expect(groups.map((group) => group.count), [1, 1, 1, 1, 2]);
      expect(groups.map((group) => group.several), [
        false,
        false,
        false,
        false,
        true,
      ]);
    });

    test('the same series id on two services is two groups', () {
      final groups = recentlyAddedGroups([
        _answer([_episode(1, 1, day, instance: 'a')], instance: 'a'),
        _answer([_episode(1, 2, day, instance: 'b')], instance: 'b'),
      ], _now);

      expect(groups.map((group) => group.latest.instanceId), ['a', 'b']);
      expect(groups.map((group) => group.count), [1, 1]);
    });

    test('albums stay one poster each, even by one artist', () {
      final groups = newMusicGroups([
        _answer([
          _album(1, 9, DateTime(2026, 11, 25, 10)),
          _album(2, 9, DateTime(2026, 11, 25, 11)),
          _album(3, 8, DateTime(2026, 11, 24)),
        ]),
      ], _now);

      expect(_summary(groups), [
        ('Album 2', 1, false),
        ('Album 1', 1, false),
        ('Album 3', 1, false),
      ]);
      expect(groups.first.target, _ref(MediaKind.album, 2));
    });

    test('the window starts exactly 14 days back and counts only inside', () {
      final edge = _now.subtract(const Duration(days: recentlyAddedDays));
      final groups = recentlyAddedGroups([
        _answer([
          _episode(1, 1, edge),
          _episode(1, 2, edge.add(const Duration(minutes: 1))),
          _episode(1, 3, edge.subtract(const Duration(minutes: 1))),
          _episode(2, 1, edge.subtract(const Duration(seconds: 1))),
        ]),
      ], _now);

      expect(_summary(groups), [('Show 1', 2, false)]);
    });

    test('a capped read says at least, a complete read does not', () {
      List<ImportGroup> read(ImportCoverage? coverage) => recentlyAddedGroups([
        _answer([
          _episode(1, 1, day),
          _episode(1, 2, day),
          _episode(1, 3, day),
        ], coverage: coverage),
      ], _now);

      expect(read(ImportCoverage.capped).single.atLeast, isTrue);
      expect(read(ImportCoverage.interrupted).single.atLeast, isTrue);
      expect(read(ImportCoverage.complete).single.atLeast, isFalse);
      expect(read(null).single.atLeast, isFalse);
      expect(read(ImportCoverage.capped).single.count, 3);
    });

    test('a capped read marks a series as at least, never a film', () {
      final groups = recentlyAddedGroups([
        _answer([
          _movie(5, day),
          _episode(1, 1, day.subtract(const Duration(hours: 1))),
        ], coverage: ImportCoverage.capped),
      ], _now);

      expect(groups.map((group) => group.atLeast), [false, true]);
      expect(groups.map((group) => group.several), [false, false]);
    });

    test('a cut off read of one service does not mark another', () {
      final groups = recentlyAddedGroups([
        _answer(
          [
            _episode(1, 1, day, instance: 'a'),
            _episode(1, 2, day, instance: 'a'),
          ],
          instance: 'a',
          coverage: ImportCoverage.capped,
        ),
        _answer(
          [
            _episode(2, 1, day, instance: 'b'),
            _episode(2, 2, day, instance: 'b'),
          ],
          instance: 'b',
          coverage: ImportCoverage.complete,
        ),
      ], _now);

      expect(groups.map((group) => group.atLeast), [true, false]);
    });

    test('the rail holds 20 groups however many episodes arrived', () {
      final groups = recentlyAddedGroups([
        _answer([
          for (var s = 1; s <= 25; s++) ...[
            _episode(s, 1, day.subtract(Duration(minutes: s))),
            _episode(s, 2, day.subtract(Duration(minutes: s))),
          ],
        ]),
      ], _now);

      expect(groups, hasLength(feedRailLimit));
      expect(groups.every((group) => group.count == 2), isTrue);
      expect(groups.last.title, 'Show 20');
    });

    test('a group is titled by its series and opens the series', () {
      final group = recentlyAddedGroups([
        _answer([_episode(4, 2, day), _episode(4, 3, day)]),
      ], _now).single;

      expect(group.title, 'Show 4');
      expect(group.kind, MediaKind.series);
      expect(group.several, isTrue);
    });
  });

  group('on Home', () {
    Future<HomeHarness> open(
      WidgetTester tester, {
      required void Function(HomeHarness home, String films) seed,
      Size size = const Size(400, 3600),
      double textScale = 1,
      bool trueBlack = false,
      bool artwork = true,
      ArtworkSpy? spy,
      List<ItemRef>? opened,
    }) async {
      final home = await HomeHarness.start(
        tester,
        now: noon,
        size: size,
        offers: _offers,
      );
      final films = home.ids['Films']!;
      home.server('Films').library = FakeLibrary()
        ..route = (ref) {
          opened?.add(ref);
          throw UnimplementedError();
        };
      seed(home, films);
      if (!artwork) {
        await home.app.services.preferences.setLoadThirdPartyArtwork(false);
      }
      await home.pump(
        tester,
        textScale: textScale,
        trueBlack: trueBlack,
        overrides: [?spy?.override],
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));
      return home;
    }

    Future<void> finish(WidgetTester tester, HomeHarness home) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 11));
      await home.app.stop(tester);
    }

    void add(HomeHarness home, List<ImportedItem> items) =>
        home.server('Films').imports.addAll(items);

    ImportedItem episode(
      String films,
      int series,
      int number,
      DateTime at, {
      List<MediaImage> images = const [],
    }) => _episode(series, number, at, instance: films, images: images);

    ImportedItem film(String films, int id, DateTime at) =>
        _movie(id, at, instance: films);

    Finder card(String title) => find
        .ancestor(
          of: find.text(title, skipOffstage: false),
          matching: find.byType(PosterCard, skipOffstage: false),
        )
        .first;

    final yesterday = DateTime(2026, 11, 25, 18);

    testWidgets('one series with many episodes is one card with its count', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await open(
        tester,
        seed: (home, films) => add(home, [
          for (var i = 1; i <= 6; i++)
            episode(films, 1, i, yesterday.add(Duration(minutes: i))),
          episode(films, 2, 1, yesterday.subtract(const Duration(hours: 1))),
          film(films, 7, yesterday.subtract(const Duration(hours: 2))),
        ]),
      );

      expect(find.byType(PosterCard), findsNWidgets(3));
      expect(card('Show 1'), findsOneWidget);
      expect(card('Show 2 - S01E1 - Pilot'), findsOneWidget);
      expect(card('Film 7'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PosterCard),
          matching: find.textContaining('Show 1 -'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: card('Show 1'), matching: find.text('+6')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card('Show 2 - S01E1 - Pilot'),
          matching: find.text('Yesterday'),
        ),
        findsOneWidget,
      );
      expect(find.text('1 episode'), findsNothing);
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Show 1, Downloaded, 6 episodes added, Yesterday, .*of 3$'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await finish(tester, home);
    });

    testWidgets('a cut off read says at least', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await open(
        tester,
        seed: (home, films) {
          home.server('Films').importCoverage = ImportCoverage.capped;
          add(home, [
            for (var i = 1; i <= 3; i++) episode(films, 1, i, yesterday),
          ]);
        },
      );

      expect(
        find.descendant(of: card('Show 1'), matching: find.text('3+')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^Show 1, Downloaded, At least 3 episodes added, Yesterday, '
            r'.*1 of 1$',
          ),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await finish(tester, home);
    });

    testWidgets('the card opens the series, not an episode', (tester) async {
      final opened = <ItemRef>[];
      final home = await open(
        tester,
        opened: opened,
        seed: (home, films) => add(home, [
          for (var i = 1; i <= 4; i++) episode(films, 3, i, yesterday),
        ]),
      );

      await tester.tap(card('Show 3'));
      await tester.pumpAndSettle();

      expect(opened, hasLength(1));
      expect(opened.single.kind, MediaKind.series);
      expect(opened.single.remoteId, 3);
      expect(location(tester), '/instances/${home.ids['Films']}/item');
      expect(find.text('Show 3'), findsOneWidget);
      expect(find.textContaining('Pilot'), findsNothing);
      await finish(tester, home);
    });

    testWidgets('an exact count is not cut off at 300% text on 320 dp', (
      tester,
    ) async {
      final home = await open(
        tester,
        size: const Size(320, 3600),
        textScale: 3,
        seed: (home, films) => add(home, [
          for (var i = 1; i <= 12; i++) episode(films, 1, i, yesterday),
        ]),
      );

      final caption = find.text('+12', skipOffstage: false);
      expectTextFits(caption);
      final paragraph = tester.renderObject(caption.first) as RenderParagraph;
      expect(paragraph.didExceedMaxLines, isFalse);
      await finish(tester, home);
    });

    testWidgets('a lone episode keeps its title and still opens the series', (
      tester,
    ) async {
      final opened = <ItemRef>[];
      final home = await open(
        tester,
        opened: opened,
        seed: (home, films) => add(home, [episode(films, 5, 1, yesterday)]),
      );

      expect(card('Show 5 - S01E1 - Pilot'), findsOneWidget);
      expect(
        find.descendant(
          of: card('Show 5 - S01E1 - Pilot'),
          matching: find.text('Yesterday'),
        ),
        findsOneWidget,
      );
      await tester.tap(card('Show 5 - S01E1 - Pilot'));
      await tester.pumpAndSettle();

      expect(opened.single.kind, MediaKind.series);
      expect(opened.single.remoteId, 5);
      expect(find.text('Show 5'), findsOneWidget);
      expect(find.textContaining('Pilot'), findsNothing);
      await finish(tester, home);
    });

    testWidgets('More picks offers a series once however many episodes', (
      tester,
    ) async {
      final home = await open(
        tester,
        seed: (home, films) => add(home, [
          for (var i = 1; i <= 5; i++)
            episode(films, 1, i, DateTime(2026, 11, 26, 8, i)),
          for (var i = 1; i <= 3; i++)
            episode(films, 2, i, DateTime(2026, 11, 26, 7, i)),
          film(films, 7, DateTime(2026, 11, 26, 6)),
        ]),
      );

      await tester.tap(find.widgetWithText(TextButton, 'More picks'));
      await tester.pumpAndSettle();

      final sheet = find.byType(TonightSheet);
      expect(sheet, findsOneWidget);
      final inSheet = find.descendant(
        of: sheet,
        matching: find.textContaining('Show'),
      );
      final shown = [
        for (final element in inSheet.evaluate()) (element.widget as Text).data,
      ];
      expect(shown.toSet().length, shown.length);
      expect(shown, everyElement(isIn(['Show 1', 'Show 2'])));
      expect(shown, isNotEmpty);
      expect(
        find.descendant(of: sheet, matching: find.textContaining('S01E')),
        findsNothing,
      );
      await finish(tester, home);
    });

    testWidgets('with artwork off no image is requested or built', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final home = await open(
        tester,
        artwork: false,
        spy: spy,
        seed: (home, films) => add(home, [
          for (var i = 1; i <= 3; i++)
            episode(films, 1, i, yesterday, images: _poster('series')),
        ]),
      );

      expect(spy.served, isEmpty);
      final images = [
        for (final element
            in find.byType(Image, skipOffstage: false).evaluate())
          _unwrapped((element.widget as Image).image),
      ];
      expect(images.whereType<NetworkImage>(), isEmpty);
      expect(images, isEmpty);
      expect(
        find.descendant(
          of: card('Show 1'),
          matching: find.byType(ArtworkPlaceholder),
        ),
        findsOneWidget,
      );
      await finish(tester, home);
    });

    testWidgets('with artwork on the series poster is asked for', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final home = await open(
        tester,
        spy: spy,
        seed: (home, films) => add(home, [
          for (var i = 1; i <= 3; i++)
            episode(films, 1, i, yesterday, images: _poster('series')),
        ]),
      );

      expect(
        spy.served,
        contains(Uri.parse('https://images.invalid/series.jpg')),
      );
      final shown = tester.widget<PosterCard>(card('Show 1'));
      expect(shown.images.map((image) => image.remoteUrl), [
        Uri.parse('https://images.invalid/series.jpg'),
      ]);
      expect(
        find.descendant(of: card('Show 1'), matching: find.byType(Image)),
        findsOneWidget,
      );
      await finish(tester, home);
    });

    testWidgets('a card is at least 48 dp each way and a tap on it opens', (
      tester,
    ) async {
      final opened = <ItemRef>[];
      final home = await open(
        tester,
        size: const Size(320, 3600),
        opened: opened,
        seed: (home, films) => add(home, [
          for (var i = 1; i <= 2; i++) episode(films, 1, i, yesterday),
        ]),
      );

      final size = tester.getSize(card('Show 1'));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      final target = tester.getSize(
        find.descendant(of: card('Show 1'), matching: find.byType(InkWell)),
      );
      expect(target.width, greaterThanOrEqualTo(48));
      expect(target.height, greaterThanOrEqualTo(48));
      await tester.tapAt(tester.getCenter(card('Show 1')));
      await tester.pumpAndSettle();
      expect(opened, hasLength(1));
      await finish(tester, home);
    });

    for (final (name, dark, black) in [
      ('light', false, false),
      ('dark', true, false),
      ('true black', true, true),
    ]) {
      testWidgets('fits 320 dp from 100% to 300% text and is accessible, '
          '$name', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        final home = await open(
          tester,
          size: const Size(320, 3600),
          trueBlack: black,
          seed: (home, films) {
            home.server('Films').importCoverage = ImportCoverage.capped;
            add(home, [
              for (var i = 1; i <= 12; i++)
                ImportedItem(
                  title: 'A Very Long Series Title That Must Wrap - E$i',
                  groupTitle:
                      'A Very Long Series Title That Must Wrap Over Lines',
                  importedAt: yesterday,
                  itemRef: _ref(MediaKind.episode, 900 + i, instance: films),
                  parentRef: _ref(MediaKind.series, 9, instance: films),
                ),
            ]);
          },
        );

        for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(tester.takeException(), isNull);
          expectTextFits(
            find.textContaining('A Very Long Series', skipOffstage: false),
          );
          final caption = find.text('12+', skipOffstage: false);
          expectTextFits(caption);
          final paragraph =
              tester.renderObject(caption.first) as RenderParagraph;
          expect(
            paragraph.didExceedMaxLines,
            isFalse,
            reason: 'the caption is cut off at ${scale}x',
          );
        }
        await expectAccessibleThroughout(
          tester,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        semantics.dispose();
        await finish(tester, home);
      });
    }
  });
}

ImageProvider<Object> _unwrapped(ImageProvider<Object> image) =>
    image is ResizeImage ? _unwrapped(image.imageProvider) : image;
