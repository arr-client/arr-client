library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/calendar/today.dart';
import 'package:arr_client/features/discover/discover_rails_data.dart';
import 'package:arr_client/features/home/service_page.dart';
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import '../discover/tab_support.dart';
import 'support.dart' show ArtworkSpy;

final _noon = DateTime(2026, 12, 24, 12);

DateTime _day(int n) => DateTime(2026, 12, n);

const _movie = DiscoveryMediaType.movie;
const _series = DiscoveryMediaType.series;

const _ready = 'Ready to watch';
const _coming = 'Coming to you';
const _waiting = 'Waiting for approval';
const _yours = 'Your requests';
const _pointer =
    'Nothing of yours is waiting, coming or ready. Open Discover to ask for '
    'a film or a show.';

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
  ImageProvider? image;
  if (widget is Image) {
    image = widget.image;
  } else if (widget is FadeInImage) {
    image = widget.image;
  } else if (widget is DecoratedBox) {
    final decoration = widget.decoration;
    if (decoration is BoxDecoration) image = decoration.image?.image;
  }
  while (image is ResizeImage) {
    image = image.imageProvider;
  }
  return image is NetworkImage;
}

void _seed(TabSeerr seerr) {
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
    askedFor(
      7,
      tmdb: 17,
      status: RequestStatus.approved,
      availability: Availability.partial,
      created: _day(6),
    ),
    askedFor(8, tmdb: 18, status: RequestStatus.failed, created: _day(7)),
    askedFor(
      9,
      tmdb: 19,
      status: RequestStatus.approved,
      availability: Availability.deleted,
      created: _day(8),
    ),
    askedFor(
      10,
      tmdb: 20,
      type: _series,
      status: RequestStatus.pending,
      created: _day(2),
    ),
    askedFor(
      21,
      tmdb: 22,
      status: RequestStatus.approved,
      availability: Availability.blocklisted,
      created: _day(8),
    ),
  ];
  seerr.knownTitles
    ..[_ref(22)] = entry(22, 'Blocked Film')
    ..[_ref(11)] = entry(11, 'Ready Old', poster: 'old', year: 2020)
    ..[_ref(12, _series)] = entry(
      12,
      'Waiting Show',
      type: _series,
      poster: 'wait',
    )
    ..[_ref(13)] = entry(13, 'Ready New', poster: 'new')
    ..[_ref(14)] = entry(14, 'Adding Film', poster: 'adding')
    ..[_ref(15)] = entry(15, 'Declined Film')
    ..[_ref(16)] = entry(16, 'Someone Elses')
    ..[_ref(17)] = entry(17, 'Partly Film', poster: 'partly')
    ..[_ref(18)] = entry(18, 'Failed Film')
    ..[_ref(19)] = entry(19, 'Removed Film')
    ..[_ref(20, _series)] = entry(20, 'Older Waiting', type: _series);
  seerr.waiting = const RequestBoard(
    counts: RequestCounts(
      pending: 3,
      processing: 2,
      available: 7,
      declined: 1,
      failed: 2,
    ),
    scope: RequestScope.everyone,
  );
}

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 3200),
  void Function(TabSeerr seerr)? seed,
  bool artwork = true,
  ArtworkSpy? spy,
  bool trueBlack = false,
  double? textScale,
  bool rtl = false,
  DateTime Function()? clock,
}) async {
  final home = await TabHarness.start(tester, size: size, seed: seed ?? _seed);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    now: clock == null ? _noon : null,
    trueBlack: trueBlack,
    textScale: textScale,
    rtl: rtl,
    at: serviceLocation(home.instanceId),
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

Finder _anyRail() => find.byWidgetPredicate(
  (widget) => widget is PosterRail,
  skipOffstage: false,
);

List<String> _names(WidgetTester tester, String title) => [
  for (final card in tester.widgetList<PosterCard>(
    find.descendant(
      of: _rail(title),
      matching: find.byType(PosterCard, skipOffstage: false),
    ),
  ))
    card.title,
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
    .descendant(of: find.byType(ServicePage), matching: find.byType(Scrollable))
    .first;

Future<void> _reread(WidgetTester tester) async {
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 200));
}

Future<void> _refresh(WidgetTester tester) async {
  unawaited(
    tester
        .state<RefreshIndicatorState>(
          find.descendant(
            of: find.byType(ServicePage),
            matching: find.byType(RefreshIndicator),
          ),
        )
        .show(),
  );
  await tester.pump();
  await settle(tester);
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _tapAndWait(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _back(WidgetTester tester, TabHarness home) async {
  home.router.pop();
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

void _brightness(WidgetTester tester, String mode) {
  tester.platformDispatcher.platformBrightnessTestValue = mode == 'light'
      ? Brightness.light
      : Brightness.dark;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

void main() {
  testWidgets('three rails come in the order ready, coming, waiting, each '
      'holding what its state says and nothing else', (tester) async {
    final home = await _open(tester);

    expect(_names(tester, _ready), ['Ready New', 'Ready Old', 'Partly Film']);
    expect(_names(tester, _coming), ['Adding Film']);
    expect(_names(tester, _waiting), ['Waiting Show', 'Older Waiting']);
    expect(_anyRail(), findsNWidgets(3));
    final heights = [
      for (final title in [_ready, _coming, _waiting])
        tester.getTopLeft(find.text(title).first).dy,
    ];
    expect(heights[0], lessThan(heights[1]));
    expect(heights[1], lessThan(heights[2]));
    for (final name in [
      'Declined Film',
      'Failed Film',
      'Removed Film',
      'Blocked Film',
      'Someone Elses',
    ]) {
      expect(find.text(name, skipOffstage: false), findsNothing, reason: name);
    }
    await home.stop(tester);
  });

  testWidgets('only the signed-in person is asked for, and no title of '
      'anyone else is looked up', (tester) async {
    final home = await _open(tester);

    expect(home.seerr.listAsks, isNotEmpty);
    expect(home.seerr.listAsks, everyElement(isTrue));
    expect(home.seerr.detailAsks, isNot(contains(_ref(16))));
    await home.stop(tester);
  });

  testWidgets('the rails sit above the counts, which are all still there', (
    tester,
  ) async {
    final home = await _open(tester);

    final rails = tester.getTopLeft(find.text(_ready)).dy;
    final counts = tester.getTopLeft(find.text('Requests').last).dy;
    expect(rails, lessThan(counts));
    for (final (label, count) in [
      (_waiting, 3),
      ('Approved or processing', 2),
      ('Available', 7),
      ('Declined', 1),
      ('Failed', 2),
    ]) {
      expect(
        find.bySemanticsLabel(RegExp('^$count\\s+$label')),
        findsOneWidget,
        reason: label,
      );
    }
    await home.stop(tester);
  });

  testWidgets('a rail with nothing in it is not shown', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = [
          for (final request in seerr.everyRequest)
            if (request.status == RequestStatus.pending) request,
        ];
      },
    );

    expect(_rail(_waiting), findsOneWidget);
    expect(_rail(_ready), findsNothing);
    expect(_rail(_coming), findsNothing);
    expect(find.text(_ready, skipOffstage: false), findsNothing);
    expect(find.text(_coming, skipOffstage: false), findsNothing);
    expect(find.text(_pointer), findsNothing);
    await home.stop(tester);
  });

  testWidgets('each of the three rails alone is shown alone', (tester) async {
    for (final (keep, title) in [
      (Availability.available, _ready),
      (Availability.processing, _coming),
    ]) {
      final home = await _open(
        tester,
        seed: (seerr) {
          _seed(seerr);
          seerr.everyRequest = [
            for (final request in seerr.everyRequest)
              if (request.availability == keep &&
                  request.status == RequestStatus.approved)
                request,
          ];
        },
      );
      expect(_anyRail(), findsOneWidget, reason: title);
      expect(_rail(title), findsOneWidget, reason: title);
      await home.stop(tester);
    }
  });

  testWidgets('a request half in the library is under Ready to watch with '
      'its own word, behind the whole ones', (tester) async {
    final home = await _open(tester);

    expect(_names(tester, _ready).last, 'Partly Film');
    final chip = _chip(tester, 'Partly Film')!;
    expect(chip.label, 'Partly available');
    expect(chip.icon, Icons.incomplete_circle);
    expect(chip.color, ItemStateColors.dark.of(ItemState.partial).accent);
    await home.stop(tester);
  });

  testWidgets('declined, failed and removed requests are in no rail, and a '
      'person with only those gets the line to Discover', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = [
          for (final request in seerr.everyRequest)
            if (const {5, 8, 9, 21}.contains(request.id)) request,
        ];
      },
    );

    expect(_anyRail(), findsNothing);
    expect(find.text(_pointer), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('a pending request whose title is already available stays '
      'under Waiting for approval', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = [
          askedFor(
            30,
            tmdb: 31,
            status: RequestStatus.pending,
            availability: Availability.available,
            created: _day(3),
          ),
        ];
        seerr.knownTitles[_ref(31)] = entry(31, 'Pending Though Here');
      },
    );

    expect(_names(tester, _waiting), ['Pending Though Here']);
    expect(_rail(_ready), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a person with no requests sees the one line to Discover, no '
      'rail and no skeleton', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.everyRequest = const [];
      },
    );

    expect(find.text(_pointer), findsOneWidget);
    expect(_anyRail(), findsNothing);
    expect(find.bySemanticsLabel('Loading $_yours'), findsNothing);
    expect(find.textContaining('Could not read'), findsNothing);
    expect(find.text(_ready, skipOffstage: false), findsNothing);
    expect(find.text(_coming, skipOffstage: false), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a poster says its state in a word and an icon, and the word '
      'is in what a screen reader hears', (tester) async {
    final home = await _open(tester);

    final dark = ItemStateColors.dark;
    final ready = _chip(tester, 'Ready New')!;
    expect(ready.label, 'Ready');
    expect(ready.icon, Icons.check_circle);
    expect(ready.color, dark.of(ItemState.downloaded).accent);
    final waiting = _chip(tester, 'Waiting Show')!;
    expect(waiting.label, _waiting);
    expect(waiting.icon, Icons.schedule);
    final adding = _chip(tester, 'Adding Film')!;
    expect(adding.label, 'Being added');
    expect(adding.icon, Icons.downloading);
    for (final chip in [waiting, adding]) {
      expect(chip.color, isNot(dark.of(ItemState.missing).accent));
    }
    for (final label in [
      RegExp(r'^Ready New, Ready, Movie · 2024, 1 of 3$'),
      RegExp(r'^Adding Film, Being added, Movie · 2024, 1 of 1$'),
      RegExp(r'^Waiting Show, Waiting for approval, Series · 2024, 1 of 2$'),
      RegExp(r'^Partly Film, Partly available, Movie · 2024, 3 of 3$'),
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: '$label');
    }
    await home.stop(tester);
  });

  testWidgets('a rail heading is a heading to a screen reader and says how '
      'many posters it holds', (tester) async {
    final home = await _open(tester);

    for (final (title, count) in [(_ready, 3), (_coming, 1), (_waiting, 2)]) {
      expect(
        find.bySemanticsLabel('$title, $count title${count == 1 ? '' : 's'}'),
        findsOneWidget,
        reason: title,
      );
    }
    expect(
      tester
          .getSemantics(find.text(_coming))
          .getSemanticsData()
          .flagsCollection
          .isHeader,
      isTrue,
    );
    await home.stop(tester);
  });

  testWidgets('a poster opens its title page', (tester) async {
    final home = await _open(tester);

    await _tapAndWait(tester, _card('Adding Film'));

    expect(find.textContaining('item title-14'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('each poster opens its own title', (tester) async {
    for (final (name, route) in [
      ('Ready New', 'title-13'),
      ('Partly Film', 'title-17'),
      ('Waiting Show', 'title-12'),
    ]) {
      final home = await _open(tester);
      await _tapAndWait(tester, _card(name));
      expect(find.textContaining('item $route'), findsOneWidget, reason: name);
      await home.stop(tester);
    }
  });

  testWidgets('coming back from a title reads the requests again', (
    tester,
  ) async {
    final home = await _open(tester);
    final asked = home.seerr.listAsks.length;

    await _tapAndWait(tester, _card('Waiting Show'));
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
    expect(_names(tester, _ready), contains('Waiting Show'));
    expect(_names(tester, _waiting), ['Older Waiting']);
    await home.stop(tester);
  });

  for (final (title, state) in [
    (_ready, 'available'),
    (_coming, 'processing'),
    (_waiting, 'pending'),
  ]) {
    testWidgets('See all of $title opens the requests of that state, '
        'filtered the same way', (tester) async {
      final home = await _open(tester);

      await _tapAndWait(tester, find.bySemanticsLabel('See all $title'));

      expect(
        find.textContaining('item requests-$state-null-own'),
        findsOneWidget,
      );
      await home.stop(tester);
    });
  }

  testWidgets('a long press on a waiting request opens the quick sheet, '
      'which opens the page', (tester) async {
    final home = await _open(tester);

    await tester.ensureVisible(_card('Waiting Show'));
    await tester.pump();
    await tester.longPress(_card('Waiting Show'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    final sheet = find.text('Open page');
    expect(sheet, findsOneWidget);
    await tester.tap(sheet);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('item title-12'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the screen reader is offered the long press as an action', (
    tester,
  ) async {
    final home = await _open(tester);

    final actions = tester
        .getSemantics(
          find.descendant(
            of: _card('Waiting Show'),
            matching: find.byType(InkWell),
          ),
        )
        .getSemanticsData()
        .customSemanticsActionIds!
        .map((id) => CustomSemanticsAction.getAction(id)!.label)
        .toList();
    expect(actions, ['Quick look']);
    await home.stop(tester);
  });

  testWidgets('while the requests are read the page shows the poster '
      'skeleton, and it goes when they are in', (tester) async {
    final gate = Completer<void>();
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.listGate = gate;
      },
    );

    expect(find.bySemanticsLabel('Loading $_yours'), findsOneWidget);
    expect(_anyRail(), findsNothing);
    expect(find.text(_pointer), findsNothing);
    gate.complete();
    await _reread(tester);

    expect(find.bySemanticsLabel('Loading $_yours'), findsNothing);
    expect(_anyRail(), findsNWidgets(3));
    await home.stop(tester);
  });

  testWidgets('a read that fails says so quietly with Retry, leaves the '
      'counts, and Retry brings the rails', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.listFailure = const Unreachable();
      },
    );

    expect(find.text('Could not read $_yours'), findsOneWidget);
    expect(_anyRail(), findsNothing);
    expect(find.text(_pointer), findsNothing);
    expect(find.byType(ReadStamp), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^7\s+Available')), findsOneWidget);
    final asked = home.seerr.listAsks.length;

    home.seerr.listFailure = null;
    await tester.tap(find.bySemanticsLabel('Retry $_yours'));
    await _reread(tester);

    expect(find.text('Could not read $_yours'), findsNothing);
    expect(home.seerr.listAsks.length, asked + 1);
    expect(_names(tester, _coming), ['Adding Film']);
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

  testWidgets('a later failed read keeps the posters and stamps each rail '
      'with when it was read', (tester) async {
    final home = await _open(tester);
    expect(find.byType(ReadStamp), findsNothing);

    home.seerr.listFailure = const Unreachable();
    await _refresh(tester);

    expect(find.text('Could not read $_yours'), findsNothing);
    expect(_names(tester, _coming), ['Adding Film']);
    for (final title in [_ready, _coming, _waiting]) {
      expect(
        find.descendant(
          of: _rail(title),
          matching: find.byType(ReadStamp, skipOffstage: false),
        ),
        findsOneWidget,
        reason: title,
      );
    }
    await home.stop(tester);
  });

  for (final (extra, stamped) in [
    (Duration.zero, false),
    (const Duration(seconds: 1), true),
  ]) {
    testWidgets('rails read 15 minutes and ${extra.inSeconds} seconds ago '
        '${stamped ? 'are' : 'are not'} stamped', (tester) async {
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

      clock = _noon.add(discoverRailStale + extra);
      gate.complete();
      await _reread(tester);

      expect(
        find.byType(ReadStamp, skipOffstage: false),
        stamped ? findsWidgets : findsNothing,
      );
      await home.stop(tester);
    });
  }

  testWidgets('pulling the page down reads the requests again', (tester) async {
    final home = await _open(tester);
    final asked = home.seerr.listAsks.length;

    home.seerr.everyRequest = [
      ...home.seerr.everyRequest,
      askedFor(
        11,
        tmdb: 21,
        status: RequestStatus.approved,
        availability: Availability.processing,
        created: _day(10),
      ),
    ];
    home.seerr.knownTitles[_ref(21)] = entry(21, 'Newest Coming');
    await _refresh(tester);

    expect(home.seerr.listAsks.length, asked + 1);
    expect(_names(tester, _coming), ['Newest Coming', 'Adding Film']);
    await home.stop(tester);
  });

  testWidgets('the rails show 20 requests at most, newest first, and only '
      'those are looked up', (tester) async {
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

    expect(tester.widget<PosterRail>(_rail(_waiting)).itemCount, 20);
    expect(_names(tester, _waiting).first, 'Ask 30');
    expect(home.seerr.detailAsks, hasLength(20));
    await home.stop(tester);
  });

  testWidgets('with artwork off no picture is asked for and no network '
      'image is built', (tester) async {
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

  testWidgets('with artwork on the poster of each request is asked for', (
    tester,
  ) async {
    final spy = ArtworkSpy();
    final home = await _open(tester, spy: spy);

    for (final name in ['new', 'old', 'adding', 'wait', 'partly']) {
      expect(
        spy.served,
        contains(Uri.parse('https://images.invalid/$name.jpg')),
        reason: name,
      );
    }
    await tester.pump(const Duration(seconds: 11));
    await home.stop(tester);
  });

  testWidgets('See all and the posters are 48 dp targets at 320 dp', (
    tester,
  ) async {
    final home = await _open(tester, size: const Size(320, 3200));

    for (final title in [_ready, _coming, _waiting]) {
      final size = tester.getSize(find.bySemanticsLabel('See all $title'));
      expect(size.height, greaterThanOrEqualTo(48), reason: title);
      expect(size.width, greaterThanOrEqualTo(48), reason: title);
    }
    for (final name in ['Ready New', 'Adding Film', 'Waiting Show']) {
      final size = tester.getSize(_card(name));
      expect(size.height, greaterThanOrEqualTo(48), reason: name);
      expect(size.width, greaterThanOrEqualTo(48), reason: name);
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
        final home = await _open(tester, size: Size(width, 3200), rtl: rtl);

        final view = tester.getRect(_scrollable());
        final heading = tester.getRect(find.text(_ready));
        final card = tester.getRect(_card('Ready New'));
        if (rtl) {
          expect(view.right - heading.right, margin);
          expect(view.right - card.right, margin);
        } else {
          expect(heading.left - view.left, margin);
          expect(card.left - view.left, margin);
        }
        await home.stop(tester);
      });
    }
  }

  testWidgets('the text scale in these tests is really applied', (
    tester,
  ) async {
    final home = await _open(tester, size: const Size(320, 3200));
    final plain = tester.getSize(find.text(_ready)).height;
    expect(
      MediaQuery.textScalerOf(tester.element(find.text(_ready))).scale(10),
      10,
    );
    await home.stop(tester);

    final large = await _open(
      tester,
      size: const Size(320, 3200),
      textScale: 3,
    );
    expect(
      MediaQuery.textScalerOf(tester.element(find.text(_ready))).scale(10),
      30,
    );
    expect(
      tester.getSize(find.text(_ready)).height,
      greaterThanOrEqualTo(plain * 2.5),
    );
    await large.stop(tester);
  });

  for (final mode in ['light', 'dark', 'true black']) {
    testWidgets('320 dp from 100% to 300% text fits and is not cut, $mode', (
      tester,
    ) async {
      _brightness(tester, mode);
      var last = 0.0;
      for (var scale = 1.0; scale <= 3.0; scale += 0.25) {
        final home = await _open(
          tester,
          size: const Size(320, 3600),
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
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull, reason: '$scale');
        expect(
          MediaQuery.textScalerOf(tester.element(find.text(_ready))).scale(10),
          10 * scale,
        );
        for (final title in [_ready, _coming, _waiting]) {
          final heading = find
              .descendant(
                of: _rail(title),
                matching: find.text(title, skipOffstage: false),
              )
              .first;
          expect(heading, findsOneWidget);
          expectTextFits(heading);
          final paragraph =
              heading.evaluate().single.renderObject! as RenderParagraph;
          expect(
            paragraph.didExceedMaxLines,
            isFalse,
            reason: '$scale $title ${paragraph.size} ${paragraph.maxLines}',
          );
        }
        final height = tester.getSize(find.text(_ready)).height;
        if (scale == 1.0) last = height;
        expect(
          height,
          greaterThanOrEqualTo(last * scale * 0.95),
          reason: '$scale',
        );
        expect(
          find.bySemanticsLabel(
            RegExp(r'^A Very Long Title That Needs Several Lines To Be Said, '),
          ),
          findsOneWidget,
          reason: '$scale',
        );
        for (final (name, word) in [
          ('Adding Film', 'Being added'),
          ('Waiting Show', _waiting),
        ]) {
          final chip = find.descendant(
            of: _card(name),
            matching: find.text(word),
          );
          expect(chip, findsOneWidget, reason: '$scale $name');
          expectTextFits(chip);
        }
        await home.stop(tester);
      }
      expect(last, greaterThan(0));
    });

    testWidgets('320 dp at 200% and 300% text is accessible, $mode', (
      tester,
    ) async {
      _brightness(tester, mode);
      for (final scale in [2.0, 3.0]) {
        final semantics = tester.ensureSemantics();
        final home = await _open(
          tester,
          size: const Size(320, 24000),
          textScale: scale,
          trueBlack: mode == 'true black',
        );
        await _reread(tester);
        await expectAccessibleThroughout(
          tester,
          scrollable: _scrollable(),
          bothThemes: mode == 'light',
          pages: 60,
        );
        semantics.dispose();
        await home.stop(tester);
      }
    });

    testWidgets('320 dp at 300% text, $mode: the loading and failed states '
        'fit', (tester) async {
      _brightness(tester, mode);
      final gate = Completer<void>();
      final loading = await _open(
        tester,
        size: const Size(320, 3200),
        textScale: 3,
        trueBlack: mode == 'true black',
        seed: (seerr) {
          _seed(seerr);
          seerr.listGate = gate;
        },
      );
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('Loading $_yours'), findsOneWidget);
      expectTextFits(find.text(_yours));
      gate.complete();
      await _reread(tester);
      await loading.stop(tester);

      final failed = await _open(
        tester,
        size: const Size(320, 3200),
        textScale: 3,
        trueBlack: mode == 'true black',
        seed: (seerr) {
          _seed(seerr);
          seerr.listFailure = const Unreachable();
        },
      );
      expect(tester.takeException(), isNull);
      expectTextFits(find.text('Could not read $_yours'));
      await failed.stop(tester);

      final empty = await _open(
        tester,
        size: const Size(320, 3200),
        textScale: 3,
        trueBlack: mode == 'true black',
        seed: (seerr) {
          _seed(seerr);
          seerr.everyRequest = const [];
        },
      );
      expect(tester.takeException(), isNull);
      expectTextFits(find.text(_pointer));
      await empty.stop(tester);
    });
  }
}
