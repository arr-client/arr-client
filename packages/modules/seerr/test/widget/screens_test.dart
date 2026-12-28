import 'dart:async';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/seerr_module.dart';
import 'package:seerr/src/adapters/destinations.dart';
import 'package:seerr/src/adapters/discovery.dart';
import 'package:seerr/src/adapters/requests.dart';
import 'package:seerr/src/adapters/seasons.dart';
import 'package:seerr/src/screens/discover_controller.dart';
import 'package:seerr/src/screens/request_sends.dart';
import 'package:seerr/src/screens/seerr_source.dart';
import 'package:seerr/src/screens/title_controller.dart';
import 'package:ui/ui.dart';

import '../allow_list.dart';
import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/19';
const _series = 'seerr/titles/series/1100';

const _member = 'auth_me_member';

Map<String, Object?> _results(List<(int, String, int?)> titles) => {
  'page': 1,
  'totalPages': 2,
  'results': [
    for (final (id, name, status) in titles)
      {
        'id': id,
        'mediaType': 'movie',
        'title': name,
        'releaseDate': '1968-10-04',
        if (status != null)
          'mediaInfo': {'id': id, 'status': status, 'status4k': 1},
      },
  ],
};

Map<String, Object?> _movieTitle({
  int? status,
  List<Object?> requests = const [],
}) => {
  'id': 19,
  'title': 'Metropolis',
  'releaseDate': '1927-02-06',
  if (status != null)
    'mediaInfo': {
      'id': 4,
      'status': status,
      'status4k': 1,
      'requests': requests,
    },
};

HeldServer _server({String me = _member}) => HeldServer()
  ..set('GET api/v1/auth/me', ok(fixture(me)))
  ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set(
    'GET api/v1/discover/trending',
    json(_results([(19, 'Metropolis', null), (20, 'Nosferatu', 5)])),
  )
  ..set('GET api/v1/movie/19', json(_movieTitle()))
  ..set(
    'GET api/v1/tv/1100',
    json({...recorded('tv'), 'name': 'A series', 'mediaInfo': null}),
  )
  ..set('POST api/v1/request', answered(201, fixture('request_created_movie')));

Answer _requested({int? standard, int? in4k}) => json(
  _movieTitle(
    status: 2,
    requests: [
      if (standard != null) {'id': 1, 'status': standard, 'is4k': false},
      if (in4k != null) {'id': 2, 'status': in4k, 'is4k': true},
    ],
  ),
);

Future<void> _advance(WidgetTester tester) async {
  for (var frame = 0; frame < 5; frame++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

HeldServer _known() => _server()
  ..set('GET api/v1/discover/trending', json(_results([(19, 'Metropolis', 2)])))
  ..set('GET api/v1/movie/19', _requested(standard: 1));

Future<void> _openThenFetch(WidgetTester tester, FakeSeerr server) async {
  final trending = server.on['GET api/v1/discover/trending']!;
  server.set('GET api/v1/discover/trending', json(_results([])));
  await openSeerr(tester, server);
  server.set('GET api/v1/discover/trending', trending);
  await tester.tap(find.byTooltip('Refresh'));
  await _advance(tester);
}

Future<Completer<void>> _sendAndLeave(
  WidgetTester tester,
  HeldServer server,
  GoRouter router, {
  bool is4k = false,
}) async {
  final answer = server.held['POST api/v1/request'] = Completer<void>();
  unawaited(router.push('/instances/i1/$_movie/request?is4k=$is4k'));
  await _advance(tester);
  await tester.tap(filledButton('Request movie'));
  await tester.pump();
  await tester.pageBack();
  await _advance(tester);
  return answer;
}

Finder _saysSending() => find.bySemanticsLabel(RegExp('Sending request'));

const _read19 = 'GET api/v1/movie/19';
const _pending = 'Waiting for approval';
const _approved = 'Approved';
const _unread = 'The request status could not be read. ';

void main() {
  group('request status in the list', () {
    testWidgets('is read for each title the server has a record of', (
      tester,
    ) async {
      final server = _known()
        ..set(
          'GET api/v1/discover/trending',
          json(_results([(19, 'Metropolis', 2), (20, 'Nosferatu', null)])),
        )
        ..set(_read19, _requested(standard: 1, in4k: 2));

      await openSeerr(tester, server);

      expect(find.text(_pending), findsOneWidget);
      expect(find.text('4K: Approved'), findsOneWidget);
      expect(server.reads('movie/19'), hasLength(1));
      expect(server.reads('movie/20'), isEmpty);
    });

    testWidgets('says that it is being read', (tester) async {
      final semantics = tester.ensureSemantics();
      final read = Completer<void>();
      final server = _known()..held[_read19] = read;
      server.set('GET api/v1/discover/trending', json(_results([])));
      await openSeerr(tester, server);
      server.set(
        'GET api/v1/discover/trending',
        json(_results([(19, 'Metropolis', 2)])),
      );

      await tester.tap(find.byTooltip('Refresh'));
      await _advance(tester);
      expect(
        find.bySemanticsLabel(RegExp('Reading request status')),
        findsOneWidget,
      );

      read.complete();
      await settle(tester);
      expect(
        find.bySemanticsLabel(RegExp('Reading request status')),
        findsNothing,
      );
      expect(find.text(_pending), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('is read only for rows that are built', (tester) async {
      final server = _server()
        ..set(
          'GET api/v1/discover/trending',
          json(_results([for (var id = 100; id < 140; id++) (id, 'T$id', 2)])),
        );

      await openSeerr(tester, server, size: const Size(400, 700));

      expect(server.reads('movie/100'), hasLength(1));
      expect(server.reads('movie/139'), isEmpty);
      await tester.scrollUntilVisible(
        find.text('T139'),
        500,
        scrollable: find.byType(Scrollable).last,
      );
      await settle(tester);
      expect(server.reads('movie/139'), hasLength(1));
      await tester.scrollUntilVisible(
        find.text('T100'),
        -500,
        scrollable: find.byType(Scrollable).last,
      );
      await settle(tester);
      expect(server.reads('movie/100'), hasLength(1));
    });

    testWidgets('says why it could not be read, until asked again', (
      tester,
    ) async {
      final server = _known()..set(_read19, unsent(const Unreachable()));
      await openSeerr(tester, server);

      expect(find.textContaining(_unread), findsOneWidget);
      await tester.pump(const Duration(minutes: 5));
      expect(server.reads('movie/19'), hasLength(1));

      server.set(_read19, _requested(standard: 1));
      await tapOn(tester, find.text('Retry'));

      expect(find.text(_pending), findsOneWidget);
      expect(find.textContaining(_unread), findsNothing);
      expect(server.reads('movie/19'), hasLength(2));
      expect(find.byType(BackButton), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('is read again for each newly fetched list', (tester) async {
      final server = _known()
        ..set(
          'GET api/v1/discover/movies/upcoming',
          json(_results([(19, 'Metropolis', 2)])),
        );
      await openSeerr(tester, server);

      server.set(_read19, _requested(standard: 2));
      await tapOn(tester, find.byTooltip('Refresh'));
      expect(find.text(_approved), findsOneWidget);
      expect(server.reads('movie/19'), hasLength(2));

      server.set(_read19, _requested(standard: 3));
      await tester.ensureVisible(find.text('Upcoming movies'));
      await tapOn(tester, find.text('Upcoming movies'));
      expect(find.text('Declined'), findsOneWidget);
      expect(server.reads('movie/19'), hasLength(3));

      server
        ..set('GET api/v1/search', json(_results([(19, 'Metropolis', 2)])))
        ..set(_read19, _requested(standard: 5));
      await tester.enterText(find.byType(TextField), 'metro');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(find.text('Completed'), findsOneWidget);
      expect(server.reads('movie/19'), hasLength(4));
    });

    testWidgets('is kept when more is listed and when a refresh fails', (
      tester,
    ) async {
      final server = _known();
      await openSeerr(tester, server);

      server.set(
        'GET api/v1/discover/trending',
        json({
          ..._results([(23, 'Later', null)]),
          'page': 2,
        }),
      );
      await tapOn(tester, find.text('Show more'));
      server.set('GET api/v1/discover/trending', unsent(const Unreachable()));
      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(find.text(_pending), findsOneWidget);
      expect(server.reads('movie/19'), hasLength(1));
    });

    testWidgets('drops the late read of a list that is gone', (tester) async {
      final older = Completer<void>();
      final server = _known()
        ..set(
          'GET api/v1/discover/movies/upcoming',
          json(_results([(19, 'Metropolis', 2)])),
        )
        ..held[_read19] = older;
      server.set('GET api/v1/discover/trending', json(_results([])));
      await openSeerr(tester, server);
      server.set(
        'GET api/v1/discover/trending',
        json(_results([(19, 'Metropolis', 2)])),
      );
      await tester.tap(find.byTooltip('Refresh'));
      await _advance(tester);

      server
        ..set(_read19, _requested(standard: 2))
        ..held.remove(_read19);
      await tester.ensureVisible(find.text('Upcoming movies'));
      await tester.tap(find.text('Upcoming movies'));
      await settle(tester);
      older.complete();
      await settle(tester);

      expect(server.reads('movie/19'), hasLength(2));
      expect(find.text(_approved), findsOneWidget);
      expect(find.text(_pending), findsNothing);
    });

    testWidgets('drops a read that the title page has overtaken', (
      tester,
    ) async {
      final older = Completer<void>();
      final server = _known()..held[_read19] = older;
      server.set('GET api/v1/discover/trending', json(_results([])));
      await openSeerr(tester, server);
      server.set(
        'GET api/v1/discover/trending',
        json(_results([(19, 'Metropolis', 2)])),
      );
      await tester.tap(find.byTooltip('Refresh'));
      await _advance(tester);

      server
        ..set(_read19, _requested(standard: 2))
        ..held.remove(_read19);
      await tester.tap(find.text('Metropolis'));
      await settle(tester);
      await tapOn(tester, find.byType(BackButton));
      older.complete();
      await settle(tester);

      expect(find.text(_approved), findsOneWidget);
      expect(find.text(_pending), findsNothing);
    });

    testWidgets('is read again once a request has been answered', (
      tester,
    ) async {
      final server = _server()..held['POST api/v1/request'] = Completer<void>();
      final router = await openSeerr(tester, server);
      unawaited(router.push('/instances/i1/$_movie/request?is4k=false'));
      await settle(tester);
      await tester.tap(filledButton('Request movie'));
      await tester.pump();

      await tester.pageBack();
      await _advance(tester);
      expect(find.bySemanticsLabel(RegExp('Sending request')), findsOneWidget);
      final reads = server.reads('movie/19').length;

      server.set(_read19, _requested(standard: 1));
      server.held['POST api/v1/request']!.complete();
      await settle(tester);

      expect(server.reads('movie/19'), hasLength(reads + 1));
      expect(find.text(_pending), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Sending request')), findsNothing);
    });

    testWidgets('keeps saying that a request is on its way in a new list', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/discover/movies/upcoming',
          json(_results([(19, 'Metropolis', null)])),
        );
      final router = await openSeerr(tester, server);
      final answer = await _sendAndLeave(tester, server, router);

      await tester.tap(find.byTooltip('Refresh'));
      await _advance(tester);
      expect(_saysSending(), findsOneWidget);

      await tester.ensureVisible(find.text('Upcoming movies'));
      await tester.tap(find.text('Upcoming movies'));
      await _advance(tester);
      expect(server.reads('discover/movies/upcoming'), hasLength(1));
      expect(_saysSending(), findsOneWidget);

      answer.complete();
      await settle(tester);
      expect(_saysSending(), findsNothing);
    });

    testWidgets('says that a request is on its way until both variants are '
        'answered', (tester) async {
      final server = _server(me: 'auth_me_admin');
      final router = await openSeerr(tester, server);
      final standard = await _sendAndLeave(tester, server, router);
      final in4k = await _sendAndLeave(tester, server, router, is4k: true);
      expect(server.writes, hasLength(2));

      standard.complete();
      await _advance(tester);
      expect(_saysSending(), findsOneWidget);

      in4k.complete();
      await settle(tester);
      expect(_saysSending(), findsNothing);
    });

    for (final held in [false, true]) {
      testWidgets(
        'leaves what ${held ? 'is under way' : 'failed'} of the next page '
        'alone when a title is read',
        (tester) async {
          final read = Completer<void>();
          final more = Completer<void>();
          final server = _known()..held[_read19] = read;
          await _openThenFetch(tester, server);
          if (held) {
            server.held['GET api/v1/discover/trending'] = more;
          } else {
            server.set(
              'GET api/v1/discover/trending',
              unsent(const Unreachable()),
            );
          }
          await tester.tap(find.text('Show more'));
          await _advance(tester);
          final pageState = held
              ? find.byType(CircularProgressIndicator)
              : find.textContaining('The server did not answer.');
          expect(pageState, findsOneWidget);

          read.complete();
          await _advance(tester);

          expect(find.text(_pending), findsOneWidget);
          expect(pageState, findsOneWidget);
          more.complete();
          await settle(tester);
        },
      );
    }

    testWidgets('keeps the old status while a title is read again, and when '
        'that fails', (tester) async {
      final server = _known()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')));
      final router = await openSeerr(tester, server);
      final answer = await _sendAndLeave(tester, server, router, is4k: true);
      final read = server.held[_read19] = Completer<void>();
      server.set(_read19, unsent(const Unreachable()));
      final reads = server.reads('movie/19').length;

      answer.complete();
      await _advance(tester);
      expect(server.reads('movie/19').length, greaterThan(reads));
      expect(
        find.bySemanticsLabel(RegExp('Reading request status')),
        findsOneWidget,
      );
      expect(find.text(_pending), findsOneWidget);

      read.complete();
      await settle(tester);
      expect(find.textContaining(_unread), findsOneWidget);
      expect(find.text(_pending), findsOneWidget);
    });

    test(
      'is not overwritten by an older read of a covered title page',
      () async {
        final server = _known()..set(_read19, json(_movieTitle(status: 1)));
        final instance = context(AllowListClient(allowList, server));
        final module = SeerrModule();
        final discovery =
            module.capability<DiscoveryProvider>(instance)!
                as SeerrDiscoveryAdapter;
        final source = SeerrSource(
          instanceId: instance.instance.id,
          discovery: discovery,
          titles: discovery,
          requests:
              module.capability<RequestProvider>(instance)!
                  as SeerrRequestAdapter,
          seasons: SeerrSeasonAdapter(instance),
          destinations: SeerrDestinationAdapter(instance),
          artwork: instance.artwork,
          logger: instance.logger,
        );
        const wanted = DiscoveryRef(
          mediaType: DiscoveryMediaType.movie,
          tmdbId: 19,
        );
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final list = container.listen(
          discoverProvider((source: source, start: null, category: null)),
          (_, _) {},
        );
        final page = container.listen(
          titleProvider((source, wanted)),
          (_, _) {},
        );
        await pumpEventQueue();

        final older = Completer<void>();
        server.held[_read19] = older;
        unawaited(
          container.read(titleProvider((source, wanted)).notifier).reload(),
        );
        await pumpEventQueue();
        list.pause();
        page.pause();
        server
          ..held.remove(_read19)
          ..set(_read19, _requested(standard: 1));
        await container
            .read(requestSendsProvider.notifier)
            .send(source, title(), is4k: false);
        await pumpEventQueue();
        older.complete();
        await pumpEventQueue();
        list.resume();

        expect(
          list.read().reads[wanted]?.title?.requestStatus,
          RequestStatus.pending,
        );
      },
    );
  });

  group('discover', () {
    testWidgets('lists titles with their availability', (tester) async {
      await openSeerr(tester, _server());

      expect(find.text('Metropolis'), findsOneWidget);
      expect(find.text('Movie · 1968'), findsNWidgets(2));
      expect(find.text('Not available'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);
      expect(find.textContaining('4K'), findsNothing);
    });

    testWidgets('browses another list and searches', (tester) async {
      final server = _server()
        ..set(
          'GET api/v1/discover/movies/upcoming',
          json(_results([(21, 'Soon', 2)])),
        )
        ..set('GET api/v1/search', json(_results([(22, 'Found', 3)])));
      await openSeerr(tester, server);

      await tester.ensureVisible(find.text('Upcoming movies'));
      await tapOn(tester, find.text('Upcoming movies'));
      expect(find.text('Soon'), findsOneWidget);
      expect(find.text('Waiting for approval'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'a term');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(server.reads('search').single.query['query'], ['a term']);
      expect(find.text('Found'), findsOneWidget);
      expect(find.text(_approved), findsOneWidget);

      await tester.enterText(find.byType(TextField), '');
      await settle(tester);
      expect(find.text('Soon'), findsOneWidget);
    });

    testWidgets('reads the next page when asked', (tester) async {
      final server = _server();
      await openSeerr(tester, server);
      server.set(
        'GET api/v1/discover/trending',
        json({
          ..._results([(20, 'Nosferatu', 5), (23, 'Later', null)]),
          'page': 2,
        }),
      );

      await tapOn(tester, find.text('Show more'));

      expect(server.reads('discover/trending').last.query['page'], ['2']);
      expect(find.text('Nosferatu'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      expect(find.text('Show more'), findsNothing);
    });

    testWidgets('keeps what it has when reading again fails', (tester) async {
      final server = _server();
      await openSeerr(tester, server);
      server.set('GET api/v1/discover/trending', unsent(const Unreachable()));

      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.text('Metropolis'), findsOneWidget);
      expect(find.byType(StaleNotice), findsOneWidget);
    });

    testWidgets('says why there is nothing', (tester) async {
      final server = _server()
        ..set('GET api/v1/discover/trending', unsent(const Unreachable()));

      await openSeerr(tester, server);

      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('title', () {
    testWidgets('opens from the list and offers what is permitted', (
      tester,
    ) async {
      await openSeerr(tester, _server());

      await tapOn(tester, find.text('Metropolis'));

      expect(find.text('Movie · 1927'), findsOneWidget);
      expect(find.text('Standard'), findsOneWidget);
      expect(filledButton('Request'), findsOneWidget);
      expect(find.text('Request in 4K'), findsNothing);
    });

    testWidgets('tells the list what it has read', (tester) async {
      final server = _server()
        ..set(
          'GET api/v1/movie/19',
          json(
            _movieTitle(
              status: 2,
              requests: [
                {'id': 1, 'status': 1, 'is4k': false},
              ],
            ),
          ),
        );
      await openSeerr(tester, server);
      expect(find.text(_pending), findsNothing);
      await tapOn(tester, find.text('Metropolis'));

      await tapOn(tester, find.byType(BackButton));

      expect(find.text(_pending), findsOneWidget);
      expect(server.reads('discover/trending'), hasLength(1));
    });

    testWidgets('offers 4K to who may request it', (tester) async {
      await openSeerr(tester, _server(me: 'auth_me_admin'), at: _movie);

      expect(filledButton('Request'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Request in 4K'),
        findsOneWidget,
      );
    });

    testWidgets('shows the status of each variant', (tester) async {
      final server = _server(me: 'auth_me_admin')
        ..set(
          'GET api/v1/movie/19',
          json(
            _movieTitle(
              status: 2,
              requests: [
                {'id': 1, 'status': 1, 'is4k': false},
              ],
            ),
          ),
        );

      await openSeerr(tester, server, at: _movie);

      expect(find.text('Waiting for approval'), findsNWidgets(2));
      expect(filledButton('Request'), findsNothing);
      expect(find.text('Request in 4K'), findsOneWidget);
    });

    testWidgets('offers nothing for a blocklisted title', (tester) async {
      final server = _server()
        ..set('GET api/v1/movie/19', json(_movieTitle(status: 6)));

      await openSeerr(tester, server, at: _movie);

      expect(find.text('Blocklisted'), findsOneWidget);
      expect(filledButton('Request'), findsNothing);
    });

    testWidgets('offers nothing when permissions cannot be read', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/auth/me', unsent(const Unreachable()));

      await openSeerr(tester, server, at: _movie);

      expect(
        find.text('What you may request could not be checked.'),
        findsOneWidget,
      );
      expect(filledButton('Request'), findsNothing);
    });

    testWidgets('says that a title is gone', (tester) async {
      final server = _server()..set('GET api/v1/movie/19', answered(404, '{}'));

      await openSeerr(tester, server, at: _movie);

      expect(find.byType(ItemGoneView), findsOneWidget);
    });

    testWidgets('a path that names no title says so', (tester) async {
      await openSeerr(tester, _server(), at: 'seerr/titles/person/1');

      expect(find.byType(ItemGoneView), findsOneWidget);
    });
  });

  group('request', () {
    Future<void> openRequest(WidgetTester tester, FakeSeerr server) async {
      await openSeerr(tester, server, at: _movie);
      await tapOn(tester, filledButton('Request'));
    }

    testWidgets('sends a movie once and shows its status', (tester) async {
      final server = _server()..held['POST api/v1/request'] = Completer<void>();
      await openRequest(tester, server);
      expect(find.text('No requests left this week'), findsOneWidget);

      await tester.tap(filledButton('Request movie'));
      await tester.pump();
      expect(filledEnabled(tester, 'Sending request'), isFalse);
      server.set(
        'GET api/v1/movie/19',
        json(
          _movieTitle(
            status: 2,
            requests: [
              {'id': 8, 'status': 1, 'is4k': false},
            ],
          ),
        ),
      );
      server.held['POST api/v1/request']!.complete();
      await settle(tester);

      expect(sent(server.writes.single), {
        'mediaType': 'movie',
        'mediaId': 19,
        'is4k': false,
      });
      expect(
        find.text(
          'Requested Metropolis. It waits for a manager to approve it.',
        ),
        findsOneWidget,
      );
      expect(find.text('Request movie'), findsNothing);
      expect(find.text(_pending), findsOneWidget);
    });

    group('says what the request does', () {
      Map<String, Object?> approved(String name, {int? media}) {
        final wire = recorded(name);
        return {
          ...wire,
          'status': 2,
          if (media != null)
            'media': {
              ...(wire['media']! as Map<String, Object?>),
              'status': media,
            },
        };
      }

      testWidgets('waits for a manager, before and after', (tester) async {
        final server = _server();
        await openRequest(tester, server);

        expect(find.text('A manager will look at this first.'), findsOneWidget);
        expect(
          find.text(
            'This is approved as soon as you send it, '
            'so it can start downloading.',
          ),
          findsNothing,
        );

        await tapOn(tester, filledButton('Request movie'));

        expect(
          find.text(
            'Requested Metropolis. It waits for a manager to approve it.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('is approved at once for a manager, before and after', (
        tester,
      ) async {
        final server = _server(me: 'auth_me_admin')
          ..set(
            'POST api/v1/request',
            answered(201, fixture('request_created_admin')),
          );
        await openRequest(tester, server);

        expect(
          find.text(
            'This is approved as soon as you send it, '
            'so it can start downloading.',
          ),
          findsOneWidget,
        );

        await tapOn(tester, filledButton('Request movie'));

        expect(
          find.text(
            'Requested Metropolis. Seerr approved it at once and passes it on '
            'to Radarr if one is set up.',
          ),
          findsOneWidget,
        );
      });

      testWidgets('names Sonarr for a series (edited copy)', (tester) async {
        final server = _server(me: 'auth_me_admin')
          ..set(
            'POST api/v1/request',
            json(approved('request_created_tv'), status: 201),
          );
        await openSeerr(tester, server, at: _series);
        await tapOn(tester, filledButton('Request'));

        expect(
          find.text(
            'This is approved as soon as you send it, '
            'so it can start downloading.',
          ),
          findsOneWidget,
        );

        await tapOn(tester, find.text('All seasons'));
        await tapOn(tester, filledButton('Request 2 seasons'));

        expect(
          find.textContaining(
            'approved it at once and passes it on to Sonarr if one is set up',
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'says so when the title is already being fetched (edited copy)',
        (tester) async {
          final server = _server(me: 'auth_me_admin')
            ..set(
              'POST api/v1/request',
              json(approved('request_created_admin', media: 3), status: 201),
            );
          await openRequest(tester, server);

          await tapOn(tester, filledButton('Request movie'));

          expect(
            find.text(
              'Requested Metropolis. Seerr approved it and marked it as processing.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('never says approved when the server says waiting', (
        tester,
      ) async {
        final server = _server(me: 'auth_me_admin');
        await openRequest(tester, server);

        await tapOn(tester, filledButton('Request movie'));

        expect(
          find.text(
            'Requested Metropolis. It waits for a manager to approve it.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('approved it'), findsNothing);
      });

      testWidgets(
        'says it does not know when the answer has no state (edited copy)',
        (tester) async {
          final server = _server()
            ..set(
              'POST api/v1/request',
              json({
                ...recorded('request_created_movie'),
                'status': 9,
              }, status: 201),
            );
          await openRequest(tester, server);

          await tapOn(tester, filledButton('Request movie'));

          expect(
            find.text(
              'Requested Metropolis. The server did not say whether it is '
              'approved. Check the Requests list.',
            ),
            findsOneWidget,
          );
        },
      );

      for (final me in ['auth_me_member', 'auth_me_admin']) {
        testWidgets('fits 320 dp at 300% text, $me', (tester) async {
          final server = _server(me: me);
          final router = await openSeerr(
            tester,
            server,
            size: const Size(320, 640),
            textScale: 3,
          );
          unawaited(router.push('/instances/i1/$_movie/request?is4k=false'));
          await settle(tester);

          expect(tester.takeException(), isNull);
          final plan = me == 'auth_me_admin'
              ? find.textContaining('This is approved as soon as you send it')
              : find.text('A manager will look at this first.');
          await tester.scrollUntilVisible(
            plan,
            100,
            scrollable: find.byType(Scrollable).last,
          );
          expect(plan, findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    });

    testWidgets('shows why the server refused', (tester) async {
      final server = _server()
        ..set(
          'POST api/v1/request',
          answered(403, fixture('request_over_quota')),
        );
      await openRequest(tester, server);

      await tapOn(tester, filledButton('Request movie'));

      expect(
        find.text(
          'Metropolis was not requested. The server says: '
          'Movie Quota exceeded.',
        ),
        findsOneWidget,
      );
      expect(filledEnabled(tester, 'Request movie'), isTrue);
    });

    testWidgets('asks before sending again after an unknown outcome', (
      tester,
    ) async {
      final server = _server()
        ..set('POST api/v1/request', unsent(const OutcomeUnknown()));
      await openRequest(tester, server);
      final reads = server.reads('movie/19').length;

      await tapOn(tester, filledButton('Request movie'));

      expect(find.textContaining('arrived. Check its status'), findsOneWidget);
      expect(server.reads('movie/19').length, greaterThan(reads));
      expect(server.writes, hasLength(1));
      await tapOn(tester, find.byIcon(Icons.close));

      await tapOn(tester, filledButton('Request movie'));
      expect(find.text('Send the request again?'), findsOneWidget);
      await tapOn(tester, find.text('Cancel'));
      expect(server.writes, hasLength(1));

      await tapOn(tester, filledButton('Request movie'));
      await tapOn(tester, filledButton('Send again'));
      expect(server.writes, hasLength(2));
    });

    testWidgets('sends the seasons chosen', (tester) async {
      final server = _server()
        ..set(
          'POST api/v1/request',
          answered(201, fixture('request_created_tv')),
        );
      await openSeerr(tester, server, at: _series);
      await tapOn(tester, filledButton('Request'));

      expect(find.text('Season 1'), findsOneWidget);
      expect(find.text('Specials'), findsNothing);
      expect(filledEnabled(tester, 'Choose seasons'), isFalse);

      await tapOn(tester, find.text('All seasons'));
      expect(filledButton('Request 2 seasons'), findsOneWidget);
      await tapOn(tester, find.text('Season 1'));
      await tapOn(tester, filledButton('Request 1 season'));

      expect(sent(server.writes.single), {
        'mediaType': 'tv',
        'mediaId': 1100,
        'is4k': false,
        'seasons': [2],
      });
    });

    testWidgets('sends every open season where they go together', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/settings/public',
          json({...publicSettings(), 'partialRequestsEnabled': false}),
        )
        ..set(
          'POST api/v1/request',
          answered(201, fixture('request_created_tv')),
        );
      await openSeerr(tester, server, at: _series);
      await tapOn(tester, filledButton('Request'));

      await tapOn(tester, filledButton('Request 2 seasons'));

      expect(sent(server.writes.single)['seasons'], [1, 2]);
    });

    testWidgets('offers nothing where no season is left', (tester) async {
      final server = _server()..set('GET api/v1/tv/1100', ok(fixture('tv')));

      await openSeerr(tester, server, at: _series);

      expect(filledButton('Request'), findsNothing);
      expect(find.text('No season is left to request.'), findsOneWidget);
    });

    testWidgets('sends nothing where no season is left', (tester) async {
      final server = _server()..set('GET api/v1/tv/1100', ok(fixture('tv')));

      await openSeerr(tester, server, at: '$_series/request?is4k=false');

      expect(find.text('No season is left to request.'), findsOneWidget);
      expect(find.text('22 episodes · Requested'), findsNWidgets(2));
      expect(find.byType(FilledButton), findsNothing);
    });

    for (final is4k in [false, true]) {
      testWidgets('requests a new season of an available series, 4K $is4k', (
        tester,
      ) async {
        final server = _server(me: 'auth_me_admin')
          ..set(
            'GET api/v1/tv/1100',
            json({
              ...recorded('tv'),
              'name': 'A series',
              'mediaInfo': {
                'id': 10,
                'status': 5,
                'status4k': 5,
                'seasons': [
                  {'seasonNumber': 1, 'status': 5, 'status4k': 5},
                ],
                'requests': <Object?>[],
              },
            }),
          )
          ..set(
            'POST api/v1/request',
            answered(201, fixture('request_created_tv')),
          );
        await openSeerr(tester, server, at: _series);

        await tapOn(
          tester,
          is4k
              ? find.widgetWithText(OutlinedButton, 'Request in 4K')
              : filledButton('Request'),
        );
        await tapOn(tester, find.text('Season 2'));
        await tapOn(tester, filledButton('Request 1 season'));

        expect(sent(server.writes.single)['seasons'], [2]);
        expect(sent(server.writes.single)['is4k'], is4k);
      });
    }

    testWidgets('keeps specials out of all seasons on Overseerr', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/settings/public',
          json(publicSettings()..remove('enableSpecialEpisodes')),
        )
        ..set(
          'POST api/v1/request',
          answered(201, fixture('request_created_tv')),
        );
      await openSeerr(tester, server, at: '$_series/request?is4k=false');

      await tapOn(tester, find.text('All seasons'));
      expect(filledButton('Request 2 seasons'), findsOneWidget);
      await tapOn(tester, find.text('Specials'));
      expect(filledButton('Request 3 seasons'), findsOneWidget);
      await tapOn(tester, find.text('All seasons'));
      expect(filledButton('Request 1 season'), findsOneWidget);
      await tapOn(tester, filledButton('Request 1 season'));

      expect(sent(server.writes.single)['seasons'], [0]);
    });

    testWidgets('leaves out a quota that cannot be read', (tester) async {
      final server = _server()
        ..set('GET api/v1/user/2/quota', answered(500, '{}'));

      await openRequest(tester, server);

      expect(find.text('Movie requests'), findsNothing);
      expect(filledEnabled(tester, 'Request movie'), isTrue);
    });

    testWidgets('explains a request that is not offered', (tester) async {
      await openSeerr(tester, _server(), at: '$_movie/request?is4k=true');

      expect(find.text('Your account may not request this.'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });
  });

  testWidgets('shows the quota', (tester) async {
    await openSeerr(tester, _server());

    await tapOn(tester, find.byTooltip('Request quota'));

    expect(find.text('Movie requests'), findsOneWidget);
    expect(find.text('2 of 2 used in the last 7 days'), findsOneWidget);
    expect(find.text('2 of 3 used in the last 7 days'), findsOneWidget);
  });

  testWidgets('offers no quota to who may request nothing', (tester) async {
    await openSeerr(tester, _server(), permissions: {});

    expect(find.byTooltip('Request quota'), findsNothing);
  });

  testWidgets('discover fits in landscape with the keyboard up', (
    tester,
  ) async {
    final server = _server();
    await openSeerr(tester, server, textScale: 2);
    server.set('GET api/v1/discover/trending', unsent(const Unreachable()));
    await tapOn(tester, find.byTooltip('Refresh'));

    tester.view
      ..physicalSize = const Size(800, 360)
      ..viewInsets = const FakeViewPadding(bottom: 140);
    await settle(tester);
    for (var inset = 100.0; inset <= 160; inset += 5) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: '$inset');
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('fits a narrow screen with large text, $brightness', (
      tester,
    ) async {
      final router = await openSeerr(
        tester,
        _server(me: 'auth_me_admin'),
        size: const Size(320, 640),
        textScale: 2,
        brightness: brightness,
      );
      for (final path in [
        _movie,
        '$_movie/request?is4k=false',
        '$_series/request?is4k=false',
        'seerr/quota',
      ]) {
        unawaited(router.push('/instances/i1/$path'));
        await settle(tester);
        expect(tester.takeException(), isNull, reason: path);
      }
    });
  }
}
