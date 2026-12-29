import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

typedef _Map = Map<String, Object?>;

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

_Map _object(Object? value) => value! as _Map;

List<_Map> _maps(Object? value) => [
  for (final entry in value! as List<Object?>) _object(entry),
];

final _recorded = recorded('person_credits');

_Map get _movieBase => _maps(_recorded['cast']).firstWhere(
  (entry) => entry['mediaType'] == 'movie' && entry['posterPath'] != null,
);

_Map get _showBase =>
    _maps(_recorded['cast']).firstWhere((entry) => entry['mediaType'] == 'tv');

_Map _media(int status) => {
  ..._object(
    _maps(_recorded['crew'])
        .firstWhere((entry) => entry['mediaInfo'] != null)['mediaInfo'],
  ),
  'status': status,
};

_Map _movie(
  int id,
  String title, {
  String? date = '2012-05-01',
  bool poster = true,
  String? role,
  bool crew = false,
  int? status,
}) => {
  ..._movieBase,
  'id': id,
  'title': title,
  'releaseDate': date,
  'posterPath': poster ? '/poster$id.jpg' : null,
  'character': crew ? null : role,
  'job': crew ? role : null,
  'mediaInfo': status == null ? null : _media(status),
};

_Map _show(
  int id,
  String title, {
  String date = '2014-03-01',
  String? role,
  int? status,
}) => {
  ..._showBase,
  'id': id,
  'name': title,
  'firstAirDate': date,
  'character': role,
  'mediaInfo': status == null ? null : _media(status),
};

Answer _credits(List<_Map> cast, [List<_Map> crew = const []]) =>
    json({'id': 525, 'cast': cast, 'crew': crew});

HeldServer _server(Answer credits, {Answer? me}) => HeldServer()
  ..set('GET api/v1/auth/me', me ?? ok(fixture('auth_me_admin')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
  ..set('GET api/v1/movie/155', ok(fixture('movie_credits')))
  ..set('GET api/v1/person/525', ok(fixture('person')))
  ..set('GET api/v1/person/525/combined_credits', credits);

Future<GoRouter> _open(
  WidgetTester tester,
  FakeSeerr server, {
  Size size = const Size(1600, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
  ArtworkLoader? artwork,
}) => openSeerr(
  tester,
  server,
  at: 'seerr/people/525',
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
  artwork: artwork ?? RecordingArtwork(on: true),
);

Finder _cards() => find.byType(PosterCard);

Finder _card(String title) => find.byWidgetPredicate(
  (widget) => widget is PosterCard && widget.title == title,
);

PosterCard _cardOf(WidgetTester tester, String title) =>
    tester.widget<PosterCard>(_card(title));

List<String> _titles(WidgetTester tester) => [
  for (final card in tester.widgetList<PosterCard>(_cards())) card.title,
];

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  for (var step = 0; finder.hitTestable().evaluate().isEmpty; step++) {
    expect(step, lessThan(200));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pump();
  }
  await tester.ensureVisible(finder);
  await settle(tester);
}

Future<void> _toTop(WidgetTester tester) async {
  await tester.drag(find.byType(CustomScrollView), const Offset(0, 100000));
  await settle(tester);
}

Finder _chip(String label) => find.widgetWithText(ChoiceChip, label);

String _where(GoRouter router) =>
    router.routerDelegate.currentConfiguration.last.matchedLocation;

Future<void> _longPress(WidgetTester tester, String title) async {
  await tester.longPress(_card(title));
  await settle(tester);
}

Finder _inSheet(Finder finder) =>
    find.descendant(of: find.byType(BottomSheet), matching: finder);

Finder get _sheetRequest =>
    _inSheet(find.widgetWithText(FilledButton, 'Request'));

Finder get _sheetOpen =>
    _inSheet(find.widgetWithText(OutlinedButton, 'Open page'));

List<_Map> _many(int count, {String prefix = 'Film', bool crew = false}) => [
  for (var i = 1; i <= count; i++)
    _movie(
      1000 + i,
      '$prefix ${i.toString().padLeft(3, '0')}',
      date: DateTime.utc(
        2024,
        12,
        28,
      ).subtract(Duration(days: i * 9)).toIso8601String().substring(0, 10),
      role: 'Role $i',
      crew: crew,
    ),
];

void main() {
  group('the posters of a person', () {
    testWidgets('show the acting and the crew work as two poster rails', (
      tester,
    ) async {
      final server = _server(
        _credits(
          [_movie(1, 'Alpha', role: 'Lead'), _show(2, 'Bravo', role: 'Guest')],
          [_movie(3, 'Charlie', role: 'Director', crew: true)],
        ),
      );
      await _open(tester, server);

      expect(find.byType(PosterRail), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(PosterRail).first,
          matching: find.text('Acting'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PosterRail).last,
          matching: find.text('Behind the camera'),
        ),
        findsOneWidget,
      );
      expect(_titles(tester), ['Bravo', 'Alpha', 'Charlie']);
      final headings = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.header == true &&
            widget.child is Text &&
            ((widget.child! as Text).data == 'Acting' ||
                (widget.child! as Text).data == 'Behind the camera'),
      );
      expect(headings, findsNWidgets(2));
    });

    testWidgets('order the credits newest first and the undated ones last', (
      tester,
    ) async {
      final server = _server(
        _credits([
          _movie(1, 'Undated', date: null),
          _movie(2, 'Older', date: '2001-02-03'),
          _movie(3, 'Newest', date: '2019-11-30'),
          _show(4, 'Middle show', date: '2010-06-01'),
          _movie(5, 'Also undated', date: null),
          _movie(6, 'Same year later', date: '2010-09-01'),
        ]),
      );
      await _open(tester, server);

      expect(_titles(tester), [
        'Newest',
        'Same year later',
        'Middle show',
        'Older',
        'Undated',
        'Also undated',
      ]);
    });

    testWidgets('say the year and the role under each poster, and no date', (
      tester,
    ) async {
      final server = _server(
        _credits([
          _movie(1, 'Alpha', date: '2012-05-01', role: 'Lead role'),
          _show(2, 'Bravo', date: '2014-03-01', role: 'Guest'),
          _movie(3, 'Charlie', date: '2008-01-01'),
          _movie(4, 'Delta', date: null, role: 'Cameo'),
          _movie(5, 'Echo', date: null),
        ]),
      );
      await _open(tester, server);

      expect(_cardOf(tester, 'Alpha').reason, '2012 · Lead role');
      expect(_cardOf(tester, 'Bravo').reason, '2014 · Guest');
      expect(_cardOf(tester, 'Charlie').reason, '2008');
      expect(_cardOf(tester, 'Delta').reason, 'No release date · Cameo');
      expect(_cardOf(tester, 'Echo').reason, 'No release date');
    });

    testWidgets('read title, year, role and state as one label', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final server = _server(
        _credits([
          _movie(1, 'Alpha', date: '2012-05-01', role: 'Lead', status: 5),
        ]),
      );
      await _open(tester, server);

      final label = tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Alpha')))
          .label;
      expect(label, contains('Alpha'));
      expect(label, contains('Available'));
      expect(label, contains('2012 · Lead'));
      expect(label, contains('1 of 1'));
      semantics.dispose();
    });

    testWidgets(
      'wear the state with an icon and a word, and none when unknown',
      (tester) async {
        final server = _server(
          _credits([
            _movie(1, 'Held', status: 5),
            _movie(2, 'Partly', status: 4),
            _movie(3, 'Asked', status: 2),
            _movie(4, 'Blocked', status: 6),
            _movie(5, 'Nothing'),
          ]),
        );
        await _open(tester, server);

        final held = _cardOf(tester, 'Held').chip!;
        expect((held.label, held.icon), ('Available', Icons.check_circle));
        final partly = _cardOf(tester, 'Partly').chip!;
        expect(
          (partly.label, partly.icon),
          ('Partly available', Icons.incomplete_circle),
        );
        final asked = _cardOf(tester, 'Asked').chip!;
        expect(
          (asked.label, asked.icon),
          ('Waiting for approval', Icons.schedule),
        );
        final blocked = _cardOf(tester, 'Blocked').chip!;
        expect((blocked.label, blocked.icon), ('Blocklisted', Icons.block));
        expect(_cardOf(tester, 'Nothing').chip, isNull);
        expect(find.text('In library'), findsNothing);
      },
    );

    testWidgets('say 4K when only the 4K version has a state', (tester) async {
      final only4k = {
        ..._movie(1, 'Fourk'),
        'mediaInfo': {..._media(1), 'status4k': 5},
      };
      final partly4k = {
        ..._movie(3, 'Fourk partly'),
        'mediaInfo': {..._media(1), 'status4k': 4},
      };
      await _open(
        tester,
        _server(_credits([only4k, partly4k, _movie(2, 'Plain')])),
      );

      final chip = _cardOf(tester, 'Fourk').chip!;
      expect((chip.label, chip.icon), ('4K: Available', Icons.check_circle));
      expect(_cardOf(tester, 'Plain').chip, isNull);
      await tapOn(tester, _chip('Not in library 1'));
      expect(_titles(tester), ['Plain']);
    });

    testWidgets(
      'show a credit without a poster as the placeholder with its title',
      (tester) async {
        final server = _server(
          _credits([_movie(1, 'Plain', poster: false), _movie(2, 'Pictured')]),
        );
        await _open(tester, server);

        expect(
          find.descendant(of: _card('Plain'), matching: find.byType(Image)),
          findsNothing,
        );
        expect(
          find.descendant(of: _card('Plain'), matching: find.text('Plain')),
          findsWidgets,
        );
        expect(
          find.descendant(of: _card('Pictured'), matching: find.byType(Image)),
          findsOneWidget,
        );
      },
    );

    testWidgets('open the title page of the poster', (tester) async {
      final server = _server(_credits([_movie(155, 'Alpha')]));
      final router = await _open(tester, server);

      await tapOn(tester, _card('Alpha'));

      expect(_where(router), '/instances/i1/seerr/titles/movie/155');
      expect(server.reads('person/525/combined_credits'), hasLength(1));
      router.pop();
      await settle(tester);
      expect(server.reads('person/525/combined_credits'), hasLength(2));
    });

    testWidgets('open the series page for a series poster', (tester) async {
      final server = _server(_credits([_show(1396, 'Bravo')]))
        ..set('GET api/v1/tv/1396', ok(fixture('tv_credits')));
      final router = await _open(tester, server);

      await tapOn(tester, _card('Bravo'));

      expect(_where(router), '/instances/i1/seerr/titles/series/1396');
    });
  });

  group('a poster of a person as a Hero', () {
    Finder heroIn(Finder card) => find.descendant(
      of: card,
      matching: find.byType(Hero, skipOffstage: false),
      skipOffstage: false,
    );

    Finder cards(String title) => find.byWidgetPredicate(
      (widget) => widget is PosterCard && widget.title == title,
      skipOffstage: false,
    );

    Future<void> flight(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    HeldServer twice() => _server(
      _credits(
        [_movie(155, 'Alpha', role: 'Lead')],
        [_movie(155, 'Alpha', role: 'Writer', crew: true)],
      ),
    );

    testWidgets('is a plain poster until it is tapped', (tester) async {
      await _open(tester, twice());

      expect(find.byType(Hero), findsNothing);
    });

    testWidgets('carries the tag of the title header when tapped', (
      tester,
    ) async {
      await _open(tester, twice());

      await tester.tap(cards('Alpha').first);
      await flight(tester);

      expect(heroIn(cards('Alpha').first), findsOneWidget);
      expect(tester.widget<Hero>(heroIn(cards('Alpha').first)).tag, (
        'title-poster',
        DiscoveryMediaType.movie,
        155,
      ));
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    testWidgets('the same title in cast and crew shares no tag', (
      tester,
    ) async {
      await _open(tester, twice());
      expect(cards('Alpha'), findsNWidgets(2));

      await tester.tap(cards('Alpha').first);
      await flight(tester);

      expect(heroIn(cards('Alpha').first), findsOneWidget);
      expect(heroIn(cards('Alpha').last), findsNothing);
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    testWidgets('a long press opens the sheet and leaves the poster plain', (
      tester,
    ) async {
      await _open(tester, twice());

      await tester.longPress(cards('Alpha').first);
      await settle(tester);

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.byType(Hero), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('is not a Hero with Remove animations on', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _open(tester, twice());

      await tester.tap(cards('Alpha').first);
      await flight(tester);

      expect(heroIn(cards('Alpha').first), findsNothing);
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    testWidgets('is not a Hero with artwork off', (tester) async {
      await _open(tester, twice(), artwork: RecordingArtwork(on: false));

      await tester.tap(cards('Alpha').first);
      await flight(tester);

      expect(heroIn(cards('Alpha').first), findsNothing);
      expect(tester.takeException(), isNull);
      await settle(tester);
    });

    for (final scale in [1.0, 3.0]) {
      testWidgets('flies without an error at text $scale', (tester) async {
        await _open(
          tester,
          twice(),
          size: const Size(400, 3000),
          textScale: scale,
        );

        await tester.tap(cards('Alpha').first);
        await flight(tester);

        expect(heroIn(cards('Alpha').first), findsOneWidget);
        expect(tester.takeException(), isNull);
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('the filter of a person', () {
    _Map seed(int id, String title, {int? status, bool show = false}) => show
        ? _show(id, title, status: status)
        : _movie(id, title, status: status);

    HeldServer server() => _server(
      _credits(
        [
          seed(1, 'Held movie', status: 5),
          seed(2, 'Partly movie', status: 4),
          seed(3, 'Asked movie', status: 2),
          seed(4, 'Plain movie'),
          seed(5, 'Held show', status: 5, show: true),
          seed(6, 'Plain show', show: true),
        ],
        [_movie(7, 'Crew movie', crew: true, role: 'Writer')],
      ),
    );

    testWidgets('counts every choice and starts at All', (tester) async {
      await _open(tester, server());

      expect(_chip('All 7'), findsOneWidget);
      expect(_chip('Not in library 4'), findsOneWidget);
      expect(_chip('Movies 5'), findsOneWidget);
      expect(_chip('Series 2'), findsOneWidget);
      expect(tester.widget<ChoiceChip>(_chip('All 7')).selected, isTrue);
      expect(tester.widget<ChoiceChip>(_chip('Movies 5')).selected, isFalse);
      expect(_cards(), findsNWidgets(7));
    });

    testWidgets(
      'Not in library keeps what is not available or partly available',
      (tester) async {
        await _open(tester, server());

        await tapOn(tester, _chip('Not in library 4'));

        expect(_titles(tester)..sort(), [
          'Asked movie',
          'Crew movie',
          'Plain movie',
          'Plain show',
        ]);
      },
    );

    testWidgets('Movies keeps the movies of both rails', (tester) async {
      await _open(tester, server());

      await tapOn(tester, _chip('Movies 5'));

      expect(_titles(tester)..sort(), [
        'Asked movie',
        'Crew movie',
        'Held movie',
        'Partly movie',
        'Plain movie',
      ]);
      expect(tester.widget<ChoiceChip>(_chip('Movies 5')).selected, isTrue);
      expect(tester.widget<ChoiceChip>(_chip('All 7')).selected, isFalse);
    });

    testWidgets('Series keeps the series and drops the empty rail', (
      tester,
    ) async {
      await _open(tester, server());

      await tapOn(tester, _chip('Series 2'));

      expect(_titles(tester)..sort(), ['Held show', 'Plain show']);
      expect(find.text('Behind the camera'), findsNothing);
      expect(find.text('Acting'), findsOneWidget);
    });

    testWidgets('All brings everything back', (tester) async {
      await _open(tester, server());
      await tapOn(tester, _chip('Series 2'));

      await tapOn(tester, _chip('All 7'));

      expect(_cards(), findsNWidgets(7));
    });

    testWidgets('a filter that leaves nothing says so and offers all credits', (
      tester,
    ) async {
      final only = _server(_credits([_movie(1, 'Held movie', status: 5)]));
      await _open(tester, only);

      await tapOn(tester, _chip('Not in library 0'));

      expect(find.text('No credit matches this filter.'), findsOneWidget);
      expect(_cards(), findsNothing);
      expect(
        tester
            .getSize(find.widgetWithText(TextButton, 'Show all credits'))
            .height,
        greaterThanOrEqualTo(48),
      );
      await tapOn(tester, find.text('Show all credits'));
      expect(_cards(), findsOneWidget);
      expect(find.text('No credit matches this filter.'), findsNothing);
    });

    testWidgets('the filter is not offered without credits', (tester) async {
      await _open(tester, _server(_credits([])));

      expect(find.byType(ChoiceChip), findsNothing);
      expect(
        find.text('The server lists no titles for this person.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'a partly available title is in the library, a waiting one is not',
      (tester) async {
        await _open(
          tester,
          _server(
            _credits([
              _movie(1, 'Partly', status: 4),
              _movie(2, 'Waiting', status: 2),
            ]),
          ),
        );

        await tapOn(tester, _chip('Not in library 1'));

        expect(_titles(tester), ['Waiting']);
      },
    );
  });

  group('a long list of credits', () {
    testWidgets('is capped on the rail, says so, and builds only what shows', (
      tester,
    ) async {
      await _open(
        tester,
        _server(_credits(_many(120))),
        size: const Size(400, 3000),
      );

      expect(find.text('Showing 20 of 120'), findsOneWidget);
      expect(_cards().evaluate().length, lessThan(12));
      expect(find.text('See all'), findsOneWidget);
      await tester.drag(find.byType(PosterRail), const Offset(-30000, 0));
      await settle(tester);
      expect(_card('Film 020'), findsOneWidget);
      expect(_card('Film 021'), findsNothing);
    });

    testWidgets('a list at the cap has no See all and no note', (tester) async {
      await _open(tester, _server(_credits(_many(20))));

      expect(find.text('See all'), findsNothing);
      expect(find.textContaining('Showing'), findsNothing);
    });

    testWidgets('See all opens a lazy grid of every credit, and folds back', (
      tester,
    ) async {
      await _open(
        tester,
        _server(_credits(_many(120))),
        size: const Size(400, 900),
      );

      await tapOn(tester, find.text('See all'));

      expect(find.text('Show fewer'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Show fewer')).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.header == true &&
              widget.child is Text &&
              (widget.child! as Text).data == 'Acting',
        ),
        findsOneWidget,
      );
      expect(find.byType(PosterRail), findsNothing);
      expect(find.byType(SliverGrid), findsOneWidget);
      expect(_cards().evaluate().length, lessThan(30));
      expect(_card('Film 001'), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -60000));
      await settle(tester);
      expect(_card('Film 120'), findsOneWidget);
      expect(_card('Film 001'), findsNothing);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 60000));
      await settle(tester);

      await tapOn(tester, find.text('Show fewer'));

      expect(find.byType(PosterRail), findsOneWidget);
      expect(find.text('Showing 20 of 120'), findsOneWidget);
    });

    testWidgets('each rail is capped and opened on its own', (tester) async {
      await _open(
        tester,
        _server(_credits(_many(30), _many(30, prefix: 'Crew', crew: true))),
        size: const Size(400, 3000),
      );

      expect(find.text('Showing 20 of 30'), findsNWidgets(2));
      await tapOn(tester, find.text('See all').first);

      expect(find.text('Show fewer'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Showing 20 of 30'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(PosterRail), findsOneWidget);
      expect(find.text('Showing 20 of 30'), findsOneWidget);
    });

    testWidgets('the filter counts every credit, not the capped rail', (
      tester,
    ) async {
      await _open(tester, _server(_credits(_many(120))));

      expect(_chip('All 120'), findsOneWidget);
      await tapOn(tester, _chip('Movies 120'));
      expect(find.text('Showing 20 of 120'), findsOneWidget);
    });
  });

  group('a person whose credits could not be read', () {
    testWidgets('keeps the person and retries, then shows the posters', (
      tester,
    ) async {
      final server = _server(answered(500, '{"message":"x"}'));
      await _open(tester, server);

      expect(find.text('Retry'), findsOneWidget);
      expect(
        find.text('The server lists no titles for this person.'),
        findsNothing,
      );
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Retry')).height,
        greaterThanOrEqualTo(48),
      );
      expect(find.byType(ChoiceChip), findsNothing);
      expect(_cards(), findsNothing);
      server.set(
        'GET api/v1/person/525/combined_credits',
        _credits([_movie(1, 'Alpha')]),
      );

      await tapOn(tester, find.text('Retry'));

      expect(find.text('Retry'), findsNothing);
      expect(_cards(), findsOneWidget);
    });

    testWidgets('a failed refresh keeps the posters and says they are old', (
      tester,
    ) async {
      final server = _server(_credits([_movie(1, 'Alpha')]));
      await _open(tester, server);
      server.set(
        'GET api/v1/person/525/combined_credits',
        answered(500, '{"message":"x"}'),
      );

      await tapOn(tester, find.byTooltip('Refresh'));

      expect(_card('Alpha'), findsOneWidget);
      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.byType(ChoiceChip), findsWidgets);
      final retry = find.descendant(
        of: find.byType(StaleNotice),
        matching: find.widgetWithText(TextButton, 'Retry'),
      );
      expect(tester.getSize(retry).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(retry).width, greaterThanOrEqualTo(48));
      server.set(
        'GET api/v1/person/525/combined_credits',
        _credits([_movie(1, 'Alpha'), _movie(2, 'Bravo')]),
      );
      await tapOn(
        tester,
        find.descendant(
          of: find.byType(StaleNotice),
          matching: find.text('Retry'),
        ),
      );
      expect(find.byType(StaleNotice), findsNothing);
      expect(_cards(), findsNWidgets(2));
    });
  });

  group('the quick sheet of a credit', () {
    testWidgets('offers Request and Open page for a title not in the library', (
      tester,
    ) async {
      await _open(
        tester,
        _server(_credits([_movie(155, 'Alpha', role: 'Lead')])),
      );

      await _longPress(tester, 'Alpha');

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(_inSheet(find.text('Alpha')), findsOneWidget);
      expect(_inSheet(find.text('2012 · Lead')), findsOneWidget);
      expect(_inSheet(find.text('Not in library')), findsOneWidget);
      expect(_inSheet(find.byIcon(Icons.add_circle_outline)), findsOneWidget);
      expect(_sheetRequest, findsOneWidget);
      expect(tester.widget<FilledButton>(_sheetRequest).onPressed, isNotNull);
      expect(_sheetOpen, findsOneWidget);
      for (final button in [_sheetRequest, _sheetOpen]) {
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(button).width, greaterThanOrEqualTo(48));
      }
    });

    testWidgets(
      'offers Open page only for a title that is there or asked for',
      (tester) async {
        final router = await _open(
          tester,
          _server(
            _credits([
              _movie(1, 'Held', status: 5),
              _movie(2, 'Asked', status: 2),
            ]),
          ),
        );

        for (final title in ['Held', 'Asked']) {
          await _longPress(tester, title);

          expect(find.byType(BottomSheet), findsOneWidget, reason: title);
          expect(_sheetRequest, findsNothing, reason: title);
          expect(_sheetOpen, findsOneWidget, reason: title);
          expect(
            _inSheet(find.text(_cardOf(tester, title).chip!.label)),
            findsOneWidget,
          );
          await tapOn(tester, _sheetOpen);
          router.pop();
          await settle(tester);
        }
      },
    );

    testWidgets('Open page goes to the title page', (tester) async {
      final router = await _open(
        tester,
        _server(_credits([_movie(155, 'Alpha')])),
      );
      await _longPress(tester, 'Alpha');

      await tapOn(tester, _sheetOpen);

      expect(_where(router), '/instances/i1/seerr/titles/movie/155');
    });

    testWidgets(
      'Request opens the request form, and the posters read again after',
      (tester) async {
        final server = _server(_credits([_movie(155, 'Alpha')]));
        final router = await _open(tester, server);
        expect(server.reads('person/525/combined_credits'), hasLength(1));
        await _longPress(tester, 'Alpha');

        await tapOn(tester, _sheetRequest);

        expect(_where(router), '/instances/i1/seerr/titles/movie/155/request');
        server.set(
          'GET api/v1/person/525/combined_credits',
          _credits([_movie(155, 'Alpha', status: 2)]),
        );
        router.pop();
        await settle(tester);

        expect(server.reads('person/525/combined_credits'), hasLength(2));
        expect(_cardOf(tester, 'Alpha').chip?.label, 'Waiting for approval');
        expect(find.byType(StaleNotice), findsNothing);
      },
    );

    testWidgets('long press on a title that is not there says it can request', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _open(
        tester,
        _server(_credits([_movie(1, 'Plain'), _movie(2, 'Held', status: 5)])),
      );

      final plain = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Plain')),
      );
      final held = tester.getSemantics(find.bySemanticsLabel(RegExp('^Held')));
      final data = plain.getSemanticsData();
      final heldData = held.getSemanticsData();
      expect(data.customSemanticsActionIds, isNotEmpty);
      expect(
        CustomSemanticsAction.getAction(data.customSemanticsActionIds!.single)!
            .label,
        'Quick request',
      );
      expect(
        CustomSemanticsAction.getAction(
          heldData.customSemanticsActionIds!.single,
        )!.label,
        'Quick look',
      );
      semantics.dispose();
    });

    testWidgets('names an account that may not request', (tester) async {
      final server = _server(
        _credits([_movie(155, 'Alpha')]),
        me: json({
          ...recorded('auth_me_member'),
          'permissions': Bits.requestView,
        }),
      );
      await _open(tester, server);

      await _longPress(tester, 'Alpha');

      expect(
        _inSheet(find.text('This account may not request it.')),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(_sheetRequest).onPressed, isNull);
      expect(_sheetOpen, findsOneWidget);
    });

    testWidgets(
      'names an account that could not be read, and does not request',
      (tester) async {
        final server = _server(_credits([_movie(155, 'Alpha')]));
        await _open(tester, server);
        server.set('GET api/v1/auth/me', answered(500, '{"message":"x"}'));

        await _longPress(tester, 'Alpha');

        expect(
          _inSheet(find.textContaining('Could not check whether this account')),
          findsOneWidget,
        );
        expect(tester.widget<FilledButton>(_sheetRequest).onPressed, isNull);
      },
    );

    testWidgets('says the list is old and does not offer to request from it', (
      tester,
    ) async {
      final server = _server(_credits([_movie(155, 'Alpha')]));
      await _open(tester, server);
      server.set(
        'GET api/v1/person/525/combined_credits',
        answered(500, '{"message":"x"}'),
      );
      await tapOn(tester, find.byTooltip('Refresh'));

      await _longPress(tester, 'Alpha');

      expect(
        _inSheet(find.textContaining('could not be refreshed')),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(_sheetRequest).onPressed, isNull);
      expect(_sheetOpen, findsOneWidget);
    });

    testWidgets('reads the account only when the sheet opens', (tester) async {
      final server = _server(
        _credits([_movie(155, 'Alpha'), _movie(1, 'Held', status: 5)]),
      );
      await _open(tester, server);
      final before = server.reads('auth/me').length;

      await _longPress(tester, 'Held');
      expect(server.reads('auth/me').length, before);
      await tester.tapAt(const Offset(5, 5));
      await settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
      expect(server.reads('auth/me').length, before);
      await _longPress(tester, 'Alpha');

      expect(server.reads('auth/me').length, before + 1);
    });
  });

  group('with artwork off', () {
    testWidgets('no picture is asked for or fetched, and the words stay', (
      tester,
    ) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final loader = RecordingArtwork(on: false);
      final server = _server(
        _credits([
          _movie(1, 'Alpha', role: 'Lead', status: 5),
          _show(2, 'Bravo', role: 'Guest'),
        ]),
      );
      await _open(tester, server, artwork: loader);

      expect(find.byType(Image, skipOffstage: false), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              (widget.image is NetworkImage ||
                  (widget.image is ResizeImage &&
                      (widget.image as ResizeImage).imageProvider
                          is NetworkImage)),
          skipOffstage: false,
        ),
        findsNothing,
      );
      expect(counter.clients, 0);
      expect(find.text('Alpha'), findsWidgets);
      expect(_cardOf(tester, 'Alpha').reason, '2012 · Lead');
      expect(_cardOf(tester, 'Alpha').chip?.label, 'Available');
      expect(find.text('Available'), findsWidgets);
      await _longPress(tester, 'Alpha');
      expect(find.byType(Image, skipOffstage: false), findsNothing);
      expect(counter.clients, 0);
    });

    testWidgets('with artwork on, each pictured poster is asked for once', (
      tester,
    ) async {
      final loader = RecordingArtwork(on: true);
      final server = _server(
        _credits([_movie(1, 'Alpha'), _movie(2, 'Bravo', poster: false)]),
      );
      await _open(tester, server, artwork: loader);

      expect(
        find.descendant(of: _cards(), matching: find.byType(Image)),
        findsOneWidget,
      );
      expect(
        loader.asked.where((image) => image.type == MediaImageType.poster),
        isNotEmpty,
      );
    });
  });

  group('on a narrow screen with large text', () {
    for (final (brightness, trueBlack) in [
      (Brightness.light, false),
      (Brightness.dark, false),
      (Brightness.dark, true),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets(
          'fits and is accessible, $brightness, true black $trueBlack, at '
          '$scale',
          (tester) async {
            final semantics = tester.ensureSemantics();
            final server = _server(
              _credits(
                [
                  ..._many(30),
                  _movie(
                    5000,
                    'A title with a long name that needs several lines',
                    role: 'A character with a long name as well',
                    status: 4,
                  ),
                ],
                [_movie(6000, 'Crew', crew: true, role: 'Director')],
              ),
            );
            await _open(
              tester,
              server,
              size: const Size(320, 640),
              textScale: scale,
              brightness: brightness,
              trueBlack: trueBlack,
            );

            expect(tester.takeException(), isNull);
            for (final chip in [
              _chip('All 32'),
              _chip('Not in library 31'),
              _chip('Movies 32'),
              _chip('Series 0'),
            ]) {
              await tester.scrollUntilVisible(
                chip,
                200,
                scrollable: find.byType(Scrollable).first,
              );
              final size = tester.getSize(chip);
              expect(size.height, greaterThanOrEqualTo(48));
              expect(size.width, greaterThanOrEqualTo(48));
            }
            expectChipLabelsFit([
              'All 32',
              'Not in library 31',
              'Movies 32',
              'Series 0',
            ]);
            await tester.scrollUntilVisible(
              find.text('See all'),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            expectTextFits(find.text('Showing 20 of 31'));
            expectTextFits(
              find.descendant(of: _cards(), matching: find.byType(RichText)),
            );
            expect(
              tester.getSize(find.widgetWithText(TextButton, 'See all')).height,
              greaterThanOrEqualTo(48),
            );
            await expectAccessibleThroughout(
              tester,
              scrollable: find.byType(Scrollable).first,
              bothThemes: false,
            );
            semantics.dispose();
          },
        );
      }
    }

    testWidgets(
      'the grid, the folded button and the sheet stay usable at 300%',
      (tester) async {
        final server = _server(_credits(_many(40)));
        await _open(tester, server, size: const Size(320, 640), textScale: 3);

        await tester.scrollUntilVisible(
          find.text('See all'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('See all'));
        await settle(tester);
        await tapOn(tester, find.text('See all'));

        expect(tester.takeException(), isNull);
        await _toTop(tester);
        await _scrollTo(tester, find.text('Show fewer'));
        expect(
          tester.getSize(find.widgetWithText(TextButton, 'Show fewer')).height,
          greaterThanOrEqualTo(48),
        );
        await expectAccessibleThroughout(
          tester,
          scrollable: find.byType(Scrollable).first,
          bothThemes: false,
          pages: 120,
        );
        await _toTop(tester);
        await _scrollTo(tester, find.text('Show fewer'));
        await tapOn(tester, find.text('Show fewer'));
        await _toTop(tester);
        await _scrollTo(tester, _card('Film 001'));
        await _longPress(tester, 'Film 001');
        expect(tester.takeException(), isNull);
        for (final button in [_sheetRequest, _sheetOpen]) {
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        }
        await expectAccessible(tester, bothThemes: false);
      },
    );

    testWidgets('the unread and the empty messages fit at 300%', (
      tester,
    ) async {
      await _open(
        tester,
        _server(answered(500, '{"message":"x"}')),
        size: const Size(320, 640),
        textScale: 3,
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Retry'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(TextButton, 'Retry')).height,
        greaterThanOrEqualTo(48),
      );
    });
  });
}
