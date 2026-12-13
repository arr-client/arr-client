import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/board.dart';
import 'package:seerr/src/adapters/destinations.dart';
import 'package:seerr/src/adapters/discovery.dart';
import 'package:seerr/src/adapters/request_query.dart';
import 'package:seerr/src/adapters/requests.dart';
import 'package:seerr/src/adapters/seasons.dart';

import '../contract/support.dart' show valueOf;
import 'support.dart';

String _titles(ResultPage<DiscoveryTitle> page) =>
    '${page.items.length} titles, more=${page.hasMore}, first: '
    '${page.items.take(3).map((t) => '${t.mediaType.name}/${t.tmdbId} '
        '"${t.title}" ${t.availability.name}/${t.availability4k.name} '
        'request=${t.requestStatus?.name}').join('; ')}';

String _request(MediaRequest request) =>
    '#${request.id} ${request.titleRef.mediaType.name}/'
    '${request.titleRef.tmdbId} ${request.status.name} '
    '${request.availability.name} 4k=${request.is4k} '
    'by=${request.requestedBy.name} seasons=${request.seasons} '
    'fetches=${request.fetches.length}';

void main() {
  late Config config;
  late Round round;

  setUpAll(() {
    if (enabled) config = Config.load();
  });

  setUp(() async {
    if (enabled) round = await Round.start(config);
  });

  Future<Seat> signedIn(
    String who,
    AuthKind kind,
    Credential credential,
  ) async {
    final seat = await round.open(who, kind, credential);
    await seat.probe();
    return seat;
  }

  Future<Seat> admin() => signedIn(
    'admin',
    AuthKind.mediaServerAccount,
    Credential(
      username: config.map('admin')['username']! as String,
      password: config.map('admin')['password']! as String,
    ),
  );

  Future<Seat> key() => signedIn(
    'key',
    AuthKind.apiKey,
    Credential(apiKey: config.text('apiKey')),
  );

  Future<Seat> member() => signedIn(
    'member',
    AuthKind.mediaServerAccount,
    Credential(
      username: config.map('member')['username']! as String,
      password: config.map('member')['password']! as String,
    ),
  );

  Future<Seat> local() => signedIn(
    'local',
    AuthKind.userPassword,
    Credential(
      username: config.map('local')['email']! as String,
      password: config.map('local')['password']! as String,
    ),
  );

  group('accounts', skip: phaseOff('accounts'), () {
    for (final (who, open) in [
      ('key', () => key()),
      ('admin', () => admin()),
      ('member', () => member()),
      ('local', () => local()),
    ]) {
      test('the account page and the session of $who', () async {
        final seat = await open();
        final requests =
            seat.provider<RequestProvider>() as SeerrRequestAdapter;
        final account = await requests.account();
        round.note(
          who,
          'account',
          show(
            account,
            (a) =>
                'name="${a.name}" kind=${a.kind.name} admin=${a.isAdministrator} '
                'seesAllIssues=${a.seesAllIssues} 4k movie=${a.movie4kOffered} '
                'series=${a.series4kOffered} permissions=${names(a.permissions)} '
                'quota movies=${a.quota?.movies?.used}/${a.quota?.movies?.limit}'
                '/${a.quota?.movies?.days} series=${a.quota?.series?.used}/'
                '${a.quota?.series?.limit}/${a.quota?.series?.days}',
          ),
        );
        round.note(
          who,
          'session',
          show(
            await requests.session(),
            (s) => '${s.id} "${s.name}" ${names(s.permissions)}',
          ),
        );
        round.note(
          who,
          'quota',
          show(
            await requests.quota(),
            (q) =>
                'movies ${q.movies?.used}/${q.movies?.limit}/${q.movies?.days} '
                'series ${q.series?.used}/${q.series?.limit}/${q.series?.days}',
          ),
        );
      });
    }
  });

  group('discover', skip: phaseOff('discover'), () {
    test('every shelf, search, genres, facets, related, detail', () async {
      final seat = await admin();
      final discovery = seat.provider<DiscoveryProvider>();
      for (final category in DiscoveryCategory.values) {
        final first = await discovery.discover(category);
        round.note('admin', 'discover ${category.name}', show(first, _titles));
        final second = await discovery.discover(category, page: 2);
        round.note(
          'admin',
          'discover ${category.name} page 2',
          show(second, _titles),
        );
      }
      for (final type in DiscoveryMediaType.values) {
        final genres = await discovery.genres(type);
        round.note(
          'admin',
          'genres ${type.name}',
          show(
            genres,
            (g) =>
                '${g.length}: ${g.take(4).map((f) => '${f.id} ${f.name}').join(', ')}',
          ),
        );
        if (genres case Ok(:final value) when value.isNotEmpty) {
          round.note(
            'admin',
            'browse ${type.name} genre ${value.first.name}',
            show(await discovery.browse(type, value.first), _titles),
          );
        }
      }
      round.note(
        'admin',
        'browse tv network ${knownNetworks.first.name}',
        show(
          await discovery.browse(
            DiscoveryMediaType.series,
            knownNetworks.first,
          ),
          _titles,
        ),
      );
      round.note(
        'admin',
        'browse movie studio ${knownStudios.first.name}',
        show(
          await discovery.browse(DiscoveryMediaType.movie, knownStudios.first),
          _titles,
        ),
      );
      for (final term in ['matrix', 'the', 'zzzzqqqq', 'amélie']) {
        round.note(
          'admin',
          'search "$term"',
          show(await discovery.search(term), _titles),
        );
      }
      round.note(
        'admin',
        'search page 2',
        show(await discovery.search('the', page: 2), _titles),
      );
      final movie = DiscoveryRef(
        mediaType: DiscoveryMediaType.movie,
        tmdbId: config.map('movies')['adminAuto']! as int,
      );
      round.note(
        'admin',
        'related',
        show(await discovery.related(movie), _titles),
      );
      round.note(
        'admin',
        'detail',
        show(
          await discovery.detail(movie),
          (t) => '${t.title} ${t.year} ${t.availability.name}',
        ),
      );
      round.note(
        'admin',
        'detail unknown title',
        show(
          await discovery.detail(
            const DiscoveryRef(
              mediaType: DiscoveryMediaType.movie,
              tmdbId: 999999999,
            ),
          ),
          (t) => t.title,
        ),
      );
    });

    test('a title page with seasons, episodes and the standing', () async {
      for (final (who, open) in [
        ('admin', () => admin()),
        ('member', () => member()),
      ]) {
        final seat = await open();
        final discovery =
            seat.provider<DiscoveryProvider>() as SeerrDiscoveryAdapter;
        for (final id in [
          config.map('series')['memberPending']! as int,
          config.map('series')['adminAuto']! as int,
        ]) {
          final series = DiscoveryRef(
            mediaType: DiscoveryMediaType.series,
            tmdbId: id,
          );
          final detail = await discovery.detailWithStanding(series);
          round.note(
            who,
            'title standing $id',
            show(
              detail,
              (d) =>
                  '${d.title.title} seasons=${d.standing.seasons.length} '
                  'requests=${d.standing.requests.map((r) => '#${r.id} ${r.status.name} 4k=${r.is4k} own=${r.own} seasons=${r.seasons} by=${r.requestedBy.name}').toList()} '
                  'seesEveryone=${d.standing.seesEveryone} '
                  '${d.standing.seasons.map((s) => '${s.number}:${s.standard.state.name}/${s.standard.requesters}').join(' ')}',
            ),
          );
          final seasons = SeerrSeasonAdapter(seat.context);
          round.note(
            who,
            'season choices $id',
            show(
              await seasons.seasons(id, is4k: false),
              (s) =>
                  'mayChoose=${s.mayChoose} ${s.seasons.map((c) => '${c.number}:${c.availability.name}/requested=${c.requested}/open=${c.isOpen}').join(' ')}',
            ),
          );
        }
        round.note(
          who,
          'episodes of season 1',
          show(
            await SeerrSeasonAdapter(seat.context)
                .episodes(config.map('series')['memberPending']! as int, 1),
            (e) =>
                '${e.episodes.length} episodes, first "${e.episodes.first.name}"',
          ),
        );
      }
      final seat = await admin();
      final discovery = seat.provider<DiscoveryProvider>();
      for (final id in [
        config.map('movies')['adminAuto']! as int,
        config.map('movies')['memberPending']! as int,
        config.map('movies')['member4k']! as int,
      ]) {
        final title = valueOf(
          await discovery.detail(
            DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: id),
          ),
        );
        round.note(
          'admin',
          'movie page $id',
          '${title.title} availability=${title.availability.name}/'
              '${title.availability4k.name} request=${title.requestStatus?.name}/'
              '${title.requestStatus4k?.name}',
        );
      }
    });

    test('destinations', () async {
      final seat = await admin();
      final adapter = SeerrDestinationAdapter(seat.context);
      for (final (type, is4k) in [
        (DiscoveryMediaType.movie, false),
        (DiscoveryMediaType.movie, true),
        (DiscoveryMediaType.series, false),
        (DiscoveryMediaType.series, true),
      ]) {
        round.note(
          'admin',
          'destinations ${type.name} 4k=$is4k',
          show(
            await adapter.servers(type, is4k: is4k),
            (servers) => servers
                .map(
                  (s) =>
                      '${s.id} "${s.name}" default=${s.isDefault} '
                      'profile=${s.defaultProfileId} '
                      '[${s.profiles.map((p) => '${p.id}:${p.name}').join(', ')}]',
                )
                .join(' | '),
          ),
        );
      }
      final memberSeat = await member();
      final denied = SeerrDestinationAdapter(memberSeat.context);
      round.note(
        'member',
        'destinations movie as a member',
        show(
          await denied.servers(DiscoveryMediaType.movie, is4k: false),
          (s) => '${s.length}',
        ),
      );
    });
  });

  group('board', skip: phaseOff('board'), () {
    for (final (who, open) in [
      ('admin', () => admin()),
      ('member', () => member()),
      ('local', () => local()),
    ]) {
      test('the board, the health and the lists of $who', () async {
        final seat = await open();
        final requests = seat.provider<RequestProvider>() as SeerrRequestBoard;
        final board = await requests.board();
        round.note(
          who,
          'board',
          show(
            board,
            (b) =>
                'scope=${b.scope.name} pending=${b.counts.pending} '
                'processing=${b.counts.processing} '
                'available=${b.counts.available} declined=${b.counts.declined} '
                'failed=${b.counts.failed} total=${b.counts.total} '
                'unreachable=${b.unreachable.map((u) => '${u.service} ${u.name}').toList()}',
          ),
        );
        final health = seat.provider<HealthProvider>();
        round.note(
          who,
          'health',
          show(
            await health.health(),
            (h) => h
                .map((i) => '${i.level.name}: ${i.message}')
                .toList()
                .toString(),
          ),
        );
        for (final choices in [
          const RequestChoices(filter: RequestFilter.all),
          const RequestChoices(filter: RequestFilter.pending),
          const RequestChoices(filter: RequestFilter.processing),
          const RequestChoices(filter: RequestFilter.available),
          const RequestChoices(filter: RequestFilter.failed),
          const RequestChoices(
            filter: RequestFilter.all,
            kind: RequestKind.movie,
          ),
          const RequestChoices(
            filter: RequestFilter.all,
            kind: RequestKind.series,
          ),
          const RequestChoices(
            filter: RequestFilter.all,
            order: RequestOrder.oldest,
          ),
          const RequestChoices(
            filter: RequestFilter.all,
            sort: RequestSort.modified,
          ),
          const RequestChoices(
            filter: RequestFilter.all,
            owner: RequestOwner.mine,
          ),
        ]) {
          final query = choices.resolve(switch (await requests.session()) {
            Ok(:final value) => value,
            Err() => null,
          });
          final page = await requests.filtered(query);
          round.note(
            who,
            'requests ${query.filter.name}/${query.kind.name}/'
            '${query.sort.name}/${query.order.name}/${query.owner.name}',
            show(
              page,
              (p) =>
                  '${p.items.length} on page 1, more=${p.hasMore}: '
                  '${p.items.take(5).map(_request).join('; ')}',
            ),
          );
        }
      });
    }
  });
}
