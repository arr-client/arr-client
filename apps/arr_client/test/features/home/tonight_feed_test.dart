library;

import 'dart:async';

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/home/rails_data.dart';
import 'package:arr_client/features/home/services_strip.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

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

List<MediaImage> _poster(String name) => [
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

void _seed(HomeHarness home) {
  home
    ..airing('Films', 'Night Show', DateTime(2026, 11, 26, 20, 30))
    ..premiere('Films', 'Next Film', DateTime(2026, 11, 28), id: 2)
    ..premiere('Shows', 'Far Film', DateTime(2026, 12, 30), id: 5)
    ..imported(
      'Films',
      'Fresh Film',
      DateTime(2026, 11, 26, 9),
      id: 3,
      images: _poster('fresh'),
    )
    ..imported('Films', 'Old Film', DateTime(2026, 11, 1, 9), id: 4);
}

Future<HomeHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3600),
  double? textScale,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  Completer<void>? hold,
  void Function(HomeHarness home)? seed,
}) async {
  final home = await HomeHarness.start(
    tester,
    now: noon,
    size: size,
    offers: _offers,
  );
  (seed ?? _seed)(home);
  home.server('Films').held = hold;
  home.server('Shows').held = hold;
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  if (hold == null) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Finder _card(String title) => find
    .ancestor(
      of: find.text(title, skipOffstage: false),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 11));
  await home.app.stop(tester);
}

Finder _scrollable() => find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text).first).dy;

void main() {
  group('logic', () {
    final today = DateTime(2026, 11, 26);

    CalendarEvent event(
      int id,
      DateTime date, {
      MediaKind kind = MediaKind.episode,
    }) => CalendarEvent(
      itemRef: ItemRef(instanceId: 'a', kind: kind, remoteId: id),
      title: 'Event $id',
      date: date,
      dateKind: CalendarDateKind.airDate,
      state: ItemState.missing,
    );

    ServiceAnswer<T> answer<T>(String id, List<T> value) =>
        ServiceAnswer(instanceId: id, name: id, loading: false, value: value);

    test('tonight keeps what airs today, soonest first, with its service', () {
      final shown = tonightEvents([
        answer('a', [
          event(1, DateTime(2026, 11, 26, 21)),
          event(2, DateTime(2026, 11, 27, 1)),
        ]),
        answer('b', [event(3, DateTime(2026, 11, 26, 19))]),
      ], today);

      expect(
        [for (final e in shown) (e.instanceId, e.value.title)],
        [('b', 'Event 3'), ('a', 'Event 1')],
      );
    });

    test('coming soon starts tomorrow and ends after 30 days', () {
      final shown = comingSoonEvents([
        answer('a', [
          event(1, DateTime(2026, 11, 26, 21)),
          event(2, DateTime(2026, 11, 27)),
          event(3, DateTime(2026, 12, 25)),
          event(4, DateTime(2026, 12, 26)),
        ]),
      ], today);

      expect([for (final e in shown) e.value.title], ['Event 2', 'Event 3']);
    });

    test('albums and books are kept apart from shows and films', () {
      final answers = [
        answer('a', [
          event(1, DateTime(2026, 11, 27)),
          event(2, DateTime(2026, 11, 27), kind: MediaKind.album),
          event(3, DateTime(2026, 11, 27), kind: MediaKind.book),
        ]),
      ];

      expect(
        [for (final e in comingSoonEvents(answers, today)) e.value.title],
        ['Event 1', 'Event 3'],
      );
      expect(
        [for (final e in musicComingEvents(answers, today)) e.value.title],
        ['Event 2'],
      );
    });

    test(
      'recently added keeps 14 days, newest first, and a rail is capped',
      () {
        final now = DateTime(2026, 11, 26, 12);
        ImportedItem item(String title, DateTime at) => ImportedItem(
          title: title,
          importedAt: at,
          itemRef: const ItemRef(
            instanceId: 'a',
            kind: MediaKind.movie,
            remoteId: 1,
          ),
        );

        final shown = recentlyAddedImports([
          answer('a', [
            item('old', DateTime(2026, 11, 12, 11)),
            item('edge', DateTime(2026, 11, 12, 12)),
            item('new', DateTime(2026, 11, 26, 8)),
          ]),
        ], now);
        expect([for (final e in shown) e.value.title], ['new', 'edge']);

        final many = recentlyAddedImports([
          answer('a', [
            for (var i = 0; i < 30; i++) item('t$i', DateTime(2026, 11, 26, 8)),
          ]),
        ], now);
        expect(many, hasLength(feedRailLimit));
      },
    );

    test('a poster shows no colour for missing or unreleased titles', () {
      expect(posterStateOf(ItemState.missing), isNull);
      expect(posterStateOf(ItemState.unreleased), isNull);
      expect(posterStateOf(ItemState.unmonitored), isNull);
      expect(posterStateOf(ItemState.downloaded), ItemState.downloaded);
      expect(posterStateOf(ItemState.needsAttention), ItemState.downloading);
    });
  });

  testWidgets('leads with Tonight, then Coming soon, then Recently added, and '
      'ends with the services', (tester) async {
    final home = await _open(tester);

    expect(find.text('Tonight'), findsOneWidget);
    final order = [
      _top(tester, 'Tonight'),
      _top(tester, 'Coming soon'),
      _top(tester, 'Recently added'),
      _top(tester, 'Your services'),
    ];
    expect(order, [...order]..sort());
    expect(find.text('Overview'), findsNothing);
    expect(find.byType(SegmentedButton<Object?>), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('puts what airs today in Tonight and the rest in Coming soon', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(_top(tester, 'Night Show'), greaterThan(_top(tester, 'Tonight')));
    expect(_top(tester, 'Night Show'), lessThan(_top(tester, 'Coming soon')));
    expect(_top(tester, 'Next Film'), greaterThan(_top(tester, 'Coming soon')));
    expect(_top(tester, 'Next Film'), lessThan(_top(tester, 'Recently added')));
    expect(find.text('Far Film'), findsNothing);
    expect(find.text('Fresh Film'), findsWidgets);
    expect(find.text('Old Film'), findsNothing);
    expect(find.text('Night Show'), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('a card is 104 dp wide at 320 dp and 128 dp from 600 dp', (
    tester,
  ) async {
    final home = await _open(tester, size: const Size(320, 3600));
    expect(tester.getSize(_card('Fresh Film')).width, 104);
    await _finish(tester, home);

    final wide = await _open(tester, size: const Size(700, 3600));
    expect(tester.getSize(_card('Fresh Film')).width, 128);
    await _finish(tester, wide);
  });

  testWidgets('a card says what is new in words and the day', (tester) async {
    final home = await _open(tester);

    final fresh = _card('Fresh Film');
    expect(
      find.descendant(of: fresh, matching: find.text('Downloaded')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: fresh, matching: find.byIcon(Icons.check_circle)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: fresh, matching: find.text('Today')),
      findsOneWidget,
    );
    final tonight = _card('Night Show');
    expect(
      find.descendant(of: tonight, matching: find.byType(Icon)),
      findsNothing,
    );
    expect(
      find.descendant(of: tonight, matching: find.textContaining('Today')),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  testWidgets('a film card carries the title page tag and an episode card '
      'none', (tester) async {
    final home = await _open(tester);
    final films = home.ids['Films']!;

    expect(tester.widget<PosterCard>(_card('Fresh Film')).heroTag, (
      'title-poster',
      ItemRef(instanceId: films, kind: MediaKind.movie, remoteId: 3),
    ));
    expect(tester.widget<PosterCard>(_card('Next Film')).heroTag, (
      'title-poster',
      ItemRef(instanceId: films, kind: MediaKind.movie, remoteId: 2),
    ));
    expect(tester.widget<PosterCard>(_card('Night Show')).heroTag, isNull);
    expect(find.byType(Hero), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('a card opens the title', (tester) async {
    final home = await _open(tester);

    await tester.tap(_card('Fresh Film'));
    await tester.pumpAndSettle();

    expect(location(tester), '/instances/${home.ids['Films']}/item');
    await _finish(tester, home);
  });

  testWidgets('See all of Tonight opens the calendar', (tester) async {
    final home = await _open(tester);

    final seeAll = find.widgetWithText(TextButton, 'See all');
    expect(seeAll, findsNWidgets(3));
    expect(tester.getSize(seeAll.first).height, greaterThanOrEqualTo(48));
    await tester.tap(seeAll.first);
    await tester.pumpAndSettle();

    expect(location(tester), '/calendar');
    await _finish(tester, home);
  });

  testWidgets('reads each card as title, state, day and place', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester);

    expect(
      find.bySemanticsLabel(RegExp(r'^Fresh Film, Downloaded, .*1 of 1$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Recently added, 1 titles?$')),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text('Tonight')),
      isSemantics(label: 'Tonight', isHeader: true),
    );
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('says the read failed, not that there is nothing to show', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        home.server('Films').failure = const Unreachable();
        home.server('Shows').failure = const Unreachable();
      },
    );

    expect(find.textContaining('could not read every service'), findsOneWidget);
    expect(find.text('A quiet day'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Retry'), findsOneWidget);
    expect(find.text('Your services'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('leaves out a rail with nothing in it, and invites to act', (
    tester,
  ) async {
    final home = await _open(tester, seed: (home) {});

    for (final absent in ['Tonight', 'Coming soon', 'Recently added']) {
      expect(find.text(absent), findsNothing);
    }
    expect(find.byType(PosterCard, skipOffstage: false), findsNothing);
    expect(find.text('A quiet day'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Add service'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Manage services'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Open calendar'), findsOneWidget);
    expect(find.text('Your services'), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('a rail that is only some services leaves the others whole', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (home) {
        _seed(home);
        home.server('Shows').failure = const ServerError(statusCode: 500);
      },
    );

    expect(find.text('Night Show'), findsWidgets);
    expect(find.text('Fresh Film'), findsWidgets);
    expect(find.textContaining('Read at'), findsNothing);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    expect(
      find.descendant(
        of: find.byType(ServicesStrip),
        matching: find.text('Could not read titles'),
      ),
      findsOneWidget,
    );
    await _finish(tester, home);
  });

  testWidgets('old data keeps the rail with a quiet Read at stamp', (
    tester,
  ) async {
    final home = await _open(tester);
    expect(find.textContaining('Read at'), findsNothing);

    home.server('Films').failure = const Unreachable();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(find.text('Fresh Film'), findsWidgets);
    expect(find.textContaining('Read at'), findsWidgets);
    expect(find.byType(MaterialBanner), findsNothing);
    await _finish(tester, home);
  });

  testWidgets('a read still under way shows a placeholder and no cards', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final hold = Completer<void>();
    final home = await _open(tester, hold: hold);

    expect(find.byType(PosterCard, skipOffstage: false), findsNothing);
    expect(find.bySemanticsLabel('Loading'), findsWidgets);
    expect(find.text('A quiet day'), findsNothing);
    hold.complete();
    await tester.pumpAndSettle();
    expect(find.text('Fresh Film'), findsWidgets);
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('builds only the cards and the rails near the screen', (
    tester,
  ) async {
    final home = await _open(
      tester,
      size: const Size(320, 500),
      seed: (home) {
        for (var id = 1; id <= 40; id++) {
          home
            ..airing(
              'Films',
              'Airing $id',
              DateTime(2026, 11, 26, 20, 30),
              id: id,
            )
            ..premiere(
              'Films',
              'Next $id',
              DateTime(2026, 11, 28),
              id: 100 + id,
            )
            ..imported(
              'Films',
              'Import $id',
              DateTime(2026, 11, 25, 18).subtract(Duration(hours: id)),
              id: 200 + id,
            );
        }
      },
    );

    final built = tester
        .widgetList(find.byType(PosterCard, skipOffstage: false))
        .length;
    expect(built, greaterThan(0));
    expect(built, lessThan(20));
    expect(find.text('Airing 20', skipOffstage: false), findsNothing);
    expect(find.byType(ServicesStrip, skipOffstage: false), findsNothing);

    await tester.dragUntilVisible(
      find.byType(ServicesStrip),
      _scrollable(),
      const Offset(0, -300),
    );
    expect(find.byType(ServicesStrip), findsOneWidget);
    await _finish(tester, home);
  });

  testWidgets('asks the artwork loader for each shown poster', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    expect(spy.served, contains(Uri.parse('https://images.invalid/fresh.jpg')));
    await _finish(tester, home);
  });

  testWidgets('with artwork off a typographic tile shows and not one image is '
      'requested', (tester) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy, artwork: false);

    expect(spy.served, isEmpty);
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('Fresh Film'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    expect(find.text('Fresh Film'), findsWidgets);
    await _finish(tester, home);
  });

  testWidgets('the refresh button reads the rails again', (tester) async {
    final home = await _open(tester);
    final events = home.server('Films').eventReads;
    final recent = home.server('Films').recentReads;

    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(home.server('Films').eventReads, greaterThan(events));
    expect(home.server('Films').recentReads, greaterThan(recent));
    await _finish(tester, home);
  });

  testWidgets('does not read the requests, the health or the download client '
      'for the feed', (tester) async {
    final home = await _open(tester);

    expect(find.text('Requests'), findsNothing);
    expect(find.text('Health'), findsNothing);
    expect(home.server('Films').healthReads, 0);
    await _finish(tester, home);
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
      final home = await _open(
        tester,
        size: const Size(320, 14000),
        trueBlack: black,
        seed: (home) {
          _seed(home);
          home.imported(
            'Films',
            'A Very Long Title That Must Wrap Over Several Lines Of A Card',
            DateTime(2026, 11, 26, 9),
            id: 9,
          );
          home.server('Shows').failure = const Unreachable();
        },
      );

      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull);
        expectTextFits(
          find.textContaining('A Very Long Title', skipOffstage: false),
        );
        expectTextFits(find.text('Recently added'));
      }
      await expectAccessibleThroughout(tester, scrollable: _scrollable());
      semantics.dispose();
      await _finish(tester, home);
    });
  }
}
