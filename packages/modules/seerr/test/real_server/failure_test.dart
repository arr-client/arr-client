import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/board.dart';

import '../contract/support.dart' show valueOf;
import 'support.dart';

String _request(MediaRequest request) =>
    '#${request.id} ${request.titleRef.mediaType.name}/'
    '${request.titleRef.tmdbId} ${request.status.name} '
    '${request.availability.name} by=${request.requestedBy.name}';

String _notice(Notice notice) => switch (notice) {
  PendingRequestNotice(:final request) => 'pending ${_request(request)}',
  OwnRequestNotice(:final request, :final change) =>
    'own ${change.name} ${_request(request)}',
  FailedRequestNotice(:final request) => 'failed ${_request(request)}',
  SummaryNotice(:final count) => 'summary of $count',
  _ => notice.runtimeType.toString(),
};

void main() {
  late Config config;
  late Round round;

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

  Future<Seat> seat(String who, String account) async {
    final opened = await round.open(
      who,
      AuthKind.mediaServerAccount,
      jellyfin(account),
    );
    await opened.probe();
    return opened;
  }

  ActiveInstance active(Seat seat) => ActiveInstance(
    module: round.module,
    context: seat.context,
    isCurrent: () => true,
  );

  Future<void> radarrUp() async {
    final peek = Peek(
      config.map('radarr')['base']! as String,
      config.map('radarr')['key']! as String,
    );
    for (var i = 0; i < 60; i++) {
      try {
        await peek.get('/api/v3/system/status');
        return;
      } on Object {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    fail('Radarr did not come back');
  }

  group('failure', skip: phaseOff('failure'), () {
    test('a stopped Radarr, the failed list and the engine', () async {
      final boss = await seat('admin', 'admin');
      final who = await seat('member', 'member');
      final profile = (await round.profiles.profiles()).first.id;
      final bossActive = active(boss);
      final memberActive = active(who);
      final scope = ProfileScope(
        profileId: profile,
        instances: [bossActive, memberActive],
        isCurrent: () => true,
        log: round.log,
      );
      final engine = NotificationEngine(
        database: round.database,
        log: round.log,
      );
      round.note(
        'engine',
        'offered to the admin',
        engine.offered(bossActive).map((t) => t.name).toList().toString(),
      );
      for (final type in [
        NotificationEventType.pendingRequest,
        NotificationEventType.failedRequest,
      ]) {
        await engine.subscribe(bossActive, type);
      }
      await engine.subscribe(
        memberActive,
        NotificationEventType.ownRequestUpdate,
      );

      Future<void> check(String name) async {
        final clock = Stopwatch()..start();
        final notices = await engine.check(scope);
        round.note(
          'engine',
          name,
          '${notices.map(_notice).toList()} in ${clock.elapsedMilliseconds} ms',
        );
      }

      await check('first check, nothing changed');

      final movies = config.map('movies');
      final provider = who.provider<RequestProvider>();
      DiscoveryTitle title(int id) => DiscoveryTitle(
        tmdbId: id,
        mediaType: DiscoveryMediaType.movie,
        title: 'x',
        availability: Availability.unknown,
        availability4k: Availability.unknown,
      );
      final pendingId = valueOf(
        await provider.request(
          title(movies['notifyPending']! as int),
          is4k: false,
        ),
      ).id;
      final declineId = valueOf(
        await provider.request(
          title(movies['notifyDecline']! as int),
          is4k: false,
        ),
      ).id;
      await check('two requests by the member');
      await check('the same again');

      final manager = boss.provider<RequestProvider>();
      round.note(
        'admin',
        'approve',
        show(await manager.approve(pendingId), (s) => s.name),
      );
      round.note(
        'admin',
        'decline',
        show(await manager.decline(declineId), (s) => s.name),
      );
      await check('after an approval and a decline');
      await check('the same again');

      await container('stop', config.map('radarr')['container']! as String);
      final failing = valueOf(
        await manager.request(title(movies['failing']! as int), is4k: false),
      );
      round.note('admin', 'request while Radarr is stopped', _request(failing));
      var failedSeen = false;
      for (var i = 0; i < 20 && !failedSeen; i++) {
        await Future<void>.delayed(const Duration(seconds: 3));
        final failed = await manager.list(failedOnly: true);
        failedSeen =
            failed is Ok<ResultPage<MediaRequest>, ServiceFailure> &&
            failed.value.items.isNotEmpty;
        round.note(
          'admin',
          'failed list after ${(i + 1) * 3} s',
          show(failed, (page) => page.items.map(_request).toList().toString()),
        );
      }
      round.note(
        'admin',
        'the request itself',
        show(
          await manager.list(),
          (page) => page.items.take(3).map(_request).toList().toString(),
        ),
      );
      final board = boss.provider<RequestProvider>() as SeerrRequestBoard;
      round.note(
        'admin',
        'board while Radarr is down',
        show(
          await board.board(),
          (b) =>
              'pending=${b.counts.pending} processing=${b.counts.processing} '
              'available=${b.counts.available} declined=${b.counts.declined} '
              'failed=${b.counts.failed} unreachable='
              '${b.unreachable.map((u) => '${u.service} ${u.name}').toList()}',
        ),
      );
      round.note(
        'admin',
        'health while Radarr is down',
        show(
          await boss.provider<HealthProvider>().health(),
          (h) =>
              h.map((i) => '${i.level.name}: ${i.message}').toList().toString(),
        ),
      );
      await check('after the request failed');
      await check('the same again');

      await container('start', config.map('radarr')['container']! as String);
      await radarrUp();
      round.note(
        'admin',
        'retry',
        show(await manager.retry(failing.id), (s) => s.name),
      );
      await Future<void>.delayed(const Duration(seconds: 15));
      round.note(
        'admin',
        'failed list after the retry',
        show(
          await manager.list(failedOnly: true),
          (page) => page.items.map(_request).toList().toString(),
        ),
      );
      round.note(
        'admin',
        'board after the retry',
        show(
          await board.board(),
          (b) =>
              'pending=${b.counts.pending} processing=${b.counts.processing} '
              'failed=${b.counts.failed} unreachable=${b.unreachable.length}',
        ),
      );
      await check('after the retry');
      final peek = Peek(
        config.map('radarr')['base']! as String,
        config.map('radarr')['key']! as String,
      );
      final movieList = await peek.get('/api/v3/movie') as List<Object?>;
      round.note(
        'radarr',
        'movies after the retry',
        movieList
            .cast<Map<String, Object?>>()
            .map(
              (m) => '${m['title']} ${m['tmdbId']} monitored=${m['monitored']}',
            )
            .toList()
            .toString(),
      );
    });

    test('a stopped Sonarr and a stopped 4K Radarr as the board sees them', () async {
      final boss = await seat('admin', 'admin');
      final board = boss.provider<RequestProvider>() as SeerrRequestBoard;
      for (final name in ['radarr4k', 'sonarr']) {
        await container('stop', config.map(name)['container']! as String);
      }
      round.note(
        'admin',
        'board while the 4K Radarr and Sonarr are down',
        show(
          await board.board(),
          (b) =>
              'failed=${b.counts.failed} unreachable='
              '${b.unreachable.map((u) => '${u.service} ${u.name}').toList()}',
        ),
      );
      round.note(
        'admin',
        'health',
        show(
          await boss.provider<HealthProvider>().health(),
          (h) =>
              h.map((i) => '${i.level.name}: ${i.message}').toList().toString(),
        ),
      );
      for (final name in ['radarr4k', 'sonarr']) {
        await container('start', config.map(name)['container']! as String);
      }
      sleep(const Duration(seconds: 1));
    });
  });
}
