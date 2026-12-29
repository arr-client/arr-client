library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/discover_quick_sheet.dart';
import 'package:arr_client/features/discover/discover_rails_data.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'support.dart' show DiscoverHarness;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 24, 12);

DateTime _day(int n) => DateTime(2026, 12, n);

const _movie = DiscoveryMediaType.movie;
const _series = DiscoveryMediaType.series;

const _ready = 'Ready to watch';
const _yours = 'Your requests';

DiscoveryRef _ref(int tmdb, [DiscoveryMediaType type = _movie]) =>
    DiscoveryRef(mediaType: type, tmdbId: tmdb);

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

bool _networkImage(Widget widget) {
  if (widget is! Image) return false;
  var image = widget.image;
  while (image is ResizeImage) {
    image = image.imageProvider;
  }
  return image is NetworkImage;
}

void _seed(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([entry(900, 'Trend One')]);
  seerr.everyRequest = [
    askedFor(
      1,
      tmdb: 11,
      status: RequestStatus.approved,
      availability: Availability.available,
      created: _day(1),
    ),
    askedFor(
      2,
      tmdb: 12,
      type: _series,
      status: RequestStatus.pending,
      created: _day(5),
    ),
    askedFor(
      3,
      tmdb: 13,
      status: RequestStatus.approved,
      availability: Availability.available,
      created: _day(3),
    ),
    askedFor(
      4,
      tmdb: 14,
      status: RequestStatus.approved,
      availability: Availability.processing,
      created: _day(4),
    ),
    askedFor(5, tmdb: 15, status: RequestStatus.declined, created: _day(2)),
    askedFor(
      6,
      tmdb: 16,
      status: RequestStatus.pending,
      created: _day(9),
      by: 2,
    ),
  ];
  seerr.knownTitles
    ..[_ref(11)] = entry(11, 'Ready Old', poster: 'old', year: 2020)
    ..[_ref(12, _series)] = entry(
      12,
      'Waiting Show',
      type: _series,
      poster: 'wait',
    )
    ..[_ref(13)] = entry(13, 'Ready New', poster: 'new')
    ..[_ref(14)] = entry(14, 'Adding Film')
    ..[_ref(16)] = entry(16, 'Someone Elses');
}

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3200),
  void Function(TabSeerr seerr)? seed,
  Set<ServicePermission> permissions = TabHarness.browsing,
  bool artwork = true,
  ArtworkSpy? spy,
  bool trueBlack = false,
  double textScale = 1,
  DateTime Function()? clock,
}) async {
  final home = await TabHarness.start(
    tester,
    size: size,
    permissions: permissions,
    seed: seed ?? _seed,
  );
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    now: clock == null ? _noon : null,
    trueBlack: trueBlack,
    textScale: textScale,
    overrides: [
      ?spy?.override,
      if (clock != null) clockProvider.overrideWithValue(clock),
    ],
  );
  return home;
}

Finder _rail(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterRail && widget.title == title,
  skipOffstage: false,
);

List<PosterCard> _cards(WidgetTester tester, String title) => [
  for (final card in tester.widgetList<PosterCard>(
    find.descendant(
      of: _rail(title),
      matching: find.byType(PosterCard, skipOffstage: false),
    ),
  ))
    card,
];

List<String> _names(WidgetTester tester, String title) => [
  for (final card in _cards(tester, title)) card.title,
];

Finder _card(String title) => find
    .ancestor(
      of: find.text(title, skipOffstage: false),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

PosterChip? _chip(WidgetTester tester, String title) =>
    tester.widget<PosterCard>(_card(title)).chip;

Finder _scrollable() => find
    .descendant(
      of: find.byType(DiscoverBrowse),
      matching: find.byType(Scrollable),
    )
    .first;

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(DiscoverBrowse)));

Future<void> _refresh(WidgetTester tester) async {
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

Future<void> _reread(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _back(WidgetTester tester, TabHarness home) async {
  home.router.pop();
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Result<ResultPage<MediaRequest>, ServiceFailure> _page(
  List<MediaRequest> items,
) => Ok(ResultPage(items: items, page: 1, hasMore: false));

void main() {
  testWidgets('own requests come as two rails, the ready ones under Ready to '
      'watch, each newest first', (tester) async {
    final home = await _open(tester);

    expect(_names(tester, _ready), ['Ready New', 'Ready Old']);
    expect(_names(tester, _yours), ['Waiting Show', 'Adding Film', 'Movie']);
    expect(_rail(_ready), findsOneWidget);
    expect(_rail(_yours), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_ready)).dy,
      lessThan(tester.getTopLeft(find.text(_yours)).dy),
    );
    await home.stop(tester);
  });

  testWidgets('only the signed-in user is asked for and shown', (tester) async {
    final home = await _open(tester);

    expect(home.seerr.listAsks, isNotEmpty);
    expect(home.seerr.listAsks, everyElement(isTrue));
    expect(find.text('Someone Elses', skipOffstage: false), findsNothing);
    expect(home.seerr.detailAsks, isNot(contains(_ref(16))));
    await home.stop(tester);
  });

  testWidgets('the rails sit after the Trending rail and the approval line, '
      'before the other category rails', (tester) async {
    final home = await _open(
      tester,
      permissions: TabHarness.managing,
      seed: (seerr) {
        _seed(seerr);
        seerr.waiting = const RequestBoard(
          counts: RequestCounts(
            pending: 2,
            processing: 0,
            available: 0,
            declined: 0,
            failed: 0,
          ),
          scope: RequestScope.everyone,
        );
      },
    );

    final approval = tester
        .getTopLeft(find.text('2 requests are waiting for your approval'))
        .dy;
    final ready = tester.getTopLeft(find.text(_ready)).dy;
    final yours = tester.getTopLeft(find.text(_yours)).dy;
    final trending = tester.getTopLeft(find.text('Trending')).dy;
    expect(trending, lessThan(approval));
    expect(approval, lessThan(ready));
    expect(ready, lessThan(yours));
    await home.stop(tester);
  });

  testWidgets('with nothing ready the one rail is Your requests and Ready to '
      'watch is not said', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = [
          for (final request in seerr.everyRequest)
            if (request.availability != Availability.available) request,
        ];
      },
    );

    expect(_names(tester, _yours), ['Waiting Show', 'Adding Film', 'Movie']);
    expect(_rail(_ready), findsNothing);
    expect(find.text(_ready, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('with only ready requests there is no Your requests heading', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = [
          for (final request in seerr.everyRequest)
            if (request.availability == Availability.available) request,
        ];
      },
    );

    expect(_names(tester, _ready), ['Ready New', 'Ready Old']);
    expect(_rail(_yours), findsNothing);
    expect(find.text(_yours, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('no request leaves no heading, no skeleton and no invitation', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = [
          askedFor(6, tmdb: 16, status: RequestStatus.pending, by: 2),
        ];
      },
    );

    expect(_rail(_ready), findsNothing);
    expect(_rail(_yours), findsNothing);
    expect(find.text(_yours, skipOffstage: false), findsNothing);
    expect(find.text(_ready, skipOffstage: false), findsNothing);
    expect(find.bySemanticsLabel('Loading $_yours'), findsNothing);
    expect(find.textContaining('Could not read $_yours'), findsNothing);
    expect(find.textContaining('request something'), findsNothing);
    expect(find.textContaining('Request a'), findsNothing);
    expect(find.textContaining('requested'), findsNothing);
    expect(home.seerr.detailAsks, isEmpty);
    await home.stop(tester);
  });

  testWidgets('a profile with no request source gets no rail and no ask', (
    tester,
  ) async {
    final home = await DiscoverHarness.start(tester, withRequests: false);
    await home.pump(tester);

    expect(find.text(_yours, skipOffstage: false), findsNothing);
    expect(find.text(_ready, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a poster carries its state in a word and an icon, and waiting '
      'is not red', (tester) async {
    final home = await _open(tester);

    final dark = ItemStateColors.dark;
    final ready = _chip(tester, 'Ready New')!;
    expect(ready.label, 'Ready');
    expect(ready.icon, Icons.check_circle);
    expect(ready.color, dark.of(ItemState.downloaded).accent);
    final waiting = _chip(tester, 'Waiting Show')!;
    expect(waiting.label, 'Waiting for approval');
    expect(waiting.icon, Icons.schedule);
    expect(waiting.color, isNull);
    final adding = _chip(tester, 'Adding Film')!;
    expect(adding.label, 'Being added');
    expect(adding.icon, Icons.downloading);
    expect(adding.color, isNull);
    final declined = _chip(tester, 'Movie')!;
    expect(declined.label, 'Declined');
    expect(declined.icon, Icons.block);
    expect(declined.color, dark.of(ItemState.missing).accent);
    for (final chip in [waiting, adding]) {
      expect(chip.color, isNot(dark.of(ItemState.missing).accent));
    }
    for (final (title, word) in [
      ('Ready New', 'Ready'),
      ('Waiting Show', 'Waiting for approval'),
      ('Adding Film', 'Being added'),
      ('Movie', 'Declined'),
    ]) {
      expect(
        find.descendant(of: _card(title), matching: find.text(word)),
        findsOneWidget,
        reason: title,
      );
    }
    await home.stop(tester);
  });

  testWidgets('a failed, removed and blocklisted request each say so', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        seerr.everyRequest = [
          askedFor(1, tmdb: 21, status: RequestStatus.failed, created: _day(3)),
          askedFor(
            2,
            tmdb: 22,
            status: RequestStatus.approved,
            availability: Availability.deleted,
            created: _day(2),
          ),
          askedFor(
            3,
            tmdb: 23,
            status: RequestStatus.pending,
            availability: Availability.blocklisted,
            created: _day(1),
          ),
          askedFor(
            4,
            tmdb: 24,
            status: RequestStatus.approved,
            availability: Availability.partial,
            created: _day(4),
          ),
        ];
        seerr.knownTitles
          ..[_ref(24)] = entry(24, 'Half')
          ..[_ref(21)] = entry(21, 'Broke')
          ..[_ref(22)] = entry(22, 'Gone')
          ..[_ref(23)] = entry(23, 'Blocked');
      },
    );

    final dark = ItemStateColors.dark;
    expect(_chip(tester, 'Broke')!.label, 'Failed');
    expect(_chip(tester, 'Broke')!.icon, Icons.error_outline);
    expect(_chip(tester, 'Broke')!.color, dark.of(ItemState.missing).accent);
    expect(_chip(tester, 'Gone')!.label, 'Removed');
    expect(_chip(tester, 'Gone')!.icon, Icons.delete_outline);
    expect(_chip(tester, 'Gone')!.color, isNull);
    expect(_chip(tester, 'Blocked')!.label, 'Blocklisted');
    expect(_chip(tester, 'Blocked')!.icon, Icons.block);
    expect(_chip(tester, 'Blocked')!.color, isNull);
    expect(_chip(tester, 'Half')!.label, 'Partly available');
    expect(_chip(tester, 'Half')!.icon, Icons.incomplete_circle);
    expect(_chip(tester, 'Half')!.color, dark.of(ItemState.partial).accent);
    await home.stop(tester);
  });

  testWidgets('a poster is read out as title, state and place', (tester) async {
    final home = await _open(tester);

    expect(
      find.bySemanticsLabel(
        RegExp(r'^Ready New, Ready, Movie · 2024, 1 of 2$'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Adding Film, Being added, Movie · 2024, 2 of 3$'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Movie, Declined, 3 of 3$')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a title not known yet is a typographic tile with its media '
      'type, and still opens its page', (tester) async {
    final gate = Completer<void>();
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.detailGate = gate;
      },
    );

    expect(_names(tester, _yours), ['Series', 'Movie', 'Movie']);
    expect(
      find.descendant(
        of: _rail(_yours),
        matching: find.byType(ArtworkPlaceholder, skipOffstage: false),
      ),
      findsNWidgets(3),
    );
    await tester.tap(_card('Series'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item title-12'), findsOneWidget);
    gate.complete();
    await home.stop(tester);
  });

  testWidgets('a title the lookup could not read stays a tile and opens its '
      'page', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.detailFails.add(_ref(13));
      },
    );

    expect(_names(tester, _ready), ['Movie', 'Ready Old']);
    await tester.tap(_card('Movie'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item title-13'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a lookup that throws leaves a tile and does not stop the '
      'others', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.detailThrows.add(_ref(13));
      },
    );

    expect(_names(tester, _ready), ['Movie', 'Ready Old']);
    expect(_names(tester, _yours).take(2), ['Waiting Show', 'Adding Film']);
    expect(tester.takeException(), isNull);
    await home.stop(tester);
  });

  testWidgets('the rails show 20 requests at most and only those are looked '
      'up', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = [
          for (var n = 1; n <= 30; n++)
            askedFor(n, tmdb: 100 + n, created: _day(n)),
        ];
        for (var n = 1; n <= 30; n++) {
          seerr.knownTitles[_ref(100 + n)] = entry(100 + n, 'Ask $n');
        }
      },
    );

    expect(tester.widget<PosterRail>(_rail(_yours)).itemCount, 20);
    expect(find.bySemanticsLabel('$_yours, 20 titles'), findsOneWidget);
    expect(_names(tester, _yours).first, 'Ask 30');
    expect(home.seerr.detailAsks, hasLength(20));
    expect(
      home.seerr.detailAsks.map((ref) => ref.tmdbId),
      everyElement(greaterThan(110)),
    );
    await home.stop(tester);
  });

  testWidgets('title lookups run four at a time', (tester) async {
    final gate = Completer<void>();
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = [
          for (var n = 1; n <= 12; n++)
            askedFor(n, tmdb: 100 + n, created: _day(n)),
        ];
        for (var n = 1; n <= 12; n++) {
          seerr.knownTitles[_ref(100 + n)] = entry(100 + n, 'Ask $n');
        }
        seerr.detailGate = gate;
      },
    );

    expect(home.seerr.detailAsks, hasLength(4));
    expect(home.seerr.detailPeak, 4);
    gate.complete();
    await _reread(tester);
    expect(home.seerr.detailAsks, hasLength(12));
    expect(home.seerr.detailPeak, 4);
    expect(tester.widget<PosterRail>(_rail(_yours)).itemCount, 12);
    expect(_names(tester, _yours).take(4), [
      'Ask 12',
      'Ask 11',
      'Ask 10',
      'Ask 9',
    ]);
    await home.stop(tester);
  });

  testWidgets('a refresh reads the requests again, asks again only for the '
      'title it could not read, and keeps the others', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.detailFails.add(_ref(14));
      },
    );
    final lists = home.seerr.listAsks.length;
    final lookups = home.seerr.detailAsks.length;
    expect(_names(tester, _yours), ['Waiting Show', 'Movie', 'Movie']);

    home.seerr.detailFails.clear();
    await _refresh(tester);

    expect(home.seerr.listAsks.length, lists + 1);
    expect(
      home.seerr.detailAsks.skip(lookups),
      unorderedEquals([_ref(14), _ref(15)]),
    );
    expect(_names(tester, _yours), ['Waiting Show', 'Adding Film', 'Movie']);
    await home.stop(tester);
  });

  testWidgets('a refresh shows what changed, a request now ready moves up', (
    tester,
  ) async {
    final home = await _open(tester);
    expect(_names(tester, _ready), ['Ready New', 'Ready Old']);

    home.seerr.everyRequest = [
      for (final request in home.seerr.everyRequest)
        if (request.id == 4)
          askedFor(
            4,
            tmdb: 14,
            status: RequestStatus.approved,
            availability: Availability.available,
            created: _day(4),
          )
        else
          request,
    ];
    await _refresh(tester);

    expect(_names(tester, _ready), ['Adding Film', 'Ready New', 'Ready Old']);
    expect(_names(tester, _yours), ['Waiting Show', 'Movie']);
    await home.stop(tester);
  });

  testWidgets('while the requests are read the heading says Loading, and it '
      'goes when there are none', (tester) async {
    final gate = Completer<void>();
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.listGate = gate;
        seerr.everyRequest = const [];
      },
    );

    expect(find.bySemanticsLabel('Loading $_yours'), findsOneWidget);
    expect(find.text(_yours), findsOneWidget);
    gate.complete();
    await _reread(tester);

    expect(find.bySemanticsLabel('Loading $_yours'), findsNothing);
    expect(find.text(_yours, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a read that fails says so quietly with Retry and leaves the '
      'other rails', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.listFailure = const Unreachable();
      },
    );

    expect(find.text('Could not read $_yours'), findsOneWidget);
    expect(find.text(_ready, skipOffstage: false), findsNothing);
    expect(find.text('Trending'), findsOneWidget);
    expect(find.byType(ReadStamp), findsNothing);
    final asked = home.seerr.listAsks.length;

    home.seerr.listFailure = null;
    await tester.tap(find.bySemanticsLabel('Retry $_yours'));
    await _reread(tester);

    expect(find.text('Could not read $_yours'), findsNothing);
    expect(home.seerr.listAsks.length, asked + 1);
    expect(_names(tester, _ready), ['Ready New', 'Ready Old']);
    await home.stop(tester);
  });

  testWidgets('a read that throws is a failed read, not a crash', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.listThrows = true;
      },
    );

    expect(find.text('Could not read $_yours'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await home.stop(tester);
  });

  testWidgets('a later failed read keeps the posters and stamps when they '
      'were read', (tester) async {
    final home = await _open(tester);
    expect(find.byType(ReadStamp), findsNothing);

    home.seerr.listFailure = const Unreachable();
    await _refresh(tester);

    expect(find.text('Could not read $_yours'), findsNothing);
    expect(_names(tester, _ready), ['Ready New', 'Ready Old']);
    expect(
      find.descendant(
        of: _rail(_ready),
        matching: find.byType(ReadStamp, skipOffstage: false),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _rail(_yours),
        matching: find.byType(ReadStamp, skipOffstage: false),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _rail('Trending'),
        matching: find.byType(ReadStamp, skipOffstage: false),
      ),
      findsNothing,
    );
    await home.stop(tester);
  });

  testWidgets('rails read longer ago than 15 minutes are stamped', (
    tester,
  ) async {
    var clock = _noon;
    final gate = Completer<void>();
    final home = await _open(
      tester,
      clock: () => clock,
      seed: (seerr) {
        _seed(seerr);
        seerr.detailGate = gate;
      },
    );
    expect(find.byType(ReadStamp), findsNothing);

    clock = _noon.add(discoverRailStale + const Duration(minutes: 1));
    gate.complete();
    await _reread(tester);

    expect(
      find.descendant(
        of: _rail(_ready),
        matching: find.byType(ReadStamp, skipOffstage: false),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('rails read within 15 minutes are not stamped', (tester) async {
    var clock = _noon;
    final gate = Completer<void>();
    final home = await _open(
      tester,
      clock: () => clock,
      seed: (seerr) {
        _seed(seerr);
        seerr.detailGate = gate;
      },
    );

    clock = _noon.add(discoverRailStale - const Duration(minutes: 1));
    gate.complete();
    await _reread(tester);

    expect(find.byType(ReadStamp), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a read that finishes after a newer one does not replace it', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.holdLists = true;
      },
    );
    expect(home.seerr.heldLists, hasLength(1));
    _container(tester).read(discoverReloadProvider.notifier).again();
    await tester.pump();
    expect(home.seerr.heldLists, hasLength(2));

    home.seerr.heldLists[1].complete(
      _page([
        askedFor(
          1,
          tmdb: 11,
          status: RequestStatus.approved,
          availability: Availability.available,
          created: _day(1),
        ),
      ]),
    );
    await _reread(tester);
    expect(_names(tester, _ready), ['Ready Old']);

    home.seerr.heldLists[0].complete(
      _page([askedFor(3, tmdb: 13, created: _day(3))]),
    );
    await _reread(tester);

    expect(_names(tester, _ready), ['Ready Old']);
    expect(find.text('Ready New', skipOffstage: false), findsNothing);
    expect(find.text(_yours, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a poster opens its title page and the rails are read again on '
      'return', (tester) async {
    final home = await _open(tester);
    final asked = home.seerr.listAsks.length;

    await tester.tap(_card('Waiting Show'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('item title-12'), findsOneWidget);
    expect(home.seerr.listAsks.length, asked);

    home.seerr.everyRequest = [
      for (final request in home.seerr.everyRequest)
        if (request.id == 2)
          askedFor(
            2,
            tmdb: 12,
            type: _series,
            status: RequestStatus.approved,
            availability: Availability.available,
            created: _day(5),
          )
        else
          request,
    ];
    await _back(tester, home);

    expect(home.seerr.listAsks.length, asked + 1);
    expect(_names(tester, _ready), ['Waiting Show', 'Ready New', 'Ready Old']);
    await home.stop(tester);
  });

  testWidgets('See all opens the whole board from either rail', (tester) async {
    final home = await _open(tester);

    expect(find.bySemanticsLabel('See all $_ready'), findsOneWidget);
    expect(find.bySemanticsLabel('See all $_yours'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('See all $_yours'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item requests-null-null'), findsOneWidget);
    await _back(tester, home);
    await tester.tap(find.bySemanticsLabel('See all $_ready'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('item requests-null-null'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a long press on a request in hand opens the quick sheet, which '
      'says it is requested and opens the page', (tester) async {
    final home = await _open(tester);

    await tester.ensureVisible(_card('Waiting Show'));
    await tester.pump();
    await tester.longPress(_card('Waiting Show'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    final sheet = find.byType(DiscoverQuickSheet);
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.text('Waiting Show')),
      findsWidgets,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('Requested')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: sheet,
        matching: find.widgetWithText(FilledButton, 'Request'),
      ),
      findsNothing,
    );
    await tester.tap(
      find.descendant(of: sheet, matching: find.text('Open page')),
    );
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('item title-12'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a long press on a ready request says Available in the sheet', (
    tester,
  ) async {
    final home = await _open(tester);

    await tester.ensureVisible(_card('Ready New'));
    await tester.pump();
    await tester.longPress(_card('Ready New'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.descendant(
        of: find.byType(DiscoverQuickSheet),
        matching: find.text('Available'),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a long press on a declined request has no sheet that would '
      'call it not requested, and opens the page', (tester) async {
    final home = await _open(tester);

    await tester.ensureVisible(_card('Movie'));
    await tester.pump();
    await tester.longPress(_card('Movie'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(DiscoverQuickSheet), findsNothing);
    expect(find.textContaining('Not requested'), findsNothing);
    expect(find.textContaining('item title-15'), findsOneWidget);
    await home.stop(tester);
  });

  for (final (name, status, availability, sheet) in [
    ('ready', RequestStatus.approved, Availability.available, true),
    ('partly', RequestStatus.approved, Availability.partial, true),
    ('waiting', RequestStatus.pending, Availability.unknown, true),
    ('being added', RequestStatus.approved, Availability.processing, true),
    ('declined', RequestStatus.declined, Availability.unknown, false),
    ('failed', RequestStatus.failed, Availability.unknown, false),
    ('removed', RequestStatus.approved, Availability.deleted, false),
    ('blocklisted', RequestStatus.pending, Availability.blocklisted, false),
    ('without a word', RequestStatus.unknown, Availability.unknown, false),
  ]) {
    testWidgets('a long press on a $name request '
        '${sheet ? 'opens the quick sheet' : 'opens the title page'}', (
      tester,
    ) async {
      final home = await _open(
        tester,
        seed: (seerr) {
          seerr.everyRequest = [
            askedFor(
              1,
              tmdb: 31,
              status: status,
              availability: availability,
              created: _day(1),
            ),
          ];
          seerr.knownTitles[_ref(31)] = entry(31, 'Solo');
        },
      );

      await tester.ensureVisible(_card('Solo'));
      await tester.pump();
      await tester.longPress(_card('Solo'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.byType(DiscoverQuickSheet),
        sheet ? findsOneWidget : findsNothing,
      );
      expect(
        find.textContaining('item title-31'),
        sheet ? findsNothing : findsOneWidget,
      );
      await home.stop(tester);
    });
  }

  testWidgets('the screen reader is offered the same long press as an '
      'action named for what it does', (tester) async {
    final home = await _open(tester);

    List<String?> actions(String title) => tester
        .getSemantics(
          find.descendant(of: _card(title), matching: find.byType(InkWell)),
        )
        .getSemanticsData()
        .customSemanticsActionIds!
        .map((id) => CustomSemanticsAction.getAction(id)!.label)
        .toList();

    expect(actions('Waiting Show'), ['Quick look']);
    expect(actions('Movie'), ['Open title page']);
    await home.stop(tester);
  });

  testWidgets('with artwork off no picture is asked for and no network image '
      'is built', (tester) async {
    final counter = _CountingHttp();
    final previous = HttpOverrides.current;
    HttpOverrides.global = counter;
    addTearDown(() => HttpOverrides.global = previous);
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy, artwork: false);

    expect(_card('Ready New'), findsOneWidget);
    expect(spy.served, isEmpty);
    expect(counter.clients, 0);
    expect(
      find.byWidgetPredicate(_networkImage, skipOffstage: false),
      findsNothing,
    );
    expect(find.byType(Image, skipOffstage: false), findsNothing);
    expect(
      find.descendant(
        of: _card('Ready New'),
        matching: find.byType(ArtworkPlaceholder),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _card('Ready New'), matching: find.text('Ready')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('with artwork on the poster of a looked up title is asked for', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    expect(spy.served, contains(Uri.parse('https://images.invalid/new.jpg')));
    expect(spy.served, contains(Uri.parse('https://images.invalid/old.jpg')));
    await tester.pump(const Duration(seconds: 11));
    await home.stop(tester);
  });

  testWidgets('See all and Retry are 48 dp targets at 320 dp', (tester) async {
    final home = await _open(tester, size: const Size(320, 3200));

    for (final label in ['See all $_ready', 'See all $_yours']) {
      final size = tester.getSize(find.bySemanticsLabel(label));
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
    }
    await home.stop(tester);

    final down = await _open(
      tester,
      size: const Size(320, 3200),
      seed: (seerr) {
        _seed(seerr);
        seerr.listFailure = const Unreachable();
      },
    );
    final retry = tester.getSize(find.bySemanticsLabel('Retry $_yours'));
    expect(retry.height, greaterThanOrEqualTo(48));
    expect(retry.width, greaterThanOrEqualTo(48));
    await down.stop(tester);
  });

  testWidgets('the poster itself is a tap target of at least 48 dp', (
    tester,
  ) async {
    final home = await _open(tester, size: const Size(320, 3200));

    for (final title in ['Ready New', 'Waiting Show', 'Movie']) {
      final size = tester.getSize(_card(title));
      expect(size.height, greaterThanOrEqualTo(48), reason: title);
      expect(size.width, greaterThanOrEqualTo(48), reason: title);
    }
    await home.stop(tester);
  });

  testWidgets('a rail read exactly 15 minutes ago is not yet stamped', (
    tester,
  ) async {
    var clock = _noon;
    final gate = Completer<void>();
    final home = await _open(
      tester,
      clock: () => clock,
      seed: (seerr) {
        _seed(seerr);
        seerr.detailGate = gate;
      },
    );

    clock = _noon.add(discoverRailStale);
    gate.complete();
    await _reread(tester);
    expect(find.byType(ReadStamp), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a failed read is announced as a live region', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.listFailure = const Unreachable();
      },
    );

    expect(
      tester
          .getSemantics(find.text('Could not read $_yours'))
          .getSemanticsData()
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    await home.stop(tester);
  });

  testWidgets('only the titles of the requests shown are looked up', (
    tester,
  ) async {
    final home = await _open(tester);

    expect(home.seerr.detailAsks, hasLength(5));
    expect(home.seerr.detailAsks.toSet(), {
      _ref(11),
      _ref(12, _series),
      _ref(13),
      _ref(14),
      _ref(15),
    });
    await home.stop(tester);
  });

  for (final scale in [2.0, 3.0]) {
    for (final mode in ['light', 'dark', 'true black']) {
      for (final state in ['loading', 'stale']) {
        testWidgets('320 dp at ${scale * 100}% text in $mode, the $state '
            'rail fits and is accessible', (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue =
              mode == 'light' ? Brightness.light : Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final semantics = tester.ensureSemantics();
          final gate = Completer<void>();
          final home = await _open(
            tester,
            size: const Size(320, 640),
            textScale: scale,
            trueBlack: mode == 'true black',
            seed: (seerr) {
              _seed(seerr);
              if (state == 'loading') seerr.listGate = gate;
            },
          );
          if (state == 'stale') {
            await tester.dragUntilVisible(
              find.text(_ready),
              _scrollable(),
              const Offset(0, -200),
            );
            await _reread(tester);
            home.seerr.listFailure = const Unreachable();
            _container(tester).read(discoverReloadProvider.notifier).again();
            await _reread(tester);
          }

          expect(tester.takeException(), isNull);
          await tester.dragUntilVisible(
            find.text(state == 'loading' ? _yours : _ready),
            _scrollable(),
            const Offset(0, -200),
          );
          await _reread(tester);
          if (state == 'loading') {
            expect(find.bySemanticsLabel('Loading $_yours'), findsOneWidget);
          } else {
            expect(find.byType(ReadStamp, skipOffstage: false), findsWidgets);
            expectTextFits(
              find.descendant(
                of: _rail(_ready),
                matching: find.byType(ReadStamp, skipOffstage: false),
              ),
            );
          }
          expectTextFits(find.text(state == 'loading' ? _yours : _ready));
          tester.view.physicalSize = const Size(320, 24000);
          await _reread(tester);
          await expectAccessibleThroughout(
            tester,
            scrollable: _scrollable(),
            bothThemes: mode == 'light',
            pages: 60,
          );
          gate.complete();
          await _reread(tester);
          semantics.dispose();
          await home.stop(tester);
        });
      }
    }
  }

  for (final scale in [1.0, 1.5, 2.0, 3.0]) {
    for (final mode in ['light', 'dark', 'true black']) {
      testWidgets('320 dp at ${scale * 100}% text in $mode fits and is '
          'accessible', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = mode == 'light'
            ? Brightness.light
            : Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final semantics = tester.ensureSemantics();
        final home = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          trueBlack: mode == 'true black',
          seed: (seerr) {
            _seed(seerr);
            seerr.knownTitles[_ref(13)] = entry(
              13,
              'A Very Long Title That Needs Several Lines To Be Said',
              poster: 'new',
            );
          },
        );

        expect(tester.takeException(), isNull);
        await tester.dragUntilVisible(
          find.text(_ready),
          _scrollable(),
          const Offset(0, -200),
        );
        await _reread(tester);
        for (final title in [_ready, _yours]) {
          expectTextFits(find.text(title, skipOffstage: false));
          expectTextFits(
            find.descendant(
              of: _rail(title),
              matching: find.byType(RichText, skipOffstage: false),
            ),
          );
        }
        tester.view.physicalSize = const Size(320, 24000);
        await _reread(tester);
        await expectAccessibleThroughout(
          tester,
          scrollable: _scrollable(),
          bothThemes: mode == 'light',
          pages: 60,
        );
        semantics.dispose();
        await home.stop(tester);
      });

      testWidgets('320 dp at ${scale * 100}% text in $mode fits the failed '
          'read', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = mode == 'light'
            ? Brightness.light
            : Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final home = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          trueBlack: mode == 'true black',
          seed: (seerr) {
            _seed(seerr);
            seerr.listFailure = const Unreachable();
          },
        );

        expect(tester.takeException(), isNull);
        await tester.dragUntilVisible(
          find.text('Could not read $_yours'),
          _scrollable(),
          const Offset(0, -200),
        );
        expectTextFits(find.text('Could not read $_yours'));
        expectTextFits(find.text(_yours));
        await home.stop(tester);
      });
    }
  }
}
