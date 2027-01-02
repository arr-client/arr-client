library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/discover_hero.dart';
import 'package:arr_client/features/discover/discover_search_row.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 28, 12);

final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

ArtworkSpy _spy() => ArtworkSpy(serve: (_) => MemoryImage(_pixel));

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

int _realImages(WidgetTester tester) {
  var found = 0;
  for (final image in tester.widgetList<Image>(
    find.byType(Image, skipOffstage: false),
  )) {
    var provider = image.image;
    while (provider is ResizeImage) {
      provider = provider.imageProvider;
    }
    if (provider is! AssetImage && provider is! MemoryImage) found++;
  }
  return found;
}

void _seed(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    entry(
      1,
      'Held Film',
      availability: Availability.available,
      backdrop: 'held',
    ),
    entry(
      2,
      'Asked Film',
      requestStatus: RequestStatus.pending,
      backdrop: 'asked',
    ),
    entry(3, 'Bare Film'),
    entry(
      4,
      'Fresh One',
      type: DiscoveryMediaType.series,
      year: 2025,
      backdrop: 'fresh',
      poster: 'fresh-poster',
    ),
  ]);
}

void _seedMany(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    for (var id = 10; id < 15; id++)
      entry(id, 'Pick $id', backdrop: 'pick-$id', poster: 'poster-$id'),
  ]);
}

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3200),
  void Function(TabSeerr seerr)? seed,
  double textScale = 1,
  bool trueBlack = false,
  bool rtl = false,
  bool artwork = true,
  Set<ServicePermission> permissions = TabHarness.browsing,
  DateTime Function()? clock,
  List<Override> overrides = const [],
  List<SavedTitle> Function(String instanceId)? saved,
}) async {
  final home = await TabHarness.start(
    tester,
    size: size,
    seed: seed ?? _seed,
    permissions: permissions,
  );
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  if (saved != null) {
    final profile = await home.app.activeProfile;
    await home.app.services.preferences.saveSavedTitles(
      profile,
      saved(home.instanceId),
    );
  }
  await home.pump(
    tester,
    overrides: overrides.isEmpty ? [_spy().override] : overrides,
    clock: clock ?? () => _noon,
    textScale: textScale,
    trueBlack: trueBlack,
    rtl: rtl,
  );
  return home;
}

Finder _hero() => find.byType(DiscoverHero);

Finder _inHero(Finder finder) => find.descendant(of: _hero(), matching: finder);

Finder _request() => _inHero(find.widgetWithText(FilledButton, 'Request'));

Finder _openPage() => _inHero(find.widgetWithText(FilledButton, 'Open page'));

Finder _save() =>
    _inHero(find.widgetWithText(OutlinedButton, 'Save for later'));

Finder _unsave() =>
    _inHero(find.widgetWithText(OutlinedButton, 'Remove from saved'));

String _leading(WidgetTester tester) =>
    tester.widget<TitleHeader>(_inHero(find.byType(TitleHeader))).title;

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

double _railTop(WidgetTester tester, String heading) => _top(
  tester,
  find.descendant(
    of: find.byType(PosterRail, skipOffstage: false),
    matching: find.text(heading, skipOffstage: false),
  ),
);

Future<void> _pullToRefresh(WidgetTester tester) async {
  unawaited(
    tester
        .state<RefreshIndicatorState>(
          find.descendant(
            of: find.byType(DiscoverBrowse),
            matching: find.byType(RefreshIndicator),
          ),
        )
        .show(),
  );
  await tester.pump();
  await settle(tester);
  await tester.pump(const Duration(seconds: 1));
}

int _depth(TabHarness home) =>
    home.router.routerDelegate.currentConfiguration.matches.length;

Future<void> _done(WidgetTester tester, TabHarness home) async {
  await home.stop(tester);
}

void main() {
  group('the order of the page', () {
    testWidgets('the hero follows the search row and leads Trending', (
      tester,
    ) async {
      final home = await _open(tester);

      expect(find.byType(DiscoverSearchRow), findsOneWidget);
      expect(_hero(), findsOneWidget);
      expect(_leading(tester), 'Fresh One');
      expect(
        _top(tester, find.byType(DiscoverSearchRow)),
        lessThan(_top(tester, _hero())),
      );
      expect(_top(tester, _hero()), lessThan(_railTop(tester, 'Trending')));
      await _done(tester, home);
    });

    testWidgets('the approvals line, Saved for later and Your requests come '
        'after the Trending rail', (tester) async {
      final home = await _open(
        tester,
        permissions: TabHarness.managing,
        seed: (seerr) {
          _seed(seerr);
          seerr.waiting = const RequestBoard(
            counts: RequestCounts(
              pending: 3,
              processing: 0,
              available: 0,
              declined: 0,
              failed: 0,
            ),
            scope: RequestScope.everyone,
          );
          seerr.everyRequest = [askedFor(1, tmdb: 9)];
        },
        saved: (id) => [
          SavedTitle(
            serviceId: id,
            mediaType: DiscoveryMediaType.movie,
            tmdbId: 9,
            title: 'Kept Film',
            year: 2024,
          ),
        ],
      );

      final approvals = _top(
        tester,
        find.text('3 requests are waiting for your approval'),
      );
      final saved = _railTop(tester, 'Saved for later');
      final requests = _railTop(tester, 'Your requests');
      final trending = _railTop(tester, 'Trending');
      expect(_top(tester, _hero()), lessThan(trending));
      expect(trending, lessThan(approvals));
      expect(approvals, lessThan(saved));
      expect(saved, lessThan(requests));
      final popularMovies = _top(
        tester,
        find.text('Popular movies', skipOffstage: false),
      );
      final popularSeries = _top(
        tester,
        find.text('Popular series', skipOffstage: false),
      );
      expect(requests, lessThan(popularMovies));
      expect(popularMovies, lessThan(popularSeries));
      await _done(tester, home);
    });

    testWidgets('the rails below are the same rails', (tester) async {
      final home = await _open(tester);

      for (final heading in [
        'Trending',
        'Popular movies',
        'Popular series',
        'Upcoming movies',
        'Upcoming series',
      ]) {
        expect(find.text(heading, skipOffstage: false), findsWidgets);
      }
      for (final name in ['Fresh One', 'Held Film', 'Bare Film']) {
        expect(
          find.byWidgetPredicate(
            (widget) => widget is PosterCard && widget.title == name,
          ),
          findsOneWidget,
          reason: name,
        );
      }
      await _done(tester, home);
    });
  });

  group('the page edge', () {
    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      final margin = width < 600 ? 16.0 : max(24.0, (width - 840) / 2);
      for (final rtl in [false, true]) {
        testWidgets(
          'the name and the buttons start ${margin.round()} dp from the '
          'edge at ${width.round()} dp, '
          '${rtl ? 'right to left' : 'left to right'}',
          (tester) async {
            final home = await _open(tester, size: Size(width, 3200), rtl: rtl);

            final page = tester.getRect(_hero());
            double edge(Finder finder) {
              final rect = tester.getRect(finder.first);
              return rtl ? page.right - rect.right : rect.left - page.left;
            }

            expect(edge(_inHero(find.text('Fresh One'))), margin);
            expect(edge(_inHero(find.textContaining('Trending now'))), margin);
            expect(edge(_request()), margin);
            expect(edge(_save()), margin);
            expect(
              edge(_inHero(find.byType(TitleHeader))),
              0,
              reason: 'the picture bleeds to the edge',
            );
            await _done(tester, home);
          },
        );
      }
    }
  });

  group('who leads', () {
    testWidgets('never a title that is held, asked for or has no backdrop', (
      tester,
    ) async {
      final home = await _open(tester);

      expect(_leading(tester), 'Fresh One');
      for (final never in ['Held Film', 'Asked Film', 'Bare Film']) {
        expect(_inHero(find.text(never)), findsNothing);
      }
      await _done(tester, home);
    });

    testWidgets('a title with an active request does not lead', (tester) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            entry(1, 'Busy Film', backdrop: 'busy', hasActiveRequest: true),
            entry(2, 'Calm Film', backdrop: 'calm'),
          ]);
        },
      );

      expect(_leading(tester), 'Calm Film');
      await _done(tester, home);
    });

    testWidgets('no title that may lead means no hero and no gap', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            entry(1, 'Held Film', availability: Availability.available),
            entry(2, 'Bare Film'),
          ]);
        },
      );

      expect(tester.getSize(_hero()).height, 0);
      expect(find.byType(DiscoverHeroSkeleton), findsNothing);
      expect(find.byType(TitleHeader), findsNothing);
      await _done(tester, home);
    });

    testWidgets('a blocklisted or deleted title never leads', (tester) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            entry(
              1,
              'Barred Film',
              availability: Availability.blocklisted,
              backdrop: 'barred',
            ),
            entry(
              2,
              'Gone Film',
              availability: Availability.deleted,
              backdrop: 'gone',
            ),
          ]);
        },
      );

      expect(tester.getSize(_hero()).height, 0);
      expect(find.byType(TitleHeader), findsNothing);
      await _done(tester, home);
    });

    testWidgets('a blocklisted title is skipped for the next one', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            entry(
              1,
              'Barred Film',
              availability: Availability.blocklisted,
              backdrop: 'barred',
            ),
            entry(2, 'Open Film', backdrop: 'open'),
          ]);
        },
      );

      expect(_inHero(find.text('Open Film')), findsOneWidget);
      expect(_inHero(find.text('Barred Film')), findsNothing);
      await _done(tester, home);
    });

    testWidgets('an empty Trending leaves nothing, not even an invitation', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (seerr) => seerr.pages[DiscoveryCategory.trending] = tabPage([]),
      );

      expect(tester.getSize(_hero()).height, 0);
      expect(find.byType(TitleHeader), findsNothing);
      expect(find.text('Trending now'), findsNothing);
      await _done(tester, home);
    });

    testWidgets('a failed Trending leaves no hero and no gap, and the rail '
        'keeps its quiet retry', (tester) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable());
        },
      );

      expect(tester.getSize(_hero()).height, 0);
      expect(find.byType(DiscoverHeroSkeleton), findsNothing);
      expect(find.text('Could not read Trending'), findsOneWidget);
      expect(find.bySemanticsLabel('Retry Trending'), findsOneWidget);
      expect(
        _top(tester, find.text('Trending')) -
            tester.getBottomLeft(find.byType(DiscoverSearchRow)).dy,
        lessThan(40),
      );
      await _done(tester, home);
    });

    testWidgets('while Trending is being read a block of the hero stands in '
        'for it, with a spoken label', (tester) async {
      final gate = Completer<void>();
      final home = await _open(
        tester,
        seed: (seerr) {
          _seed(seerr);
          seerr.gate = gate;
        },
      );

      expect(find.byType(DiscoverHeroSkeleton), findsOneWidget);
      expect(
        find.bySemanticsLabel('Loading the featured title'),
        findsOneWidget,
      );
      expect(find.byType(TitleHeader), findsNothing);
      expect(
        tester.getSize(find.byType(DiscoverHeroSkeleton)).height,
        225 + 152,
      );
      gate.complete();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(DiscoverHeroSkeleton), findsNothing);
      expect(_leading(tester), 'Fresh One');
      await _done(tester, home);
    });
  });

  group('what the hero says and offers', () {
    testWidgets('names the title, why, its kind and year, and offers Request '
        'and Save for later', (tester) async {
      final home = await _open(tester);

      expect(_inHero(find.text('Fresh One')), findsOneWidget);
      expect(
        _inHero(find.text('Trending now · Series · 2025')),
        findsOneWidget,
      );
      expect(_request(), findsOneWidget);
      expect(_save(), findsOneWidget);
      expect(_openPage(), findsNothing);
      await _done(tester, home);
    });

    testWidgets('a title with no year says why and its kind only', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            entry(1, 'Yearless', year: null, backdrop: 'yearless'),
          ]);
        },
      );

      expect(_inHero(find.text('Trending now · Movie')), findsOneWidget);
      expect(
        find.bySemanticsLabel('Yearless, Trending now, Movie'),
        findsOneWidget,
      );
      await _done(tester, home);
    });

    testWidgets('Request opens the request screen of the title', (
      tester,
    ) async {
      final home = await _open(tester);

      await tester.tap(_request());
      await settle(tester);

      expect(find.textContaining('item request-4'), findsOneWidget);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('Request once: a double tap opens one request screen', (
      tester,
    ) async {
      final home = await _open(tester);
      final before = _depth(home);

      await tester.tap(_request());
      await tester.tap(_request(), warnIfMissed: false);
      await settle(tester);

      expect(_depth(home), before + 1);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('a double tap on the picture opens one title page', (
      tester,
    ) async {
      final home = await _open(tester);
      final before = _depth(home);

      await tester.tap(_inHero(find.text('Fresh One')));
      await tester.tap(_inHero(find.text('Fresh One')), warnIfMissed: false);
      await settle(tester);

      expect(_depth(home), before + 1);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('the request screen opens again after it was dismissed', (
      tester,
    ) async {
      final home = await _open(tester);
      final before = _depth(home);

      await tester.tap(_request());
      await settle(tester);
      expect(_depth(home), before + 1);
      home.router.pop();
      await settle(tester);
      expect(_depth(home), before);
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(_request());
      await settle(tester);
      expect(_depth(home), before + 1);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('the title page opens again after it was dismissed', (
      tester,
    ) async {
      final home = await _open(tester);
      final before = _depth(home);

      await tester.tap(_inHero(find.text('Fresh One')));
      await settle(tester);
      expect(_depth(home), before + 1);
      home.router.pop();
      await settle(tester);
      expect(_depth(home), before);
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(_inHero(find.text('Fresh One')));
      await settle(tester);
      expect(_depth(home), before + 1);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('Request works again after the route failed to open', (
      tester,
    ) async {
      final home = await _open(tester);
      final before = _depth(home);
      final errors = <Object>[];

      home.seerr.routeFails = true;
      await runZonedGuarded(
        () => tester.tap(_request()),
        (error, stack) => errors.add(error),
      );
      await settle(tester);
      expect(errors, hasLength(1));
      expect(_depth(home), before);

      home.seerr.routeFails = false;
      await tester.tap(_request());
      await settle(tester);
      expect(_depth(home), before + 1);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('the title page works again after the route failed to open', (
      tester,
    ) async {
      final home = await _open(tester);
      final before = _depth(home);
      final errors = <Object>[];

      home.seerr.routeFails = true;
      await runZonedGuarded(
        () => tester.tap(_inHero(find.text('Fresh One'))),
        (error, stack) => errors.add(error),
      );
      await settle(tester);
      expect(errors, hasLength(1));
      expect(_depth(home), before);

      home.seerr.routeFails = false;
      await tester.tap(_inHero(find.text('Fresh One')));
      await settle(tester);
      expect(_depth(home), before + 1);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('tapping the picture and name opens the title page', (
      tester,
    ) async {
      final home = await _open(tester);

      await tester.tap(_inHero(find.text('Fresh One')));
      await settle(tester);

      expect(find.textContaining('item title-4'), findsOneWidget);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('after a request the same title stays, says Requested and '
        'offers no Request', (tester) async {
      final home = await _open(tester, seed: _seedMany);
      final first = _leading(tester);
      final id = int.parse(first.substring(5));

      await tester.tap(_request());
      await settle(tester);
      home.seerr.pages[DiscoveryCategory.trending] = tabPage([
        for (var n = 10; n < 15; n++)
          entry(
            n,
            'Pick $n',
            backdrop: 'pick-$n',
            requestStatus: n == id ? RequestStatus.pending : null,
          ),
      ]);
      home.router.pop();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));

      expect(_leading(tester), first);
      expect(_inHero(find.text('Requested')), findsOneWidget);
      expect(_request(), findsNothing);
      expect(_openPage(), findsNothing);
      expect(_save(), findsOneWidget);
      await _done(tester, home);
    });

    testWidgets('a title that became available says Open page and offers no '
        'Save for later', (tester) async {
      final home = await _open(tester, seed: _seedMany);
      final first = _leading(tester);
      final id = int.parse(first.substring(5));

      await tester.tap(_request());
      await settle(tester);
      home.seerr.pages[DiscoveryCategory.trending] = tabPage([
        for (var n = 10; n < 15; n++)
          entry(
            n,
            'Pick $n',
            backdrop: 'pick-$n',
            availability: n == id
                ? Availability.available
                : Availability.unknown,
          ),
      ]);
      home.router.pop();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));

      expect(_leading(tester), first);
      expect(_openPage(), findsOneWidget);
      expect(_request(), findsNothing);
      expect(_save(), findsNothing);
      expect(_unsave(), findsNothing);
      await _done(tester, home);
    });

    testWidgets('a partly available title offers Open page and Save for '
        'later', (tester) async {
      final home = await _open(tester, seed: _seedMany);
      final first = _leading(tester);
      final id = int.parse(first.substring(5));

      await tester.tap(_request());
      await settle(tester);
      home.seerr.pages[DiscoveryCategory.trending] = tabPage([
        for (var n = 10; n < 15; n++)
          entry(
            n,
            'Pick $n',
            backdrop: 'pick-$n',
            availability: n == id ? Availability.partial : Availability.unknown,
          ),
      ]);
      home.router.pop();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));

      expect(_openPage(), findsOneWidget);
      expect(_request(), findsNothing);
      expect(_save(), findsOneWidget);
      await _done(tester, home);
    });

    testWidgets('Save for later keeps the title and says so as a live '
        'region, and Remove takes it off', (tester) async {
      final home = await _open(tester);

      await tester.tap(_save());
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));

      const line = 'Fresh One is saved for later. Kept on this device only.';
      expect(_inHero(find.text(line)), findsOneWidget);
      expect(
        tester.getSemantics(_inHero(find.text(line))),
        isSemantics(label: line, isLiveRegion: true),
      );
      expect(_unsave(), findsOneWidget);
      expect(_save(), findsNothing);
      expect(_leading(tester), 'Fresh One');

      await tester.tap(_unsave());
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        _inHero(find.text('Fresh One removed from saved.')),
        findsOneWidget,
      );
      expect(_save(), findsOneWidget);
      await _done(tester, home);
    });

    testWidgets('a saved hero title is offered Remove from saved', (
      tester,
    ) async {
      final home = await _open(
        tester,
        saved: (id) => [
          SavedTitle(
            serviceId: id,
            mediaType: DiscoveryMediaType.series,
            tmdbId: 4,
            title: 'Fresh One',
            year: 2025,
          ),
        ],
      );

      expect(_unsave(), findsOneWidget);
      expect(_save(), findsNothing);
      await _done(tester, home);
    });
  });

  group('old answers', () {
    testWidgets('a failed later read keeps the hero with Read at and offers '
        'Open page, never Request', (tester) async {
      final home = await _open(tester);
      expect(_request(), findsOneWidget);
      expect(_inHero(find.textContaining('Read at')), findsNothing);

      home.seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable());
      await _pullToRefresh(tester);
      await settle(tester);

      expect(_leading(tester), 'Fresh One');
      expect(_inHero(find.textContaining('Read at')), findsOneWidget);
      expect(_openPage(), findsOneWidget);
      expect(_request(), findsNothing);
      await _done(tester, home);
    });

    testWidgets('a read of exactly 15 minutes is not old, one second more '
        'is', (tester) async {
      for (final (extra, old) in [
        (const Duration(minutes: 15), false),
        (const Duration(minutes: 15, seconds: 1), true),
      ]) {
        var now = _noon;
        final gate = Completer<void>();
        final home = await _open(tester, seed: _seedMany, clock: () => now);
        home.seerr.gate = gate;
        now = _noon.add(extra);

        await _pullToRefresh(tester);

        expect(
          _request(),
          old ? findsNothing : findsOneWidget,
          reason: '$extra',
        );
        expect(
          _openPage(),
          old ? findsOneWidget : findsNothing,
          reason: '$extra',
        );
        expect(
          _inHero(find.textContaining('Read at')),
          old ? findsOneWidget : findsNothing,
          reason: '$extra',
        );
        gate.complete();
        await _done(tester, home);
      }
    });
  });

  group('which title, and when it changes', () {
    Future<String> leadOn(
      WidgetTester tester,
      DateTime Function() clock,
    ) async {
      final home = await _open(tester, seed: _seedMany, clock: clock);
      final title = _leading(tester);
      await _done(tester, home);
      return title;
    }

    testWidgets('is the same all day and in any time zone form of the clock', (
      tester,
    ) async {
      final morning = await leadOn(tester, () => DateTime(2026, 12, 28, 0, 30));
      final evening = await leadOn(
        tester,
        () => DateTime(2026, 12, 28, 23, 30),
      );
      final utc = await leadOn(tester, () => DateTime(2026, 12, 28, 9).toUtc());

      expect(evening, morning);
      expect(utc, morning);
    });

    testWidgets('is another title on another day', (tester) async {
      final today = await leadOn(tester, () => DateTime(2026, 12, 28, 9));
      final tomorrow = await leadOn(tester, () => DateTime(2026, 12, 29, 9));

      expect(tomorrow, isNot(today));
    });

    testWidgets('changes on pull to refresh and not on a timer', (
      tester,
    ) async {
      final home = await _open(tester, seed: _seedMany);
      final first = _leading(tester);

      await tester.pump(const Duration(hours: 2));
      await tester.pump(const Duration(hours: 2));
      expect(_leading(tester), first);

      await _pullToRefresh(tester);
      await settle(tester);
      final second = _leading(tester);
      expect(second, isNot(first));

      await _pullToRefresh(tester);
      await settle(tester);
      expect(_leading(tester), isNot(second));
      await _done(tester, home);
    });

    testWidgets('stays put when the rail is read again after returning from '
        'a title', (tester) async {
      final home = await _open(tester, seed: _seedMany);
      final first = _leading(tester);

      await tester.tap(_inHero(find.text(first)));
      await settle(tester);
      home.router.pop();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));

      expect(_leading(tester), first);
      await _done(tester, home);
    });
  });

  group('artwork', () {
    testWidgets('asks for the backdrop when third-party artwork is on', (
      tester,
    ) async {
      final spy = _spy();
      final home = await _open(tester, overrides: [spy.override]);

      expect(
        spy.served,
        contains(Uri.parse('https://images.invalid/fresh.jpg')),
      );
      expect(_inHero(find.byType(Image)), findsOneWidget);
      await _done(tester, home);
    });

    testWidgets('with artwork off the hero is typographic and no picture is '
        'asked for anywhere', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        overrides: [spy.override],
      );

      expect(_leading(tester), 'Fresh One');
      expect(_request(), findsOneWidget);
      expect(_inHero(find.byType(Image, skipOffstage: false)), findsNothing);
      expect(_realImages(tester), 0);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).image != null,
          skipOffstage: false,
        ),
        findsNothing,
      );
      expect(find.byType(FadeInImage, skipOffstage: false), findsNothing);
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      await _done(tester, home);
    });

    testWidgets('the hero adds no Hero, so the same title in Trending and a '
        'tapped poster never share a tag', (tester) async {
      final home = await _open(tester, overrides: [_spy().override]);
      expect(find.byType(Hero), findsNothing);

      final card = find.byWidgetPredicate(
        (widget) => widget is PosterCard && widget.title == 'Fresh One',
      );
      await tester.ensureVisible(card);
      await tester.pump();
      await tester.tap(card);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(Hero), findsNothing);
      expect(find.byType(Hero, skipOffstage: false), findsNothing);
      expect(tester.takeException(), isNull);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });

    testWidgets('tapping the hero starts no Hero flight', (tester) async {
      final home = await _open(tester, overrides: [_spy().override]);

      await tester.tap(_inHero(find.text('Fresh One')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(Hero), findsNothing);
      expect(tester.takeException(), isNull);
      home.router.pop();
      await settle(tester);
      await _done(tester, home);
    });
  });

  group('how it reads aloud', () {
    testWidgets('the picture and name are one label, the buttons are named '
        'and the order follows the page', (tester) async {
      final home = await _open(tester);

      const label = 'Fresh One, 2025, Trending now, Series';
      expect(find.bySemanticsLabel(label), findsOneWidget);
      final info = tester.getSemantics(find.bySemanticsLabel(label));
      final data = info.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      var children = 0;
      info.visitChildren((_) {
        children++;
        return true;
      });
      expect(children, 0);
      expect(
        find.bySemanticsLabel('Trending now · Series · 2025'),
        findsNothing,
      );

      final request = tester
          .getSemantics(find.bySemanticsLabel('Request Fresh One from Seerr'))
          .getSemanticsData();
      expect(request.flagsCollection.isButton, isTrue);
      expect(request.hasAction(SemanticsAction.tap), isTrue);
      final save = tester
          .getSemantics(find.bySemanticsLabel('Save Fresh One for later'))
          .getSemanticsData();
      expect(save.flagsCollection.isButton, isTrue);

      final order = [
        _top(tester, _inHero(find.byType(TitleHeader))),
        _top(tester, _request()),
        _top(tester, _save()),
        _railTop(tester, 'Trending'),
      ];
      expect(order, orderedEquals([...order]..sort()));
      expect(order.toSet(), hasLength(4));
      await _done(tester, home);
    });

    testWidgets('Open page is named for the title it opens', (tester) async {
      final home = await _open(tester);
      home.seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable());
      await _pullToRefresh(tester);
      await settle(tester);

      final open = tester.getSemantics(_openPage()).getSemanticsData();
      expect(open.label, 'Open page');
      expect(open.flagsCollection.isButton, isTrue);
      expect(open.hasAction(SemanticsAction.tap), isTrue);
      await _done(tester, home);
    });
  });

  group('touch targets', () {
    testWidgets('both buttons are at least 48 dp tall and wide', (
      tester,
    ) async {
      final home = await _open(tester);

      for (final button in [_request(), _save()]) {
        final size = tester.getSize(button);
        expect(size.height, greaterThanOrEqualTo(48));
        expect(size.width, greaterThanOrEqualTo(48));
      }
      await _done(tester, home);
    });

    testWidgets('Open page is at least 48 dp tall', (tester) async {
      final home = await _open(tester);
      home.seerr.pages[DiscoveryCategory.trending] = const Err(Unreachable());
      await _pullToRefresh(tester);
      await settle(tester);

      expect(tester.getSize(_openPage()).height, greaterThanOrEqualTo(48));
      await _done(tester, home);
    });
  });

  for (final scale in [1.0, 1.5, 2.0, 3.0]) {
    for (final mode in ['light and dark', 'true black']) {
      testWidgets('at 320 dp and ${scale * 100}% text in $mode the hero '
          'fits, is whole and is accessible', (tester) async {
        final semantics = tester.ensureSemantics();
        final home = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          trueBlack: mode == 'true black',
        );

        expect(tester.takeException(), isNull);
        expect(_leading(tester), 'Fresh One');
        final paragraphs = _inHero(find.byType(RichText));
        expectTextFits(paragraphs);
        for (final element in paragraphs.evaluate()) {
          final paragraph = element.renderObject;
          if (paragraph is! RenderParagraph) continue;
          expect(
            paragraph.didExceedMaxLines,
            isFalse,
            reason: '"${paragraph.text.toPlainText()}" is cut off',
          );
        }
        for (final button in [_request(), _save()]) {
          await tester.ensureVisible(button);
          await tester.pump();
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(button).width, lessThanOrEqualTo(320));
          final rect = tester.getRect(button);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(320));
        }
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, 4000),
        );
        await tester.pumpAndSettle();
        await expectAccessible(tester, bothThemes: mode != 'true black');
        expectColourNotAlone(tester);
        semantics.dispose();
        await _done(tester, home);
      });
    }
  }

  testWidgets('with Remove animations on the hero has no motion of its own', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final home = await _open(tester);

    expect(_leading(tester), 'Fresh One');
    expect(_request(), findsOneWidget);
    for (final motion in [
      find.byType(AnimatedSwitcher, skipOffstage: false),
      find.byType(AnimatedOpacity, skipOffstage: false),
      find.byType(AnimatedContainer, skipOffstage: false),
    ]) {
      expect(_inHero(motion), findsNothing);
    }
    await _done(tester, home);
  });

  testWidgets('is built once and the rails below stay lazy', (tester) async {
    final home = await _open(
      tester,
      size: const Size(320, 500),
      seed: (seerr) {
        _seed(seerr);
        seerr.pages[DiscoveryCategory.popularMovies] = tabPage([
          for (var id = 100; id < 140; id++) entry(id, 'Long $id'),
        ]);
      },
    );

    expect(_hero(), findsOneWidget);
    expect(
      tester.widgetList(find.byType(PosterCard, skipOffstage: false)).length,
      lessThan(20),
    );
    await _done(tester, home);
  });
}
