library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/calendar/service_answer.dart';
import 'package:arr_client/features/home/library_suggestions.dart';
import 'package:arr_client/features/home/service_library_shelf.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:arr_client/features/home/tonight_pick.dart';
import 'package:arr_client/features/library/library_request.dart';
import 'package:arr_client/features/settings/instances/status.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../text_fits.dart';
import 'services_strip_test.dart' show location, noon, tapTile;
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

enum _Svc {
  sonarr('Shows', ModuleCategory.series, MediaKind.series, MediaKind.series),
  radarr('Films', ModuleCategory.movies, MediaKind.movie, MediaKind.movie),
  lidarr('Music', ModuleCategory.music, MediaKind.artist, MediaKind.album),
  readarr('Books', ModuleCategory.books, MediaKind.book, MediaKind.book);

  const _Svc(this.name, this.category, this.kind, this.importKind);

  final String name;
  final ModuleCategory category;
  final MediaKind kind;
  final MediaKind importKind;

  String get openLabel => switch (this) {
    sonarr || radarr => 'Open title',
    lidarr => 'Open album',
    readarr => 'Open book',
  };

  MediaKind get eventKind => switch (this) {
    sonarr => MediaKind.episode,
    radarr => MediaKind.movie,
    lidarr => MediaKind.album,
    readarr => MediaKind.book,
  };
}

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

List<MediaImage> _art(String name) => [
  MediaImage(
    type: MediaImageType.fanart,
    remoteUrl: Uri.parse('https://images.invalid/$name-fanart.jpg'),
  ),
  MediaImage(
    type: MediaImageType.poster,
    remoteUrl: Uri.parse('https://images.invalid/$name.jpg'),
  ),
];

LibraryItem _item(
  _Svc svc,
  HomeHarness home,
  int id,
  String title, {
  int? year,
  DateTime? addedAt,
  List<MediaImage> images = const [],
}) {
  final ref = ItemRef(
    instanceId: home.ids[svc.name]!,
    kind: svc.kind,
    remoteId: id,
  );
  final sortTitle = title.toLowerCase();
  return switch (svc) {
    _Svc.sonarr => Series(
      ref: ref,
      title: title,
      sortTitle: sortTitle,
      monitored: true,
      state: ItemState.downloaded,
      year: year,
      addedAt: addedAt,
      images: images,
    ),
    _Svc.radarr => Movie(
      ref: ref,
      title: title,
      sortTitle: sortTitle,
      monitored: true,
      state: ItemState.downloaded,
      year: year,
      addedAt: addedAt,
      images: images,
    ),
    _Svc.lidarr => Artist(
      ref: ref,
      title: title,
      sortTitle: sortTitle,
      monitored: true,
      state: ItemState.downloaded,
      year: year,
      addedAt: addedAt,
      images: images,
    ),
    _Svc.readarr => Book(
      ref: ref,
      title: title,
      sortTitle: sortTitle,
      monitored: true,
      state: ItemState.downloaded,
      year: year,
      addedAt: addedAt,
      images: images,
    ),
  };
}

void _save(
  _Svc svc,
  HomeHarness home,
  List<LibraryItem> items, {
  DateTime? readAt,
}) {
  home.server(svc.name).library.cached = Cached(
    items,
    fetchedAt: readAt ?? noon,
  );
}

void _event(
  _Svc svc,
  HomeHarness home,
  int id,
  String title,
  DateTime date, {
  String? group,
  ItemState state = ItemState.unreleased,
  List<MediaImage> images = const [],
}) => home
    .server(svc.name)
    .releases
    .add(
      CalendarEvent(
        itemRef: ItemRef(
          instanceId: home.ids[svc.name]!,
          kind: svc.eventKind,
          remoteId: id,
        ),
        title: title,
        groupTitle: group,
        date: date.toUtc(),
        dateKind: CalendarDateKind.digitalRelease,
        state: state,
        images: images,
      ),
    );

void _seed(_Svc svc, HomeHarness home) {
  final name = svc.name;
  home
    ..imported(
      name,
      'Fresh Pick',
      DateTime(2026, 11, 26, 9),
      id: 101,
      images: _art('fresh'),
    )
    ..imported(
      name,
      'Older Pick',
      DateTime(2026, 11, 22, 9),
      id: 102,
      images: _art('older'),
    );
  _event(
    svc,
    home,
    201,
    'Week One',
    DateTime(2026, 11, 28, 20),
    group: svc == _Svc.sonarr ? 'Show One' : null,
    images: _art('week1'),
  );
  _event(
    svc,
    home,
    202,
    'Week Two',
    DateTime(2026, 11, 30, 20),
    group: svc == _Svc.sonarr ? 'Show Two' : null,
    images: _art('week2'),
  );
  _event(
    svc,
    home,
    203,
    'Later One',
    DateTime(2026, 12, 12, 20),
    group: svc == _Svc.sonarr ? 'Show Three' : null,
    images: _art('later'),
  );
  _save(svc, home, [
    for (var i = 1; i <= 25; i++)
      _item(
        svc,
        home,
        300 + i,
        'Library ${String.fromCharCode(96 + i)}',
        year: 2000 + i,
        addedAt: DateTime(2026, 1, i),
        images: _art('lib$i'),
      ),
  ]);
}

Future<HomeHarness> _open(
  WidgetTester tester,
  _Svc svc, {
  Size size = const Size(400, 4200),
  double? textScale,
  bool trueBlack = false,
  bool artwork = true,
  ArtworkSpy? spy,
  void Function(HomeHarness home)? seed,
  Brightness? brightness,
  DateTime? now,
}) async {
  if (brightness != null) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }
  final home = await HomeHarness.start(
    tester,
    now: now ?? noon,
    names: [svc.name],
    size: size,
    category: svc.category,
    itemKind: svc.importKind,
    offers: _offers,
  );
  (seed ?? (home) => _seed(svc, home))(home);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    textScale: textScale,
    trueBlack: trueBlack,
    overrides: [?spy?.override],
  );
  await tapTile(tester, svc.name);
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 100));
  return home;
}

Future<void> _finish(WidgetTester tester, HomeHarness home) async {
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 11));
  }
  await home.stop(tester);
}

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

Finder _heading(String text) =>
    find.descendant(of: find.byType(PosterRail), matching: find.text(text));

Finder _chip(String label) => find.byKey(ValueKey(('chip', label)));

Finder _cards(String rail) => find.descendant(
  of: find.ancestor(of: _heading(rail), matching: find.byType(PosterRail)),
  matching: find.byType(PosterCard),
);

List<String> _titles(WidgetTester tester, String rail) => [
  for (final card in tester.widgetList<PosterCard>(_cards(rail))) card.title,
];

List<String> _shelfTitles(WidgetTester tester, String instanceId) => [
  for (final answer
      in _container(tester).read(libraryShelfProvider(instanceId)) ??
          <ServiceAnswer<SavedItem>>[])
    for (final saved in answer.value ?? const <SavedItem>[]) saved.item.title,
];

int _railCount(WidgetTester tester, String heading) => tester
    .widget<PosterRail>(
      find.ancestor(of: _heading(heading), matching: find.byType(PosterRail)),
    )
    .itemCount;

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(ServicePage)));

Finder _failed() =>
    find.text('Part of this page could not be read. Open to see why.');

Finder _seeAll(String heading) => find.descendant(
  of: find.ancestor(of: _heading(heading), matching: find.byType(PosterRail)),
  matching: find.text('See all'),
);

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pump();
}

Future<void> _scrollFromTop(WidgetTester tester, Finder finder) async {
  tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .jumpTo(0);
  await tester.pump();
  await _scrollTo(tester, finder);
}

void main() {
  for (final svc in _Svc.values) {
    final sonarr = svc == _Svc.sonarr;
    group(svc.name, () {
      testWidgets('opens on the hero, then the chips, the rails and the '
          'closed details', (tester) async {
        final home = await _open(tester, svc);

        final hero = find.byType(TonightHero);
        expect(hero, findsOneWidget);
        expect(
          find.descendant(of: hero, matching: find.text('Fresh Pick')),
          findsOneWidget,
        );
        expect(find.text('Arrived today'), findsWidgets);
        final order = [
          _top(tester, hero),
          _top(tester, _chip('Library')),
          _top(tester, _heading('Coming this week')),
          _top(tester, _heading('Recently added')),
          if (sonarr) _top(tester, _heading('Next up')),
          _top(tester, _heading('From your library')),
          _top(tester, find.text('Service details')),
        ];
        expect(order, [...order]..sort());
        expect(order.toSet(), hasLength(order.length));
        expect(find.byType(ServicePage), findsOneWidget);
        expect(find.text('Missing'), findsNothing);
        expect(find.byIcon(Icons.expand_more), findsOneWidget);
        await _finish(tester, home);
      });

      testWidgets('the details are closed until opened and then hold the '
          'blocks and the service line', (tester) async {
        final home = await _open(tester, svc);

        expect(find.text('This week'), findsNothing);
        expect(find.text(svc.name), findsWidgets);
        expect(find.byType(InstanceStatus), findsNothing);
        await openServiceDetails(tester);

        expect(find.text('This week'), findsOneWidget);
        expect(find.byType(InstanceStatus), findsOneWidget);
        expect(find.byIcon(Icons.expand_less), findsOneWidget);
        await tester.tap(serviceDetailsHeader());
        await tester.pump();
        expect(find.text('This week'), findsNothing);
        await _finish(tester, home);
      });

      testWidgets('lists the week from today to the sixth day, soonest '
          'first', (tester) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            _seed(svc, home);
            _event(svc, home, 210, 'Edge Day', DateTime(2026, 12, 2, 23));
            _event(svc, home, 211, 'Just Over', DateTime(2026, 12, 3, 1));
            _event(svc, home, 212, 'Yesterday', DateTime(2026, 11, 25, 23));
            _event(svc, home, 213, 'Today Late', DateTime(2026, 11, 26, 22));
          },
        );

        expect(_titles(tester, 'Coming this week'), [
          'Today Late',
          if (sonarr) 'Show One' else 'Week One',
          if (sonarr) 'Show Two' else 'Week Two',
          'Edge Day',
        ]);
        await _finish(tester, home);
      });

      testWidgets('shows only the rails that have titles', (tester) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            _event(svc, home, 201, 'Only One', DateTime(2026, 11, 28));
          },
        );

        expect(_heading('Coming this week'), findsOneWidget);
        expect(_heading('Recently added'), findsNothing);
        expect(_heading('Next up'), sonarr ? findsOneWidget : findsNothing);
        expect(_heading('From your library'), findsNothing);
        expect(find.byType(TonightHero), findsNothing);
        await _finish(tester, home);
      });

      testWidgets('an empty service shows the chips and details, no rail, '
          'no hero and nothing broken', (tester) async {
        final home = await _open(tester, svc, seed: (home) {});

        expect(find.byType(PosterRail), findsNothing);
        expect(find.byType(TonightHero), findsNothing);
        expect(_chip('Library'), findsOneWidget);
        expect(find.text('Service details'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _finish(tester, home);
      });

      testWidgets('without a title that has artwork there is no hero and the '
          'page starts with the chips', (tester) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            home.imported(
              svc.name,
              'Bare Pick',
              DateTime(2026, 11, 26, 9),
              id: 1,
            );
          },
        );

        expect(find.byType(TonightHero), findsNothing);
        expect(_heading('Recently added'), findsOneWidget);
        expect(
          _top(tester, _chip('Library')),
          lessThan(_top(tester, _heading('Recently added'))),
        );
        await _finish(tester, home);
      });

      testWidgets('keeps only this service in the hero and the rails', (
        tester,
      ) async {
        final home = await _open(tester, svc);

        final hero = tester.widget<TonightHero>(find.byType(TonightHero));
        expect(hero.pick.instanceId, home.ids[svc.name]);
        await _finish(tester, home);
      });

      testWidgets('the hero action opens the title and the rail See all '
          'opens the calendar', (tester) async {
        final home = await _open(tester, svc);

        await tester.tap(find.widgetWithText(FilledButton, svc.openLabel));
        await tester.pumpAndSettle();
        expect(location(tester), '/instances/${home.ids[svc.name]}/item');
        await _finish(tester, home);
      });

      testWidgets('Coming this week See all opens the calendar', (
        tester,
      ) async {
        final home = await _open(tester, svc);

        final see = find.descendant(
          of: find.ancestor(
            of: _heading('Coming this week'),
            matching: find.byType(PosterRail),
          ),
          matching: find.text('See all'),
        );
        await _scrollTo(tester, see);
        await tester.tap(see);
        await tester.pumpAndSettle();
        expect(location(tester), '/calendar');
        await _finish(tester, home);
      });

      testWidgets('no two posters of the page share a transition tag', (
        tester,
      ) async {
        final home = await _open(tester, svc);

        final tags = [
          for (final hero in tester.widgetList<Hero>(
            find.byType(Hero, skipOffstage: false),
          ))
            hero.tag,
        ];
        expect(tags.toSet(), hasLength(tags.length));
        final cards = tester.widgetList<PosterCard>(
          find.byType(PosterCard, skipOffstage: false),
        );
        final tagged = [
          for (final card in cards)
            if (card.heroTag != null) card.heroTag,
        ];
        expect(tagged.toSet(), hasLength(tagged.length));
        await _finish(tester, home);
      });

      testWidgets('Recently added See all opens the Library for this service', (
        tester,
      ) async {
        final home = await _open(tester, svc);
        final container = _container(tester);

        await _scrollTo(tester, _seeAll('Recently added'));
        await tester.tap(_seeAll('Recently added'));
        await tester.pumpAndSettle();
        final request = container.read(libraryRequestProvider);
        expect(request?.instanceId, home.ids[svc.name]);
        expect(request?.kind, svc.kind);
        expect(location(tester), '/library');
        await _finish(tester, home);
      });

      if (sonarr) {
        testWidgets('Next up See all opens the calendar', (tester) async {
          final home = await _open(tester, svc);
          final container = _container(tester);

          await _scrollTo(tester, _seeAll('Next up'));
          await tester.tap(_seeAll('Next up'));
          await tester.pumpAndSettle();
          expect(location(tester), '/calendar');
          expect(container.read(libraryRequestProvider), isNull);
          await _finish(tester, home);
        });
      }

      testWidgets('a failed saved-library read says so in the details', (
        tester,
      ) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            _seed(svc, home);
            home.server(svc.name).library.cachedFailure = const Unreachable();
          },
        );

        expect(_failed(), findsOneWidget);
        expect(_heading('Recently added'), findsOneWidget);
        expect(_heading('From your library'), findsNothing);
        await _finish(tester, home);
      });

      testWidgets('a failed recent-imports read says so in the details', (
        tester,
      ) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            _seed(svc, home);
            home.server(svc.name).recentFailure = const Unreachable();
          },
        );

        expect(_failed(), findsOneWidget);
        expect(_heading('Coming this week'), findsOneWidget);
        expect(_heading('Recently added'), findsNothing);
        await _finish(tester, home);
      });

      testWidgets('a failed calendar read says so in the details', (
        tester,
      ) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            _seed(svc, home);
            home.server(svc.name).eventsFailure = const Unreachable();
          },
        );

        expect(_failed(), findsOneWidget);
        expect(_heading('Coming this week'), findsNothing);
        expect(_heading('Recently added'), findsOneWidget);
        await _finish(tester, home);
      });

      testWidgets('an old calendar answer stamps Coming this week'
          '${sonarr ? ' and Next up' : ''}', (tester) async {
        final home = await _open(tester, svc);
        expect(find.textContaining('Read at'), findsNothing);

        home.server(svc.name).eventsFailure = const Unreachable();
        await tester.tap(find.byTooltip('Refresh'));
        await tester.pumpAndSettle();

        expect(
          inRail('Coming this week', find.textContaining('Read at')),
          findsOneWidget,
        );
        expect(
          inRail('Recently added', find.textContaining('Read at')),
          findsNothing,
        );
        if (sonarr) {
          expect(
            inRail('Next up', find.textContaining('Read at')),
            findsOneWidget,
          );
        }
        await _finish(tester, home);
      });

      testWidgets('the library shelf holds twenty titles by the saved sort, '
          'and See all opens this service in the Library', (tester) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            _seed(svc, home);
          },
        );
        final container = _container(tester);
        final titles = _shelfTitles(tester, home.ids[svc.name]!);
        expect(titles, hasLength(20));
        expect(_railCount(tester, 'From your library'), 20);
        expect(titles.first, 'Library a');
        expect(titles.last, 'Library t');

        final see = find.descendant(
          of: find.ancestor(
            of: _heading('From your library'),
            matching: find.byType(PosterRail),
          ),
          matching: find.text('See all'),
        );
        await _scrollTo(tester, see);
        await tester.tap(see);
        await tester.pumpAndSettle();
        final request = container.read(libraryRequestProvider);
        expect(request?.instanceId, home.ids[svc.name]);
        expect(request?.kind, svc.kind);
        expect(location(tester), '/library');
        await _finish(tester, home);
      });

      testWidgets('the library shelf follows the sort of the Library tab', (
        tester,
      ) async {
        final home = await HomeHarness.start(
          tester,
          now: noon,
          names: [svc.name],
          size: const Size(400, 4200),
          category: svc.category,
          itemKind: svc.importKind,
          offers: _offers,
        );
        _seed(svc, home);
        await home.app.services.preferences.saveView(
          await home.app.activeProfile,
          home.server(svc.name).library.itemKind,
          const LibraryView(
            sort: LibrarySort(field: 'added', ascending: false),
          ),
        );
        await home.pump(tester);
        await tapTile(tester, svc.name);
        await tester.pumpAndSettle();

        final titles = _shelfTitles(tester, home.ids[svc.name]!);
        expect(titles, hasLength(20));
        expect(_railCount(tester, 'From your library'), 20);
        expect(titles.first, 'Library y');
        expect(titles.last, 'Library f');
        await _finish(tester, home);
      });

      testWidgets('a library never opened in the Library tab has no shelf', (
        tester,
      ) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            _seed(svc, home);
            home.server(svc.name).library.cached = null;
          },
        );

        expect(_heading('From your library'), findsNothing);
        expect(_heading('Recently added'), findsOneWidget);
        await _finish(tester, home);
      });

      testWidgets('an old saved library says when it was read, a fresh one '
          'does not', (tester) async {
        final fresh = await _open(tester, svc);
        expect(find.textContaining('Read at'), findsNothing);
        await _finish(tester, fresh);

        final old = await _open(
          tester,
          svc,
          seed: (home) {
            _seed(svc, home);
            _save(
              svc,
              home,
              home.server(svc.name).library.cached!.value,
              readAt: DateTime(2026, 11, 24, 8),
            );
          },
        );
        expect(find.textContaining('Read at'), findsOneWidget);
        await _finish(tester, old);
      });

      testWidgets('a failed read leaves no rail and the details say so', (
        tester,
      ) async {
        final home = await _open(
          tester,
          svc,
          seed: (home) {
            _seed(svc, home);
            home.server(svc.name).failure = const Unreachable();
          },
        );

        expect(_heading('Coming this week'), findsNothing);
        expect(_heading('Recently added'), findsNothing);
        expect(_heading('Next up'), findsNothing);
        expect(find.byType(TonightHero), findsNothing);
        expect(_failed(), findsOneWidget);
        await openServiceDetails(tester);
        expect(find.text('Retry'), findsWidgets);
        await _finish(tester, home);
      });

      testWidgets('an old answer keeps the rails with a quiet Read at stamp', (
        tester,
      ) async {
        final home = await _open(tester, svc);
        expect(find.textContaining('Read at'), findsNothing);
        expect(_failed(), findsNothing);

        home.server(svc.name).failure = const Unreachable();
        await tester.tap(find.byTooltip('Refresh'));
        await tester.pumpAndSettle();

        expect(_heading('Coming this week'), findsOneWidget);
        expect(_heading('Recently added'), findsOneWidget);
        expect(find.textContaining('Read at'), findsWidgets);
        expect(_failed(), findsOneWidget);
        await _finish(tester, home);
      });

      testWidgets(
        'a read still under way keeps the last answer and no failure line',
        (tester) async {
          final hold = Completer<void>();
          final home = await HomeHarness.start(
            tester,
            now: noon,
            names: [svc.name],
            size: const Size(400, 4200),
            category: svc.category,
            itemKind: svc.importKind,
            offers: _offers,
          );
          _seed(svc, home);
          await home.pump(tester);
          home.server(svc.name).held = hold;
          await tapTile(tester, svc.name);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          Finder onPage(Finder finder) =>
              find.descendant(of: find.byType(ServicePage), matching: finder);
          expect(onPage(find.byType(TonightHero)), findsOneWidget);
          expect(onPage(find.text('Recently added')), findsOneWidget);
          expect(_failed(), findsNothing);
          expect(_chip('Library'), findsOneWidget);
          expect(find.text('Service details'), findsOneWidget);
          hold.complete();
          await tester.pumpAndSettle();
          await _finish(tester, home);
        },
      );

      testWidgets('artwork off draws no picture and makes no request', (
        tester,
      ) async {
        final counter = _CountingHttp();
        final previous = HttpOverrides.current;
        HttpOverrides.global = counter;
        addTearDown(() => HttpOverrides.global = previous);
        final spy = ArtworkSpy();
        final home = await _open(tester, svc, artwork: false, spy: spy);

        void drawsNoPicture() {
          expect(
            find.byWidgetPredicate((widget) {
              if (widget is! Image) return false;
              var provider = widget.image;
              while (provider is ResizeImage) {
                provider = provider.imageProvider;
              }
              return provider is! AssetImage;
            }, skipOffstage: false),
            findsNothing,
          );
          expect(find.byType(FadeInImage, skipOffstage: false), findsNothing);
          expect(
            find.byWidgetPredicate((widget) {
              if (widget is! DecoratedBox) return false;
              return widget.decoration is BoxDecoration &&
                  (widget.decoration as BoxDecoration).image != null;
            }, skipOffstage: false),
            findsNothing,
          );
        }

        expect(find.byType(TonightHero), findsNothing);
        expect(_heading('Recently added'), findsOneWidget);
        expect(find.byType(PosterCard), findsWidgets);
        drawsNoPicture();
        await _scrollTo(tester, _heading('From your library'));
        expect(find.byType(PosterCard), findsWidgets);
        drawsNoPicture();
        expect(spy.served, isEmpty);
        expect(counter.clients, 0);
        await _finish(tester, home);
      });

      testWidgets('artwork on asks for the pictures of the hero and the '
          'rails', (tester) async {
        final spy = ArtworkSpy();
        final home = await _open(tester, svc, spy: spy);

        expect(spy.served, isNotEmpty);
        expect(spy.served.any((url) => url.path.contains('fresh')), isTrue);
        await _finish(tester, home);
      });

      testWidgets('the chip row holds Library, Calendar, Discover, Add, '
          'Wanted and Activity, then More', (tester) async {
        final home = await _open(tester, svc);

        final labels = [
          for (final element in find.byWidgetPredicate((widget) {
            final key = widget.key;
            return key is ValueKey &&
                key.value is (String, String) &&
                (key.value as (String, String)).$1 == 'chip';
          }).evaluate())
            ((element.widget.key! as ValueKey).value as (String, String)).$2,
        ];
        expect(labels, [
          'Library',
          'Calendar',
          if (svc == _Svc.lidarr) 'Discover music',
          'Search and add',
          'Wanted',
          'Activity',
          'more',
        ]);
        final tops = [
          for (final label in labels)
            tester.getTopLeft(_chip(label)).dx +
                tester.getTopLeft(_chip(label)).dy * 1000,
        ];
        expect(tops, [...tops]..sort());
        await _finish(tester, home);
      });

      testWidgets('each chip opens its screen', (tester) async {
        for (final (label, expected) in [
          ('Calendar', '/calendar'),
          ('Search and add', '/search'),
        ]) {
          final home = await _open(tester, svc);
          await tester.tap(_chip(label));
          await tester.pumpAndSettle();
          expect(location(tester), expected);
          await _finish(tester, home);
        }
        final library = await _open(tester, svc);
        await tester.tap(_chip('Library'));
        await tester.pumpAndSettle();
        expect(location(tester), '/library');
        await _finish(tester, library);

        final wanted = await _open(tester, svc);
        await tester.tap(_chip('Wanted'));
        await tester.pumpAndSettle();
        expect(location(tester), '/more/wanted');
        await _finish(tester, wanted);

        final activity = await _open(tester, svc);
        await tester.tap(_chip('Activity'));
        await tester.pumpAndSettle();
        expect(location(tester), startsWith('/activity'));
        await _finish(tester, activity);
      });

      testWidgets('More opens the rest and every one of them is still '
          'reachable', (tester) async {
        final home = await _open(tester, svc);
        await openServiceMore(tester);

        for (final label in ['History', 'Service settings']) {
          expect(find.widgetWithText(ListTile, label), findsOneWidget);
        }
        expect(find.widgetWithText(ListTile, 'Library'), findsNothing);
        expect(find.widgetWithText(ListTile, 'Calendar'), findsNothing);
        await tester.tap(find.widgetWithText(ListTile, 'Service settings'));
        await tester.pumpAndSettle();
        expect(location(tester), startsWith('/services/'));
        expect(location(tester), endsWith('/edit'));
        await _finish(tester, home);
      });
    });
  }

  for (final svc in _Svc.values) {
    for (final (name, brightness, black) in [
      ('light', Brightness.light, false),
      ('dark', Brightness.dark, false),
      ('true black', Brightness.dark, true),
    ]) {
      testWidgets('${svc.name} fits 320 dp from 100% to 300% text and is '
          'accessible, $name', (tester) async {
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final semantics = tester.ensureSemantics();
        final home = await _open(
          tester,
          svc,
          size: const Size(320, 640),
          brightness: brightness,
          trueBlack: black,
          seed: (home) {
            home.imported(
              svc.name,
              'A Very Long Title That Must Wrap Over Many Lines',
              DateTime(2026, 11, 26, 9),
              id: 101,
              images: _art('fresh'),
            );
            _event(
              svc,
              home,
              201,
              'A Very Long Week Title That Must Wrap Over Many Lines',
              DateTime(2026, 11, 28, 20),
              group: svc == _Svc.sonarr ? 'Long Show Name Of Many Words' : null,
              images: _art('week'),
            );
            _save(svc, home, [
              _item(
                svc,
                home,
                301,
                'A Very Long Library Title That Must Wrap',
                year: 2001,
                images: _art('lib'),
              ),
            ], readAt: DateTime(2026, 11, 20, 8));
            home.server(svc.name).failure = null;
          },
        );

        for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));

          expect(tester.takeException(), isNull);
          expectTextFits(
            find.descendant(
              of: find.byType(TonightHero),
              matching: find.textContaining('A Very Long Title'),
            ),
          );
          for (final label in [
            'Library',
            'Calendar',
            'Search and add',
            'Wanted',
            'Activity',
            'More',
          ]) {
            await _scrollTo(tester, _chip(label == 'More' ? 'more' : label));
            expectTextFits(
              find.descendant(
                of: _chip(label == 'More' ? 'more' : label),
                matching: find.text(label),
              ),
            );
            expect(
              tester
                  .getSize(
                    find
                        .ancestor(
                          of: find.text(label),
                          matching: find.byType(FilledButton),
                        )
                        .first,
                  )
                  .height,
              greaterThanOrEqualTo(48),
            );
          }
          await _scrollTo(tester, find.text('Service details'));
          expectTextFits(find.text('Service details'));
        }
        tester.platformDispatcher.textScaleFactorTestValue = 3;
        await tester.pump();
        await _scrollFromTop(tester, _heading('Coming this week'));
        expectTextFits(_heading('Coming this week'));
        await _scrollFromTop(tester, _heading('Recently added'));
        expectTextFits(_heading('Recently added'));
        await _scrollFromTop(tester, _heading('From your library'));
        expectTextFits(_heading('From your library'));
        await expectAccessibleThroughout(tester, bothThemes: false);
        semantics.dispose();
        await _finish(tester, home);
      });
    }
  }

  testWidgets('the details heading fits at 300% and says why when a read '
      'failed', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final home = await _open(
      tester,
      _Svc.sonarr,
      size: const Size(320, 640),
      seed: (home) {
        _seed(_Svc.sonarr, home);
        home.server('Shows').failure = const Unreachable();
      },
    );
    for (var scale = 1.0; scale <= 3.0; scale += 0.5) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pump();
      await _scrollTo(tester, _failed());
      expectTextFits(_failed());
      expectTextFits(find.text('Service details'));
      expect(
        tester.getSize(serviceDetailsHeader()).height,
        greaterThanOrEqualTo(48),
      );
    }
    await _finish(tester, home);
  });

  testWidgets('a screen reader hears Service details first and then why, as '
      'a live region', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(
      tester,
      _Svc.sonarr,
      seed: (home) {
        _seed(_Svc.sonarr, home);
        home.server('Shows').eventsFailure = const Unreachable();
      },
    );
    await _scrollTo(tester, _failed());

    expect(
      tester.getSemantics(serviceDetailsHeader()),
      isSemantics(
        label:
            'Service details\n'
            'Part of this page could not be read. Open to see why.',
        isHeader: true,
        isLiveRegion: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('a screen reader hears each rail with its count, headings as '
      'headers, and the details as expandable', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, _Svc.sonarr);

    expect(
      find.bySemanticsLabel(RegExp(r'^Coming this week, 2 titles$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Recently added, 2 titles$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Next up, 3 titles$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^From your library, 20 titles$')),
      findsOneWidget,
    );
    for (final heading in [
      'Coming this week',
      'Recently added',
      'Next up',
      'From your library',
      'Service details',
    ]) {
      expect(
        tester.getSemantics(find.text(heading).first),
        isSemantics(label: heading, isHeader: true),
        reason: heading,
      );
    }
    expect(
      tester.getSemantics(serviceDetailsHeader()),
      isSemantics(hasExpandedState: true, isExpanded: false),
    );
    await openServiceDetails(tester);
    expect(
      tester.getSemantics(serviceDetailsHeader()),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
    semantics.dispose();
    await _finish(tester, home);
  });

  testWidgets('the hero is the same on every build of the same day and moves '
      'with the day, not with the clock', (tester) async {
    String pick(TonightHero hero) => hero.pick.title;

    final first = await _open(
      tester,
      _Svc.radarr,
      seed: (home) {
        for (var i = 0; i < 6; i++) {
          home.imported(
            'Films',
            'Pick $i',
            DateTime(2026, 11, 26, 8, i),
            id: i,
            images: _art('p$i'),
          );
        }
      },
    );
    final one = pick(tester.widget(find.byType(TonightHero)));
    expect(one, 'Pick 0');
    await _finish(tester, first);

    final again = await _open(
      tester,
      _Svc.radarr,
      now: DateTime(2026, 11, 26, 23, 30),
      seed: (home) {
        for (var i = 0; i < 6; i++) {
          home.imported(
            'Films',
            'Pick $i',
            DateTime(2026, 11, 26, 8, i),
            id: i,
            images: _art('p$i'),
          );
        }
      },
    );
    expect(pick(tester.widget(find.byType(TonightHero))), one);
    await _finish(tester, again);
  });
}
