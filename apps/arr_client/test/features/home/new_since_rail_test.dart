library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/home/new_since_data.dart';
import 'package:arr_client/features/home/new_since_rail.dart';
import 'package:arr_client/features/home/rails_data.dart';
import 'package:arr_client/features/home/tonight_pick.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/fake_library.dart';
import '../../text_fits.dart';
import '../activity/queue/support.dart' show go;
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

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

DateTime _ago(Duration gap) => noon.subtract(gap);

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

Future<DateTime?> _stored(HomeHarness home) async =>
    (await home.app.services.preferences.homeLastLook(
      await home.app.activeProfile,
    ))?.toLocal();

Future<HomeHarness> _open(
  WidgetTester tester, {
  DateTime? marker,
  DateTime? now,
  void Function(HomeHarness home)? arrive,
  Size size = const Size(400, 3600),
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  bool rtl = false,
  ArtworkSpy? spy,
  List<ItemRef>? opened,
  bool pump = true,
  DisplayPreferences display = const DisplayPreferences(),
}) async {
  final home = await HomeHarness.start(
    tester,
    now: now ?? noon,
    size: size,
    offers: _offers,
  );
  home.server('Films').library = FakeLibrary(items: <LibraryItem>[])
    ..route = (ref) {
      opened?.add(ref);
      throw UnimplementedError();
    };
  arrive?.call(home);
  if (marker != null) {
    await home.app.services.preferences.saveHomeLastLook(
      await home.app.activeProfile,
      marker,
    );
  }
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  if (pump) {
    await home.pump(
      tester,
      textScale: textScale,
      trueBlack: trueBlack,
      rtl: rtl,
      display: display,
      overrides: [?spy?.override],
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 100));
  }
  return home;
}

Future<void> _dwell(WidgetTester tester) async {
  await tester.pump(newSinceDwell + const Duration(seconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

void _arrive(HomeHarness home, Map<String, Duration> titles) {
  var id = 100;
  titles.forEach((title, gap) {
    home.imported(
      'Films',
      title,
      _ago(gap),
      id: id++,
      images: _poster(title.replaceAll(' ', '')),
    );
  });
}

Finder _rail() => find.byType(NewSinceRail);

Finder _cards() => find.descendant(
  of: _rail(),
  matching: find.byType(PosterCard, skipOffstage: false),
);

int _count(WidgetTester tester) => tester
    .widget<PosterRail>(
      find.descendant(of: _rail(), matching: find.byType(PosterRail)),
    )
    .itemCount;

Finder _card(String title) => find.descendant(
  of: _rail(),
  matching: find.byWidgetPredicate(
    (widget) => widget is PosterCard && widget.title == title,
    skipOffstage: false,
  ),
);

List<String> _titles(WidgetTester tester) => [
  for (final element in _cards().evaluate())
    (element.widget as PosterCard).title,
];

Finder _heading() =>
    find.descendant(of: _rail(), matching: find.byType(SectionHeading));

String _headingText(WidgetTester tester) =>
    tester.widget<SectionHeading>(_heading()).text;

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

void main() {
  group('logic', () {
    test('there is no start without a marker', () {
      expect(newSinceStart(null, noon), isNull);
    });

    test('a gap shorter than three hours has no start and three hours has '
        'one', () {
      final marker = _ago(const Duration(hours: 2, minutes: 59, seconds: 59));
      expect(newSinceStart(marker, noon), isNull);
      final exact = _ago(const Duration(hours: 3));
      expect(newSinceStart(exact, noon), exact);
    });

    test('a marker in the future has no start', () {
      expect(newSinceStart(noon.add(const Duration(minutes: 1)), noon), isNull);
      expect(newSinceStart(noon.add(const Duration(days: 40)), noon), isNull);
    });

    test('a gap over thirty days starts thirty days back', () {
      final far = _ago(const Duration(days: 45));
      expect(newSinceStart(far, noon), _ago(const Duration(days: 30)));
      final edge = _ago(const Duration(days: 30));
      expect(newSinceStart(edge, noon), edge);
      final inside = _ago(const Duration(days: 29, hours: 23));
      expect(newSinceStart(inside, noon), inside);
      expect(newSinceMaxDays, 30);
    });

    test('the marker moves with none, after three hours or from the '
        'future only', () {
      expect(newSinceMayMove(null, noon), isTrue);
      expect(newSinceMayMove(_ago(const Duration(hours: 2)), noon), isFalse);
      expect(
        newSinceMayMove(_ago(const Duration(hours: 2, minutes: 59)), noon),
        isFalse,
      );
      expect(newSinceMayMove(_ago(const Duration(hours: 3)), noon), isTrue);
      expect(newSinceMayMove(_ago(const Duration(days: 9)), noon), isTrue);
      expect(
        newSinceMayMove(noon.add(const Duration(minutes: 1)), noon),
        isTrue,
      );
      expect(newSinceMinGap, const Duration(hours: 3));
    });

    test('words follow the hour, yesterday, the week and the date', () {
      SinceWord word(DateTime since, {bool relative = true}) =>
          sinceWordOf(since, noon, relative: relative);
      final today = DateTime(2026, 11, 26);
      expect(word(today.add(const Duration(hours: 6))), SinceWord.morning);
      expect(
        word(today.add(const Duration(hours: 11, minutes: 59))),
        SinceWord.morning,
      );
      expect(word(today.add(const Duration(hours: 12))), SinceWord.afternoon);
      expect(
        word(today.add(const Duration(hours: 16, minutes: 59))),
        SinceWord.afternoon,
      );
      expect(word(today.add(const Duration(hours: 17))), SinceWord.evening);
      final yesterday = DateTime(2026, 11, 25);
      expect(
        word(yesterday.add(const Duration(hours: 16, minutes: 59))),
        SinceWord.yesterday,
      );
      expect(
        word(yesterday.add(const Duration(hours: 17))),
        SinceWord.yesterdayEvening,
      );
      expect(
        word(yesterday.add(const Duration(hours: 17)), relative: false),
        SinceWord.weekday,
      );
      expect(word(DateTime(2026, 11, 24, 9)), SinceWord.weekday);
      expect(word(DateTime(2026, 11, 20, 9)), SinceWord.weekday);
      expect(word(DateTime(2026, 11, 19, 9)), SinceWord.date);
      expect(word(DateTime(2026, 10, 27, 12)), SinceWord.date);
    });

    test('words are read in the local time of a stored instant', () {
      final evening = DateTime(2026, 11, 25, 17).toUtc();
      final morning = DateTime(2026, 11, 26, 11, 59).toUtc();
      expect(evening.isUtc, isTrue);
      expect(
        sinceWordOf(evening, noon, relative: true),
        SinceWord.yesterdayEvening,
      );
      expect(sinceWordOf(morning, noon, relative: true), SinceWord.morning);
      expect(
        sinceWordOf(DateTime(2026, 11, 26, 12).toUtc(), noon, relative: true),
        SinceWord.afternoon,
      );
    });

    ServiceAnswer<ImportedItem> answer({
      bool loading = false,
      ServiceFailure? failure,
      List<ImportedItem>? value = const [],
      DateTime? at,
    }) => ServiceAnswer(
      instanceId: 'a',
      name: 'A',
      loading: loading,
      value: value,
      fetchedAt: at,
      failure: failure,
    );

    test('a read is complete when every service answered without failing', () {
      final first = DateTime.utc(2026, 11, 26, 11);
      final second = DateTime.utc(2026, 11, 26, 11, 30);
      expect(completeReadAt(null), isNull);
      expect(completeReadAt(const []), isNull);
      expect(completeReadAt([answer(at: first)]), first);
      expect(completeReadAt([answer(at: second), answer(at: first)]), first);
      expect(completeReadAt([answer(at: first, loading: true)]), isNull);
      expect(
        completeReadAt([answer(at: first, failure: const Unreachable())]),
        isNull,
      );
      expect(completeReadAt([answer(at: first, value: null)]), isNull);
      expect(completeReadAt([answer()]), isNull);
      expect(
        completeReadAt([answer(at: first), answer(at: second, loading: true)]),
        isNull,
      );
    });

    ServiceAnswers<ImportedItem> imports(Map<int, DateTime> items) => [
      answer(
        at: noon,
        value: [
          for (final entry in items.entries)
            ImportedItem(
              title: 'T${entry.key}',
              importedAt: entry.value,
              itemRef: ItemRef(
                instanceId: 'a',
                kind: MediaKind.movie,
                remoteId: entry.key,
              ),
              quality: const Quality(id: 7, name: 'WEBDL-1080p'),
            ),
        ],
      ),
    ];

    test('only what arrived after the start counts, newest first', () {
      final start = _ago(const Duration(hours: 5));
      final groups = arrivedSinceGroups(
        imports({
          1: start,
          2: start.add(const Duration(milliseconds: 1)),
          3: start.subtract(const Duration(minutes: 1)),
          4: start.add(const Duration(hours: 2)),
        }),
        start,
      );
      expect([for (final group in groups) group.title], ['T4', 'T2']);
    });

    test('the same title of another service is not taken out', () {
      final start = _ago(const Duration(hours: 5));
      ServiceAnswer<ImportedItem> of(String id) => ServiceAnswer(
        instanceId: id,
        name: id,
        loading: false,
        fetchedAt: noon,
        value: [
          ImportedItem(
            title: 'Same',
            importedAt: start.add(const Duration(hours: 1)),
            itemRef: ItemRef(
              instanceId: id,
              kind: MediaKind.movie,
              remoteId: 1,
            ),
            quality: const Quality(id: 7, name: 'WEBDL-1080p'),
          ),
        ],
      );
      final both = [of('a'), of('b')];
      final recent = recentlyAddedGroups(both, noon);
      final arrived = arrivedSinceGroups([of('a')], start);

      final left = withoutArrived(recent, arrived);

      expect([for (final group in left) group.latest.instanceId], ['b']);
    });

    test('titles with no reference are told apart by service and title', () {
      final start = _ago(const Duration(hours: 5));
      ServiceAnswer<ImportedItem> of(String id, List<String> titles) =>
          ServiceAnswer(
            instanceId: id,
            name: id,
            loading: false,
            fetchedAt: noon,
            value: [
              for (final title in titles)
                ImportedItem(
                  title: title,
                  importedAt: start.add(const Duration(hours: 1)),
                  quality: const Quality(id: 7, name: 'WEBDL-1080p'),
                ),
            ],
          );
      final both = [
        of('a', ['Same']),
        of('b', ['Same']),
      ];
      final recent = recentlyAddedGroups(both, noon);
      expect(recent, hasLength(2));
      expect(recent.every((group) => group.target == null), isTrue);

      final left = withoutArrived(
        recent,
        arrivedSinceGroups([
          of('a', ['Same']),
        ], start),
      );
      expect([for (final group in left) group.latest.instanceId], ['b']);

      final twice = [
        of('a', ['Same', 'Same', 'Other']),
      ];
      final rest = withoutArrived(
        recentlyAddedGroups(twice, noon),
        arrivedSinceGroups([
          of('a', ['Same', 'Same']),
        ], start),
      );
      expect([for (final group in rest) group.title], ['Other']);
    });

    test('at most twenty titles come back', () {
      final start = _ago(const Duration(hours: 5));
      final groups = arrivedSinceGroups(
        imports({
          for (var i = 0; i < 25; i++) i: start.add(Duration(minutes: i + 1)),
        }),
        start,
      );
      expect(groups, hasLength(feedRailLimit));
      expect(groups.first.title, 'T24');
    });

    test('a title that arrived is taken out of the older rail only', () {
      final start = _ago(const Duration(hours: 5));
      final read = imports({
        1: start.subtract(const Duration(days: 1)),
        2: start.add(const Duration(hours: 1)),
      });
      final recent = recentlyAddedGroups(read, noon);
      final arrived = arrivedSinceGroups(read, start);
      expect([for (final g in recent) g.title], ['T2', 'T1']);
      expect(
        [for (final g in withoutArrived(recent, arrived)) g.title],
        ['T1'],
      );
      expect(withoutArrived(recent, const []), recent);
    });
  });

  group('rail', () {
    testWidgets('leads the feed with newest first and a count in the '
        'heading', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {
          'Before Marker': const Duration(hours: 5, minutes: 1),
          'At Marker': const Duration(hours: 5),
          'After Early': const Duration(hours: 4),
          'After Late': const Duration(hours: 1),
        }),
      );

      expect(_titles(tester), ['After Late', 'After Early']);
      expect(_headingText(tester), 'New since this morning, 2 titles');
      expect(
        _top(tester, _heading()),
        lessThan(_top(tester, find.text('Recently added'))),
      );
      expect(find.byType(TonightHero), findsOneWidget);
      expect(
        _top(tester, find.byType(TonightHero)),
        lessThan(_top(tester, _heading())),
      );
      await _finish(tester, home);
    });

    testWidgets('sits above Tonight and Coming soon', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) {
          _arrive(home, {'After': const Duration(hours: 1)});
          home
            ..airing('Films', 'Night Show', DateTime(2026, 11, 26, 20, 30))
            ..premiere('Films', 'Next Film', DateTime(2026, 11, 28), id: 2);
        },
      );

      expect(_titles(tester), ['After']);
      expect(
        _top(tester, _heading()),
        lessThan(_top(tester, find.text('Tonight'))),
      );
      expect(
        _top(tester, _heading()),
        lessThan(_top(tester, find.text('Coming soon'))),
      );
      await _finish(tester, home);
    });

    for (final (count, words) in [
      (1, '1 title'),
      (2, '2 titles'),
      (5, '5 titles'),
    ]) {
      testWidgets('says $words for $count', (tester) async {
        final home = await _open(
          tester,
          marker: _ago(const Duration(hours: 5)),
          arrive: (home) => _arrive(home, {
            for (var i = 0; i < count; i++)
              'Title $i': Duration(hours: 1, minutes: i),
          }),
        );

        expect(_headingText(tester), 'New since this morning, $words');
        expect(_count(tester), count);
        await _finish(tester, home);
      });
    }

    testWidgets('twenty one arrivals show twenty and say at least', (
      tester,
    ) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {
          for (var i = 0; i < 21; i++)
            'Title $i': Duration(hours: 1, minutes: i),
        }),
      );

      expect(_count(tester), 20);
      expect(
        _headingText(tester),
        'New since this morning, at least 20 titles',
      );
      await _finish(tester, home);
    });

    testWidgets('a service that may hold more says at least', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) {
          _arrive(home, {'After': const Duration(hours: 1)});
          home.server('Films').importCoverage = ImportCoverage.capped;
        },
      );

      expect(_headingText(tester), 'New since this morning, at least 1 title');
      await _finish(tester, home);
    });

    for (final (name, gap, since) in [
      ('this morning', const Duration(hours: 5), 'this morning'),
      ('yesterday evening', const Duration(hours: 18), 'yesterday evening'),
      ('yesterday', const Duration(hours: 27), 'yesterday'),
      ('a weekday', const Duration(days: 3), 'Monday'),
      ('a date', const Duration(days: 10), 'Nov 16'),
    ]) {
      testWidgets('words the start as $name', (tester) async {
        final home = await _open(
          tester,
          marker: _ago(gap),
          arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
        );

        expect(_headingText(tester), 'New since $since, 1 title');
        await _finish(tester, home);
      });
    }

    testWidgets('names the weekday, not yesterday, when relative dates are '
        'off', (tester) async {
      final home = await _open(
        tester,
        display: const DisplayPreferences(relativeDates: false),
        marker: _ago(const Duration(hours: 18)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      expect(_headingText(tester), 'New since Wednesday, 1 title');
      await _finish(tester, home);
    });

    testWidgets('a gap over thirty days is capped to thirty days', (
      tester,
    ) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(days: 45)),
        arrive: (home) => _arrive(home, {
          'Thirty One Days': const Duration(days: 31),
          'Twenty Nine Days': const Duration(days: 29),
        }),
      );

      expect(_titles(tester), ['Twenty Nine Days']);
      expect(_headingText(tester), 'New since Oct 27, 1 title');
      await _finish(tester, home);
    });

    testWidgets('a series with several episodes is one poster with a count', (
      tester,
    ) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) {
          for (var i = 0; i < 3; i++) {
            home
                .server('Films')
                .imports
                .add(
                  ImportedItem(
                    title: 'Episode $i',
                    groupTitle: 'Long Show',
                    importedAt: _ago(Duration(hours: 1, minutes: i)).toUtc(),
                    itemRef: ItemRef(
                      instanceId: home.ids['Films']!,
                      kind: MediaKind.episode,
                      remoteId: 500 + i,
                    ),
                    parentRef: ItemRef(
                      instanceId: home.ids['Films']!,
                      kind: MediaKind.series,
                      remoteId: 50,
                    ),
                    quality: const Quality(id: 7, name: 'WEBDL-1080p'),
                  ),
                );
          }
        },
      );

      expect(_titles(tester), ['Long Show']);
      expect(_headingText(tester), 'New since this morning, 1 title');
      expect(
        find.descendant(of: _rail(), matching: find.text('+3')),
        findsOneWidget,
      );
      await _finish(tester, home);
    });

    testWidgets('a series poster carries the tag of its title page', (
      tester,
    ) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) {
          home
              .server('Films')
              .imports
              .add(
                ImportedItem(
                  title: 'Episode',
                  groupTitle: 'Long Show',
                  importedAt: _ago(const Duration(hours: 1)).toUtc(),
                  itemRef: ItemRef(
                    instanceId: home.ids['Films']!,
                    kind: MediaKind.episode,
                    remoteId: 500,
                  ),
                  parentRef: ItemRef(
                    instanceId: home.ids['Films']!,
                    kind: MediaKind.series,
                    remoteId: 50,
                  ),
                  quality: const Quality(id: 7, name: 'WEBDL-1080p'),
                ),
              );
        },
      );

      expect(tester.widget<PosterCard>(_cards().first).heroTag, (
        'title-poster',
        ItemRef(
          instanceId: home.ids['Films']!,
          kind: MediaKind.series,
          remoteId: 50,
        ),
      ));
      expect(find.byType(Hero), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a title that arrived is not also under Recently added', (
      tester,
    ) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {
          'Arrived': const Duration(hours: 1),
          'Older': const Duration(days: 2),
        }),
      );

      final recently = find.ancestor(
        of: find.text('Recently added'),
        matching: find.byType(PosterRail),
      );
      expect(recently, findsOneWidget);
      expect(
        find.descendant(of: recently, matching: find.text('Older')),
        findsWidgets,
      );
      expect(
        find.descendant(of: recently, matching: find.text('Arrived')),
        findsNothing,
      );
      expect(_titles(tester), ['Arrived']);
      await _finish(tester, home);
    });

    testWidgets('the poster has the colour and words of In library', (
      tester,
    ) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      final chip = tester.widget<PosterCard>(_card('After')).chip!;
      expect(chip.color, ItemStateColors.dark.downloaded.accent);
      expect(chip.label, isNotEmpty);
      expect(chip.icon, ItemState.downloaded.stateIcon);
      expect(
        find.descendant(of: _card('After'), matching: find.text(chip.label)),
        findsOneWidget,
      );
      await _finish(tester, home);
    });

    testWidgets('has no badge, no count chip and no See all', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      expect(
        find.descendant(of: _rail(), matching: find.byType(Badge)),
        findsNothing,
      );
      expect(
        find.descendant(of: _rail(), matching: find.byType(CountBadge)),
        findsNothing,
      );
      expect(
        find.descendant(of: _rail(), matching: find.byType(TextButton)),
        findsNothing,
      );
      await _finish(tester, home);
    });
  });

  group('quiet', () {
    testWidgets('first launch shows nothing, not everything', (tester) async {
      final home = await _open(
        tester,
        arrive: (home) => _arrive(home, {
          'One': const Duration(hours: 1),
          'Two': const Duration(days: 3),
        }),
      );

      expect(_rail(), findsNothing);
      expect(find.textContaining('New since'), findsNothing);
      expect(find.text('Recently added'), findsOneWidget);
      await _finish(tester, home);
    });

    testWidgets('a gap shorter than three hours shows nothing', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 2, minutes: 59)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      expect(_rail(), findsNothing);
      expect(find.textContaining('New since'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('exactly three hours shows what arrived', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 3)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      expect(_titles(tester), ['After']);
      await _finish(tester, home);
    });

    testWidgets('when nothing arrived the rail is absent with no gap, no '
        'note and no alert', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'Old': const Duration(hours: 6)}),
      );

      expect(find.textContaining('New since'), findsNothing);
      expect(find.textContaining('Nothing'), findsNothing);
      expect(tester.getSize(_rail()).height, 0);
      expect(find.byType(Badge), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('nothing at all arrived and nothing is known shows no rail', (
      tester,
    ) async {
      final home = await _open(tester, marker: _ago(const Duration(hours: 5)));

      expect(find.textContaining('New since'), findsNothing);
      expect(tester.getSize(_rail()).height, 0);
      await _finish(tester, home);
    });

    testWidgets('a marker in the future shows nothing', (tester) async {
      final home = await _open(
        tester,
        marker: noon.add(const Duration(hours: 2)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      expect(find.textContaining('New since'), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a marker kept for another profile is not this profile\'s', (
      tester,
    ) async {
      final home = await _open(
        tester,
        pump: false,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );
      final other = await home.app.addProfile('Other');
      await home.app.services.preferences.saveHomeLastLook(
        other,
        _ago(const Duration(hours: 5)),
      );
      await home.pump(tester);
      await tester.pumpAndSettle();

      expect(await home.app.activeProfile, isNot(other));
      expect(find.textContaining('New since'), findsNothing);
      await _dwell(tester);
      expect(await _stored(home), isNotNull);
      expect(
        (await home.app.services.preferences.homeLastLook(other))?.toLocal(),
        _ago(const Duration(hours: 5)),
      );
      await _finish(tester, home);
    });

    testWidgets('a service that has not answered shows no rail and keeps '
        'the marker', (tester) async {
      final gate = Completer<void>();
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        pump: false,
        arrive: (home) {
          _arrive(home, {'After': const Duration(hours: 1)});
          home.server('Films').held = gate;
        },
      );
      await home.pump(tester);

      expect(find.textContaining('New since'), findsNothing);
      await _dwell(tester);
      expect(await _stored(home), marker);

      gate.complete();
      await tester.pumpAndSettle();
      expect(_titles(tester), ['After']);
      await _finish(tester, home);
    });

    testWidgets('a service that fails shows nothing of it and keeps the '
        'marker', (tester) async {
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) {
          _arrive(home, {'After': const Duration(hours: 1)});
          home.server('Films').recentFailure = const Unreachable();
        },
      );

      expect(_cards(), findsNothing);
      expect(find.textContaining('New since'), findsNothing);
      await _dwell(tester);
      expect(await _stored(home), marker);
      await _finish(tester, home);
    });

    testWidgets('one service failing still shows what the other brought but '
        'keeps the marker', (tester) async {
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) {
          _arrive(home, {'After': const Duration(hours: 1)});
          home.server('Shows').recentFailure = const Unreachable();
        },
      );

      expect(_titles(tester), ['After']);
      await _dwell(tester);
      expect(await _stored(home), marker);
      await _finish(tester, home);
    });
  });

  group('marker', () {
    testWidgets('first launch keeps the time of the read after being seen', (
      tester,
    ) async {
      final home = await _open(
        tester,
        arrive: (home) => _arrive(home, {'One': const Duration(hours: 1)}),
      );

      expect(await _stored(home), isNull);
      await _dwell(tester);
      expect(await _stored(home), noon);
      expect(_rail(), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('moves only after Home has been on screen for the dwell', (
      tester,
    ) async {
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      await tester.pump(newSinceDwell - const Duration(seconds: 1));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      expect(await _stored(home), marker);

      await _dwell(tester);
      expect(await _stored(home), noon);
      expect(newSinceDwell, const Duration(seconds: 10));
      await _finish(tester, home);
    });

    testWidgets('does not move when Home is left before the dwell', (
      tester,
    ) async {
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      await tester.pump(const Duration(seconds: 4));
      await go(tester, 'More');
      await _dwell(tester);
      await _dwell(tester);

      expect(await _stored(home), marker);
      await _finish(tester, home);
    });

    testWidgets('does not move while a page is open over Home', (tester) async {
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      await tester.tap(_card('After'));
      await tester.pumpAndSettle();
      expect(location(tester), '/instances/${home.ids['Films']}/item');
      await _dwell(tester);
      await _dwell(tester);

      expect(await _stored(home), marker);
      await _finish(tester, home);
    });

    testWidgets('is never later than the clock', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      home.now = noon.subtract(const Duration(hours: 1));
      await _dwell(tester);

      expect(await _stored(home), home.now);
      await _finish(tester, home);
    });

    testWidgets('does not move while the app is in the background', (
      tester,
    ) async {
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await _dwell(tester);
      await _dwell(tester);
      expect(await _stored(home), marker);

      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      await _dwell(tester);
      expect(await _stored(home), noon);
      await _finish(tester, home);
    });

    testWidgets('never moves back inside the three hours', (tester) async {
      final marker = _ago(const Duration(hours: 2));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      await _dwell(tester);
      expect(await _stored(home), marker);
      await _finish(tester, home);
    });

    testWidgets('a clock that went back moves the marker back', (tester) async {
      final marker = noon.add(const Duration(hours: 2));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      await _dwell(tester);
      expect(await _stored(home), noon);
      await _finish(tester, home);
    });

    testWidgets('is the time of the read, so what came after is not lost', (
      tester,
    ) async {
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      home.now = noon.add(const Duration(minutes: 30));
      await _dwell(tester);

      final stored = await _stored(home);
      expect(stored, noon);
      expect(stored!.isBefore(home.now), isTrue);
      await _finish(tester, home);
    });

    testWidgets('a rail stays while it is pulled down to refresh and goes '
        'when Home is come back to', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      await _dwell(tester);
      expect(await _stored(home), noon);
      expect(_titles(tester), ['After']);

      await tester.fling(_scrollable(), const Offset(0, 500), 1000);
      await tester.pumpAndSettle();
      expect(_titles(tester), ['After']);

      await go(tester, 'More');
      home.now = home.now.add(const Duration(seconds: 12));
      await go(tester, 'Home');
      await tester.pumpAndSettle();

      expect(find.textContaining('New since'), findsNothing);
      expect(_rail(), findsNothing);
      await _finish(tester, home);
    });

    testWidgets('a rail stays when Home is only covered by a quick tab '
        'before the dwell', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      await tester.pump(const Duration(seconds: 3));
      await go(tester, 'More');
      await go(tester, 'Home');
      await tester.pumpAndSettle();

      expect(_titles(tester), ['After']);
      await _finish(tester, home);
    });

    testWidgets('killed before it moved the marker is as it was', (
      tester,
    ) async {
      final marker = _ago(const Duration(hours: 5));
      final home = await _open(
        tester,
        marker: marker,
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );
      final preferences = home.app.services.preferences;
      final profile = await home.app.activeProfile;

      await tester.pump(const Duration(seconds: 5));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      expect((await preferences.homeLastLook(profile))?.toLocal(), marker);
      await _finish(tester, home);
    });
  });

  group('open', () {
    testWidgets('a tap opens the title page', (tester) async {
      final opened = <ItemRef>[];
      final home = await _open(
        tester,
        opened: opened,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      await tester.tap(_card('After'));
      await tester.pumpAndSettle();

      expect(location(tester), '/instances/${home.ids['Films']}/item');
      expect(opened, [
        ItemRef(
          instanceId: home.ids['Films']!,
          kind: MediaKind.movie,
          remoteId: 100,
        ),
      ]);
      await _finish(tester, home);
    });

    testWidgets('a series poster opens the series', (tester) async {
      final opened = <ItemRef>[];
      final home = await _open(
        tester,
        opened: opened,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) {
          home
              .server('Films')
              .imports
              .add(
                ImportedItem(
                  title: 'Episode',
                  groupTitle: 'Long Show',
                  importedAt: _ago(const Duration(hours: 1)).toUtc(),
                  itemRef: ItemRef(
                    instanceId: home.ids['Films']!,
                    kind: MediaKind.episode,
                    remoteId: 500,
                  ),
                  parentRef: ItemRef(
                    instanceId: home.ids['Films']!,
                    kind: MediaKind.series,
                    remoteId: 50,
                  ),
                  quality: const Quality(id: 7, name: 'WEBDL-1080p'),
                ),
              );
        },
      );

      await tester.tap(_card('Episode'));
      await tester.pumpAndSettle();

      expect(opened, [
        ItemRef(
          instanceId: home.ids['Films']!,
          kind: MediaKind.series,
          remoteId: 50,
        ),
      ]);
      await _finish(tester, home);
    });

    testWidgets('a poster is a tap target of at least 48 dp', (tester) async {
      final opened = <ItemRef>[];
      final home = await _open(
        tester,
        opened: opened,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      final size = tester.getSize(_card('After'));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      final ink = find.descendant(
        of: _card('After'),
        matching: find.byType(InkWell),
      );
      expect(tester.getSize(ink).shortestSide, greaterThanOrEqualTo(48));
      final corner = tester.getRect(_card('After')).bottomRight;
      await tester.tapAt(corner - const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(opened, hasLength(1));
      await _finish(tester, home);
    });

    testWidgets('a long press offers nothing to request', (tester) async {
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      expect(tester.widget<PosterCard>(_card('After')).onLongPress, isNull);
      await tester.longPress(_card('After'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      await _finish(tester, home);
    });
  });

  group('artwork', () {
    testWidgets('asks for the poster and loads it', (tester) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        spy: spy,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      expect(
        spy.asked,
        contains(Uri.parse('https://images.invalid/After.jpg')),
      );
      expect(tester.widget<PosterCard>(_card('After')).artwork, isNotNull);
      await _finish(tester, home);
    });

    testWidgets('off asks for nothing, makes no request and shows a '
        'typographic tile', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        spy: spy,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {
          'After One': const Duration(hours: 1),
          'After Two': const Duration(hours: 2),
        }),
      );

      expect(_titles(tester), hasLength(2));
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      final images = find.descendant(
        of: _rail(),
        matching: find.byWidgetPredicate((widget) {
          if (widget is Image || widget is FadeInImage) return true;
          if (widget is DecoratedBox) {
            return widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).image != null;
          }
          return false;
        }, skipOffstage: false),
      );
      for (final element in images.evaluate()) {
        final widget = element.widget;
        if (widget is Image) {
          var provider = widget.image;
          while (provider is ResizeImage) {
            provider = provider.imageProvider;
          }
          expect(provider, isA<AssetImage>());
        } else {
          fail('a picture other than a bundled asset: $widget');
        }
      }
      expect(
        find.descendant(of: _rail(), matching: find.text('After One')),
        findsWidgets,
      );
      await _finish(tester, home);
    });
  });

  group('reading', () {
    testWidgets('a screen reader hears the heading, then the posters in '
        'order', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {
          'Earlier': const Duration(hours: 3),
          'Later': const Duration(hours: 1),
        }),
      );

      final later = find.bySemanticsLabel(RegExp(r'^Later, .*1 of 2$'));
      final earlier = find.bySemanticsLabel(RegExp(r'^Earlier, .*2 of 2$'));
      expect(later, findsOneWidget);
      expect(earlier, findsOneWidget);
      expect(
        tester.getTopLeft(later).dx,
        lessThan(tester.getTopLeft(earlier).dx),
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^New since this morning, 2 titles$')),
        findsNWidgets(2),
      );
      expect(
        tester.getSemantics(find.text('New since this morning, 2 titles')),
        isSemantics(label: 'New since this morning, 2 titles', isHeader: true),
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('at least is spoken too', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) {
          _arrive(home, {'After': const Duration(hours: 1)});
          home.server('Films').importCoverage = ImportCoverage.capped;
        },
      );

      expect(
        find.bySemanticsLabel(
          RegExp(r'^New since this morning, at least, 1 title$'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await _finish(tester, home);
    });

    testWidgets('colour is not alone', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        marker: _ago(const Duration(hours: 5)),
        arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
      );

      expectColourNotAlone(tester);
      semantics.dispose();
      await _finish(tester, home);
    });

    for (final reduced in [false, true]) {
      testWidgets('does not move, ${reduced ? 'with' : 'without'} reduced '
          'motion', (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final gate = Completer<void>();
        final home = await _open(
          tester,
          marker: _ago(const Duration(hours: 5)),
          pump: false,
          arrive: (home) {
            _arrive(home, {'After': const Duration(hours: 1)});
            home.server('Films').held = gate;
          },
        );
        await home.pump(tester);
        expect(_cards(), findsNothing);

        gate.complete();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pump(const Duration(milliseconds: 20));
        expect(_cards(), findsOneWidget);
        expect(tester.hasRunningAnimations, isFalse);
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.hasRunningAnimations, isFalse);
        await _finish(tester, home);
      });
    }
  });

  for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
    final margin = width < 600
        ? 16.0
        : width <= 840 + 48
        ? 24.0
        : (width - 840) / 2;
    for (final rtl in [false, true]) {
      testWidgets('the heading and first poster start at the page edge, '
          '${width.round()} dp ${rtl ? 'right to left' : 'left to right'}', (
        tester,
      ) async {
        final home = await _open(
          tester,
          size: Size(width, 3600),
          rtl: rtl,
          marker: _ago(const Duration(hours: 5)),
          arrive: (home) => _arrive(home, {'After': const Duration(hours: 1)}),
        );

        final view = tester.getRect(_scrollable());
        final heading = tester.getRect(
          find.descendant(
            of: _rail(),
            matching: find.textContaining('New since'),
          ),
        );
        final card = tester.getRect(_card('After'));
        if (rtl) {
          expect(view.right - heading.right, margin);
          expect(view.right - card.right, margin);
        } else {
          expect(heading.left - view.left, margin);
          expect(card.left - view.left, margin);
        }
        await _finish(tester, home);
      });
    }
  }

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
      final home = await _open(
        tester,
        size: const Size(320, 3600),
        trueBlack: black,
        marker: _ago(const Duration(hours: 18)),
        arrive: (home) {
          _arrive(home, {
            'A Very Long Title That Must Wrap Over All Of Its Lines':
                const Duration(hours: 1),
            'Short': const Duration(hours: 2),
          });
          home.server('Films').importCoverage = ImportCoverage.capped;
        },
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        await home.pump(tester, textScale: scale, trueBlack: black);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull, reason: '$scale');
        final heading = find.descendant(
          of: _rail(),
          matching: find.textContaining('New since'),
        );
        expect(heading, findsOneWidget);
        final headingLines =
            heading.evaluate().single.renderObject! as RenderParagraph;
        expect(
          tester.getSemantics(heading).label,
          'New since yesterday evening, at least 2 titles',
          reason: '$scale',
        );
        expect(headingLines.didExceedMaxLines, isFalse, reason: '$scale');
        final title = find.descendant(
          of: _card('Short'),
          matching: find.text('Short'),
        );
        expect(title, findsWidgets);
        for (final element in title.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(paragraph.didExceedMaxLines, isFalse, reason: '$scale');
        }
        final reason = find.descendant(
          of: _card('Short'),
          matching: find.text('Today'),
        );
        expect(reason, findsOneWidget);
        for (final element in reason.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(
            paragraph.maxLines,
            (scale >= 2 ? 2 : 1) + 1,
            reason: 'the line may use the room the rail keeps for it',
          );
          if (scale <= 1.5) {
            expect(paragraph.didExceedMaxLines, isFalse, reason: '$scale');
          }
        }
        if (scale > 1.25) continue;
        expectTextFits(heading);
        expectTextFits(find.textContaining('A Very Long', skipOffstage: false));
        expectTextFits(reason);
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }
}
