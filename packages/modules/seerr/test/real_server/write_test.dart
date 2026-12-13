import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/board.dart';
import 'package:seerr/src/adapters/destinations.dart';
import 'package:seerr/src/adapters/requests.dart';

import '../contract/support.dart' show valueOf;
import 'support.dart';

String _request(MediaRequest request) =>
    '#${request.id} ${request.titleRef.mediaType.name}/'
    '${request.titleRef.tmdbId} ${request.status.name} '
    '${request.availability.name} 4k=${request.is4k} '
    'by=${request.requestedBy.name} seasons=${request.seasons} '
    'fetches=${request.fetches.length}';

String _issue(Issue issue) =>
    '#${issue.id} ${issue.type.name} ${issue.status.name} '
    '${issue.mediaRef.mediaType.name}/${issue.mediaRef.tmdbId} '
    '"${issue.title}" by ${issue.createdBy.name} '
    'comments=${issue.comments.map((c) => '${c.author.name}: ${c.message}').toList()}';

void main() {
  late Config config;
  late Round round;
  final ids = <String, int>{};

  setUpAll(() {
    if (enabled) config = Config.load();
  });

  setUp(() async {
    if (enabled) round = await Round.start(config);
  });

  Credential jellyfin(String key) => Credential(
    username: config.map(key)['username']! as String,
    password: config.map(key)['password']! as String,
  );

  Future<Seat> seat(String who, AuthKind kind, Credential credential) async {
    final opened = await round.open(who, kind, credential);
    await opened.probe();
    return opened;
  }

  Future<Seat> admin() =>
      seat('admin', AuthKind.mediaServerAccount, jellyfin('admin'));

  Future<Seat> member() =>
      seat('member', AuthKind.mediaServerAccount, jellyfin('member'));

  Future<Seat> member2() =>
      seat('member2', AuthKind.mediaServerAccount, jellyfin('member2'));

  Future<Seat> local() => seat(
    'local',
    AuthKind.userPassword,
    Credential(
      username: config.map('local')['email']! as String,
      password: config.map('local')['password']! as String,
    ),
  );

  RequestProvider requests(Seat seat) => seat.provider<RequestProvider>();

  Future<DiscoveryTitle> movie(Seat seat, int id) async => valueOf(
    await seat.provider<DiscoveryProvider>().detail(
      DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: id),
    ),
  );

  Future<DiscoveryTitle> series(Seat seat, int id) async => valueOf(
    await seat.provider<DiscoveryProvider>().detail(
      DiscoveryRef(mediaType: DiscoveryMediaType.series, tmdbId: id),
    ),
  );

  Set<ServicePermission> permissionsOf(Seat seat) =>
      seat.probed!.session!.permissions;

  Future<void> send(
    Seat seat,
    String name,
    DiscoveryTitle title, {
    required bool is4k,
    List<int> seasons = const [],
    Destination? destination,
    String? remember,
  }) async {
    final provider = requests(seat) as SeerrRequestAdapter;
    final plan = title.requestPlan(permissionsOf(seat), is4k: is4k);
    final block = title.requestBlock(permissionsOf(seat), is4k: is4k);
    final events = <String>[];
    final listening = provider.sends.listen(
      (event) => events.add('sending=${event.sending}'),
    );
    final result = await provider.request(
      title,
      is4k: is4k,
      seasons: seasons,
      destination: destination,
    );
    await Future<void>.delayed(Duration.zero);
    await listening.cancel();
    if (result case Ok(:final value) when remember != null) {
      ids[remember] = value.id;
    }
    round.note(
      seat.who,
      name,
      'form said plan=${plan.name} block=${block?.name}; server: '
      '${show(result, _request)}; sends=$events',
    );
  }

  group('requests', skip: phaseOff('requests'), () {
    test('a member requests: a movie, again, a series, a 4K movie', () async {
      final who = await member();
      final movies = config.map('movies');
      final shows = config.map('series');
      await send(
        who,
        'movie, pending',
        await movie(who, movies['memberPending']! as int),
        is4k: false,
        remember: 'memberMovie',
      );
      await send(
        who,
        'the same movie again',
        await movie(who, movies['memberPending']! as int),
        is4k: false,
      );
      await send(
        who,
        'series seasons 1 and 2',
        await series(who, shows['memberPending']! as int),
        is4k: false,
        seasons: [1, 2],
        remember: 'memberSeries',
      );
      await send(
        who,
        '4K movie',
        await movie(who, movies['member4k']! as int),
        is4k: true,
        remember: 'member4k',
      );
      await send(
        who,
        'the same movie, standard',
        await movie(who, movies['member4k']! as int),
        is4k: false,
        remember: 'memberStandardOfFourK',
      );
    });

    test(
      'a member without the 4K permission, a member of another kind',
      () async {
        final who = await member2();
        final movies = config.map('movies');
        await send(
          who,
          '4K movie sent anyway',
          await movie(who, movies['admin4k']! as int),
          is4k: true,
        );
        await send(
          who,
          'a movie that another member asked for',
          await movie(who, movies['memberPending']! as int),
          is4k: false,
        );
      },
    );

    test('an administrator requests and what the servers did', () async {
      final who = await admin();
      final movies = config.map('movies');
      final shows = config.map('series');
      await send(
        who,
        'movie, approved at once',
        await movie(who, movies['adminAuto']! as int),
        is4k: false,
        remember: 'adminMovie',
      );
      final destinations = SeerrDestinationAdapter(who.context);
      final servers = valueOf(
        await destinations.servers(DiscoveryMediaType.movie, is4k: false),
      );
      round.note(
        'admin',
        'destinations offered',
        servers.map((s) => '${s.id} ${s.name}').join(', '),
      );
      await send(
        who,
        'movie, a chosen server and the HD-720p profile',
        await movie(who, movies['adminChosen']! as int),
        is4k: false,
        destination: Destination(serverId: servers.first.id, profileId: 3),
        remember: 'adminChosen',
      );
      await send(
        who,
        '4K movie',
        await movie(who, movies['admin4k']! as int),
        is4k: true,
        remember: 'admin4k',
      );
      await send(
        who,
        'series season 1, approved at once',
        await series(who, shows['adminAuto']! as int),
        is4k: false,
        seasons: [1],
        remember: 'adminSeries',
      );
      await send(
        who,
        'series with no season',
        await series(who, shows['adminAuto']! as int),
        is4k: false,
      );
    });

    test('what Radarr and Sonarr hold', () async {
      await Future<void>.delayed(const Duration(seconds: 15));
      for (final name in ['radarr', 'radarr4k', 'sonarr']) {
        final peek = Peek(
          config.map(name)['base']! as String,
          config.map(name)['key']! as String,
        );
        if (name == 'sonarr') {
          final all = await peek.get('/api/v3/series') as List<Object?>;
          for (final entry in all.cast<Map<String, Object?>>()) {
            round.note(
              'sonarr',
              'series',
              '${entry['title']} monitored=${entry['monitored']} '
                  'profile=${entry['qualityProfileId']} path=${entry['path']} '
                  'seasons=${(entry['seasons']! as List<Object?>).cast<Map<String, Object?>>().map((s) => '${s['seasonNumber']}:${s['monitored']}').join(',')} '
                  'tvdb=${entry['tvdbId']}',
            );
          }
        } else {
          final all = await peek.get('/api/v3/movie') as List<Object?>;
          for (final entry in all.cast<Map<String, Object?>>()) {
            round.note(
              name,
              'movie',
              '${entry['title']} tmdb=${entry['tmdbId']} '
                  'monitored=${entry['monitored']} '
                  'profile=${entry['qualityProfileId']} '
                  'path=${entry['path']} '
                  'availability=${entry['minimumAvailability']}',
            );
          }
        }
        final commands = await peek.get('/api/v3/command') as List<Object?>;
        round.note(
          name,
          'commands',
          commands
              .cast<Map<String, Object?>>()
              .map((c) => '${c['name']}:${c['status']}')
              .toList()
              .toString(),
        );
      }
    });

    test('the lists and the board after the requests', () async {
      for (final who in [await admin(), await member(), await local()]) {
        final provider = requests(who) as SeerrRequestBoard;
        for (final (name, pendingOnly, own, failed) in [
          ('all', false, false, false),
          ('pending', true, false, false),
          ('own', false, true, false),
          ('failed', false, false, true),
        ]) {
          round.note(
            who.who,
            'list $name',
            show(
              await provider.list(
                pendingOnly: pendingOnly,
                ownOnly: own,
                failedOnly: failed,
              ),
              (page) =>
                  '${page.items.length}: ${page.items.map(_request).join('; ')}',
            ),
          );
        }
        round.note(
          who.who,
          'board',
          show(
            await provider.board(),
            (b) =>
                'scope=${b.scope.name} pending=${b.counts.pending} '
                'processing=${b.counts.processing} '
                'available=${b.counts.available} '
                'declined=${b.counts.declined} failed=${b.counts.failed}',
          ),
        );
        final counts = await who.context.http.send(
          ServiceRequest(HttpMethod.get, 'api/v1/request/count'),
        );
        round.note(who.who, 'request/count (raw)', switch (counts) {
          Ok(:final value) => value.text,
          Err() => 'refused',
        });
      }
    });

    test('approve, decline, retry, delete', () async {
      final boss = await admin();
      final who = await member();
      final other = await member2();
      final provider = requests(boss);
      final memberProvider = requests(who);

      round.note(
        'member',
        'approve own request',
        show(await memberProvider.approve(ids['memberMovie']!), (s) => s.name),
      );
      round.note(
        'member2',
        'delete another member request',
        show(
          await requests(other).delete(ids['memberMovie']!),
          (_) => 'deleted',
        ),
      );
      round.note(
        'admin',
        'approve the pending movie',
        show(await provider.approve(ids['memberMovie']!), (s) => s.name),
      );
      round.note(
        'admin',
        'approve it again',
        show(await provider.approve(ids['memberMovie']!), (s) => s.name),
      );
      round.note(
        'admin',
        'decline an approved request',
        show(await provider.decline(ids['memberMovie']!), (s) => s.name),
      );
      round.note(
        'admin',
        'decline the pending series',
        show(await provider.decline(ids['memberSeries']!), (s) => s.name),
      );
      round.note(
        'admin',
        'approve a declined request',
        show(await provider.approve(ids['memberSeries']!), (s) => s.name),
      );
      round.note(
        'admin',
        'retry a request that has not failed',
        show(await provider.retry(ids['adminMovie']!), (s) => s.name),
      );
      round.note(
        'member',
        'delete own pending 4K request',
        show(await memberProvider.delete(ids['member4k']!), (_) => 'deleted'),
      );
      round.note(
        'admin',
        'delete an approved request',
        show(await provider.delete(ids['adminChosen']!), (_) => 'deleted'),
      );
      round.note(
        'admin',
        'delete it again',
        show(await provider.delete(ids['adminChosen']!), (_) => 'deleted'),
      );
      round.note(
        'admin',
        'approve a request that does not exist',
        show(await provider.approve(99999), (s) => s.name),
      );
    });

    test('quota of the local account', () async {
      final who = await local();
      final movies = config.map('movies');
      await send(
        who,
        'first movie of a quota of one',
        await movie(who, movies['quotaSecond']! as int),
        is4k: false,
        remember: 'quotaFirst',
      );
      round.note(
        'local',
        'quota after one',
        show(
          await requests(who).quota(),
          (q) =>
              'movies ${q.movies?.used}/${q.movies?.limit}/${q.movies?.days}',
        ),
      );
      await send(
        who,
        'second movie over the quota',
        await movie(who, movies['memberPending']! as int),
        is4k: false,
      );
      await send(
        who,
        'second movie, another one, over the quota',
        await movie(who, movies['member4k']! as int),
        is4k: false,
      );
    });
  });

  group('manage', skip: phaseOff('manage'), () {
    test('what each answer is on a fresh request', () async {
      final boss = await admin();
      final who = await member();
      final other = await member2();
      final movies = config.map('movies');
      final asking = requests(who) as SeerrRequestAdapter;
      Future<int> fresh(String key) async {
        final result = await asking.request(
          await movie(who, movies[key]! as int),
          is4k: false,
        );
        return valueOf(result).id;
      }

      final manager = requests(boss);

      final approved = await fresh('manageA');
      round.note(
        'admin',
        'approve a pending request',
        show(await manager.approve(approved), (s) => s.name),
      );
      round.note(
        'admin',
        'approve it again',
        show(await manager.approve(approved), (s) => s.name),
      );
      round.note(
        'admin',
        'decline an approved request',
        show(await manager.decline(approved), (s) => s.name),
      );
      round.note(
        'admin',
        'retry an approved request that has not failed',
        show(await manager.retry(approved), (s) => s.name),
      );

      final declined = await fresh('manageB');
      round.note(
        'admin',
        'decline a pending request',
        show(await manager.decline(declined), (s) => s.name),
      );
      round.note(
        'admin',
        'decline it again',
        show(await manager.decline(declined), (s) => s.name),
      );
      round.note(
        'admin',
        'approve a declined request',
        show(await manager.approve(declined), (s) => s.name),
      );
      round.note(
        'admin',
        'retry a declined request',
        show(await manager.retry(declined), (s) => s.name),
      );

      final foreign = await fresh('manageC');
      round.note(
        'member2',
        'delete a pending request of another member',
        show(await requests(other).delete(foreign), (_) => 'deleted'),
      );
      round.note(
        'member2',
        'approve a pending request of another member',
        show(await requests(other).approve(foreign), (s) => s.name),
      );
      round.note(
        'member2',
        'decline a pending request of another member',
        show(await requests(other).decline(foreign), (s) => s.name),
      );

      final own = await fresh('manageD');
      round.note(
        'member',
        'delete own pending request',
        show(await asking.delete(own), (_) => 'deleted'),
      );
      round.note(
        'member',
        'delete it again',
        show(await asking.delete(own), (_) => 'deleted'),
      );
      round.note(
        'member',
        'delete an approved own request',
        show(await asking.delete(approved), (_) => 'deleted'),
      );
      round.note(
        'admin',
        'the requests after',
        show(
          await manager.list(),
          (page) => page.items.take(6).map(_request).join('; '),
        ),
      );
    });
  });

  group('issues', skip: phaseOff('issues'), () {
    test('report, comment, resolve and reopen', () async {
      final boss = await admin();
      final who = await member();
      final other = await member2();
      final movies = config.map('movies');
      final title = await movie(who, movies['adminAuto']! as int);
      round.note(
        'member',
        'media id of the title',
        'mediaId=${title.mediaId} permissions=${names(permissionsOf(who))}',
      );
      final provider = requests(who);
      final created = await provider.reportIssue(
        title,
        IssueType.video,
        'The picture freezes',
      );
      round.note('member', 'report', show(created, _issue));
      final id = switch (created) {
        Ok(:final value) => value.id,
        Err() => fail('no issue'),
      };
      round.note(
        'member',
        'report with an empty message',
        show(await provider.reportIssue(title, IssueType.audio, '  '), _issue),
      );
      round.note(
        'member2',
        'report without the permission',
        show(
          await requests(other).reportIssue(
            await movie(other, movies['adminAuto']! as int),
            IssueType.other,
            'Not allowed',
          ),
          _issue,
        ),
      );
      round.note(
        'member',
        'comment',
        show(
          await provider.comment(id, 'It happens at the start'),
          (_) => 'sent',
        ),
      );
      round.note(
        'admin',
        'comment',
        show(
          await requests(boss).comment(id, 'Looking into it'),
          (_) => 'sent',
        ),
      );
      round.note(
        'member',
        'resolve own issue',
        show(
          await provider.setIssueStatus(id, IssueStatus.resolved),
          (_) => 'done',
        ),
      );
      round.note(
        'admin',
        'resolve',
        show(
          await requests(boss).setIssueStatus(id, IssueStatus.resolved),
          (_) => 'done',
        ),
      );
      round.note(
        'admin',
        'issue after resolving',
        show(await requests(boss).issueDetail(id), _issue),
      );
      round.note(
        'admin',
        'reopen',
        show(
          await requests(boss).setIssueStatus(id, IssueStatus.open),
          (_) => 'done',
        ),
      );
      round.note(
        'admin',
        'issue list',
        show(
          await requests(boss).issues(),
          (page) => page.items.map(_issue).join(' | '),
        ),
      );
      round.note(
        'member',
        'issue list',
        show(
          await provider.issues(),
          (page) => page.items.map(_issue).join(' | '),
        ),
      );
      round.note(
        'member2',
        'issue list',
        show(
          await requests(other).issues(),
          (page) => page.items.map(_issue).join(' | '),
        ),
      );
      round.note(
        'admin',
        'issue that does not exist',
        show(await requests(boss).issueDetail(99999), _issue),
      );
      round.note(
        'admin',
        'comment on an issue that does not exist',
        show(await requests(boss).comment(99999, 'Hello'), (_) => 'sent'),
      );
    });
  });
}
