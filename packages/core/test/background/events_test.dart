library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../artwork/support.dart';
import 'support.dart';

void main() {
  setUpImages();

  late World world;
  late FakeServer server;
  late String id;

  setUp(() async {
    world = await World.start();
    server = FakeServer('series');
    id = await world.add(server);
  });

  Future<List<String>> check() async => described(await world.check());

  group('imported', () {
    setUp(() => world.subscribe(id, [NotificationEventType.imported]));

    test('notifies each import once', () async {
      final event = server.imported('One');

      final notices = await world.check();

      expect(described(notices), ['imported One']);
      final notice = notices.single as ImportedNotice;
      expect(notice.instanceId, id);
      expect(notice.event.id, event.id);
      expect(notice.event.itemRef, event.itemRef);
      expect(await check(), isEmpty);
      server.imported('Two');
      expect(await check(), ['imported Two']);
    });

    test('notifies an import of the same second as the last seen', () async {
      server.imported('One');
      expect(await check(), ['imported One']);

      server.imported('Two', sameSecond: true);

      expect(await check(), ['imported Two']);
      expect(await check(), isEmpty);
    });

    test('ignores other kinds of history event', () async {
      for (final type in HistoryEventType.values) {
        if (type != HistoryEventType.imported) server.record(type, type.name);
      }

      expect(await check(), isEmpty);
    });
  });

  group('download problems', () {
    setUp(() => world.subscribe(id, [NotificationEventType.downloadProblem]));

    test('are queue entries with a warning or an error', () async {
      server
        ..download(1, 'Fine', QueueSeverity.ok, downloadId: 'a')
        ..download(2, 'Odd', QueueSeverity.unknown, downloadId: 'b')
        ..download(3, 'Warned', QueueSeverity.warning, downloadId: 'c')
        ..download(4, 'Broken', QueueSeverity.error, downloadId: 'd')
        ..download(5, 'Unnamed', QueueSeverity.error);

      expect(
        await check(),
        unorderedEquals([
          'problem Warned',
          'problem Broken',
          'problem Unnamed',
        ]),
      );
      expect(await check(), isEmpty);
    });

    test('follow the shared rule, not the server severity', () async {
      server
        ..download(
          1,
          'Purple',
          QueueSeverity.warning,
          downloadId: 'a',
          messages: [],
        )
        ..download(
          2,
          'Failed',
          QueueSeverity.ok,
          downloadId: 'b',
          status: QueueStatus.failed,
        )
        ..download(
          3,
          'Stalled',
          QueueSeverity.ok,
          downloadId: 'c',
          status: QueueStatus.warning,
          messages: ['No connections'],
        )
        ..download(
          4,
          'Blocked',
          QueueSeverity.ok,
          downloadId: 'd',
          trackedState: TrackedState.importBlocked,
        )
        ..download(
          5,
          'Imported',
          QueueSeverity.error,
          downloadId: 'e',
          trackedState: TrackedState.imported,
        );

      expect(
        await check(),
        unorderedEquals([
          'problem Failed',
          'problem Stalled',
          'problem Blocked',
        ]),
      );
    });

    test('notify again when a stalled download then fails', () async {
      server.download(
        1,
        'Slow',
        QueueSeverity.ok,
        downloadId: 'a',
        status: QueueStatus.warning,
        messages: ['No connections'],
      );
      expect(await check(), ['problem Slow']);

      server.download(
        1,
        'Slow',
        QueueSeverity.ok,
        downloadId: 'a',
        status: QueueStatus.failed,
      );

      expect(await check(), ['problem Slow']);
    });

    test('name the movie of a queue entry, not the release', () async {
      server.download(
        1,
        'Dune.2021.1080p',
        QueueSeverity.error,
        downloadId: 'a',
        movie: const QueueMovie(title: 'Dune', year: 2021),
      );

      final notice = (await world.check()).single as DownloadProblemNotice;

      expect(notice.title, 'Dune.2021.1080p');
      expect(notice.subject, 'Dune (2021)');
      expect(notice.queueId, 1);
    });

    test('name the movie of a failure in the history', () async {
      server.failed('Gone.2020', downloadId: 'a', movieTitle: 'Gone');

      final notice = (await world.check()).single as DownloadProblemNotice;

      expect(notice.title, 'Gone.2020');
      expect(notice.subject, 'Gone');
    });

    test('name the author and book of a queue entry', () async {
      server.download(
        1,
        'A.Release.EPUB',
        QueueSeverity.error,
        downloadId: 'a',
        book: const QueueBook(title: 'A Book', author: 'An Author'),
      );

      final notice = (await world.check()).single as DownloadProblemNotice;

      expect(notice.title, 'A.Release.EPUB');
      expect(notice.subject, 'An Author - A Book');
    });

    test('name the author and book of a failure in the history', () async {
      server.record(
        HistoryEventType.failed,
        'A.Release.EPUB',
        downloadId: 'a',
        movieTitle: 'An Author - A Book',
        kind: MediaKind.book,
      );

      final notice = (await world.check()).single as DownloadProblemNotice;

      expect(notice.subject, 'An Author - A Book');
    });

    test('have no subject where the movie is not known', () async {
      server.failed('Gone', downloadId: 'a');

      final notice = (await world.check()).single as DownloadProblemNotice;

      expect(notice.subject, isNull);
    });

    test('are failures in the history', () async {
      server.failed('Gone', downloadId: 'a');

      final notice = (await world.check()).single as DownloadProblemNotice;

      expect(notice.instanceId, id);
      expect(notice.title, 'Gone');
      expect(notice.downloadId, 'a');
      expect(notice.itemRef, server.events.single.itemRef);
      expect(await check(), isEmpty);
    });

    test('notify one failure once from queue and history together', () async {
      server
        ..download(1, 'Broken', QueueSeverity.error, downloadId: 'a')
        ..failed('Broken', downloadId: 'a');

      expect(await check(), ['problem Broken']);
      expect(await check(), isEmpty);
    });

    test('read the lean queue, without the episodes of its entries', () async {
      server.download(1, 'Broken', QueueSeverity.error, downloadId: 'a');

      await check();

      expect(server.queueReadsWithEpisodes, isNotEmpty);
      expect(server.queueReadsWithEpisodes, everyElement(isFalse));
    });

    test('do not repeat a queue failure when the history has it', () async {
      server.download(1, 'Broken', QueueSeverity.error, downloadId: 'a');
      expect(await check(), ['problem Broken']);

      server.failed('Broken', downloadId: 'a');

      expect(await check(), isEmpty);
    });

    test('do not repeat it when it has left the queue by then', () async {
      server.download(1, 'Broken', QueueSeverity.error, downloadId: 'a');
      expect(await check(), ['problem Broken']);

      server.queue.clear();
      server.failed('Broken', downloadId: 'a');

      expect(await check(), isEmpty);
    });

    test('do not repeat a history failure the queue shows later', () async {
      server.failed('Broken', downloadId: 'a');
      expect(await check(), ['problem Broken']);

      server.download(1, 'Broken', QueueSeverity.error, downloadId: 'a');

      expect(await check(), isEmpty);
    });

    test('notify a download that fails again long after', () async {
      server.failed('Broken', downloadId: 'a');
      expect(await check(), ['problem Broken']);
      expect(await check(), isEmpty);
      expect(await check(), isEmpty);

      server.failed('Broken', downloadId: 'a');

      expect(await check(), ['problem Broken']);
    });

    test('count the entries of one download once', () async {
      server
        ..download(1, 'Pack', QueueSeverity.warning, downloadId: 'a')
        ..download(2, 'Pack', QueueSeverity.warning, downloadId: 'a');

      expect(await check(), ['problem Pack']);
    });

    test('notify again when a warning becomes an error', () async {
      server.download(1, 'Slow', QueueSeverity.warning, downloadId: 'a');
      expect(await check(), ['problem Slow']);

      server.download(1, 'Slow', QueueSeverity.error, downloadId: 'a');

      expect(await check(), ['problem Slow']);
      server.download(1, 'Slow', QueueSeverity.warning, downloadId: 'a');
      expect(await check(), isEmpty);
    });

    test('notify again after the condition cleared', () async {
      server.download(1, 'Slow', QueueSeverity.warning, downloadId: 'a');
      expect(await check(), ['problem Slow']);
      server.download(1, 'Slow', QueueSeverity.ok, downloadId: 'a');
      expect(await check(), isEmpty);

      server.download(1, 'Slow', QueueSeverity.warning, downloadId: 'a');

      expect(await check(), ['problem Slow']);
    });

    test('are not cleared by a history that could not be read', () async {
      server.download(1, 'Broken', QueueSeverity.error, downloadId: 'a');
      expect(await check(), ['problem Broken']);
      server
        ..queue.clear()
        ..failed('Broken', downloadId: 'a')
        ..failing.addAll([historyRead, eventsSinceRead]);
      expect(await check(), isEmpty);

      server.comeUp();

      expect(await check(), isEmpty);
    });

    test('are not cleared by a queue that could not be read', () async {
      server.download(1, 'Slow', QueueSeverity.warning, downloadId: 'a');
      expect(await check(), ['problem Slow']);
      server.failing.add(queueRead);
      expect(await check(), isEmpty);

      server.comeUp();

      expect(await check(), isEmpty);
    });
  });

  group('health', () {
    setUp(() => world.subscribe(id, [NotificationEventType.healthIssue]));

    test('notifies a new warning or error once', () async {
      server.health([
        ('Disk', 'low', HealthLevel.warning),
        ('Indexer', 'down', HealthLevel.error),
      ]);

      final notices = await world.check();

      expect(
        described(notices),
        unorderedEquals(['health low warning', 'health down error']),
      );
      expect(notices.map((notice) => notice.instanceId), [id, id]);
      expect(await check(), isEmpty);
    });

    test('ignores notices and levels the app does not know', () async {
      server.health([
        ('Update', 'available', HealthLevel.notice),
        ('Odd', 'strange', HealthLevel.unknown),
      ]);

      expect(await check(), isEmpty);
    });

    test('tells problems apart by source and message', () async {
      server.health([('Disk', 'low', HealthLevel.warning)]);
      await world.check();

      server.health([
        ('Disk', 'low', HealthLevel.warning),
        ('Disk', 'failing', HealthLevel.warning),
        ('Cache', 'low', HealthLevel.warning),
      ]);

      expect(
        await check(),
        unorderedEquals(['health failing warning', 'health low warning']),
      );
    });

    test('notifies each time a warning worsens to an error', () async {
      server.health([('Disk', 'low', HealthLevel.warning)]);
      expect(await check(), ['health low warning']);
      server.health([('Disk', 'low', HealthLevel.error)]);
      expect(await check(), ['health low error']);
      expect(await check(), isEmpty);

      server.health([('Disk', 'low', HealthLevel.warning)]);
      expect(await check(), isEmpty);

      server.health([('Disk', 'low', HealthLevel.error)]);
      expect(await check(), ['health low error']);
    });

    test('notifies again after the problem cleared', () async {
      server.health([('Disk', 'low', HealthLevel.warning)]);
      expect(await check(), ['health low warning']);
      server.health([]);
      expect(await check(), isEmpty);

      server.health([('Disk', 'low', HealthLevel.warning)]);

      expect(await check(), ['health low warning']);
    });

    test('is not cleared by a read that failed', () async {
      server.health([('Disk', 'low', HealthLevel.warning)]);
      expect(await check(), ['health low warning']);
      server.failing.add(healthRead);
      expect(await check(), isEmpty);

      server.comeUp();

      expect(await check(), isEmpty);
    });
  });

  group('requests', () {
    late FakeServer requests;
    late String requestsId;

    setUp(() async {
      requests = FakeServer('requests');
      requestsId = await world.add(requests, serviceType: 'requests');
    });

    group('pending', () {
      setUp(() async {
        requests.request(1);
        await world.subscribe(requestsId, [
          NotificationEventType.pendingRequest,
        ]);
      });

      test('notifies a new pending request once', () async {
        expect(await check(), isEmpty);
        requests.request(2);

        final notice = (await world.check()).single as PendingRequestNotice;

        expect(notice.instanceId, requestsId);
        expect(notice.request.id, 2);
        expect(await check(), isEmpty);
      });

      test('ignores a new request that is not pending', () async {
        requests
          ..request(2, status: RequestStatus.approved)
          ..request(3, status: RequestStatus.declined);

        expect(await check(), isEmpty);
      });

      test('keeps what it knew when the list cannot be read', () async {
        requests.failing.add(requestsRead);
        expect(await check(), isEmpty);
        requests.comeUp();
        requests.request(2);

        expect(await check(), ['pending 2']);
      });
    });

    group('failed', () {
      final stamp = DateTime.utc(2026, 12, 12, 7, 24, 23);

      Future<void> subscribe() =>
          world.subscribe(requestsId, [NotificationEventType.failedRequest]);

      test('notifies a request that fails, once', () async {
        requests.request(1, status: RequestStatus.approved, updatedAt: stamp);
        await subscribe();
        expect(await check(), isEmpty);

        requests.request(1, status: RequestStatus.failed, updatedAt: stamp);

        final notice = (await world.check()).single as FailedRequestNotice;
        expect(notice.instanceId, requestsId);
        expect(notice.request.id, 1);
        expect(await check(), isEmpty);
        expect(await check(), isEmpty);
      });

      test('does not notify what had failed before it was turned on', () async {
        requests.request(1, status: RequestStatus.failed, updatedAt: stamp);
        await subscribe();

        expect(await check(), isEmpty);
      });

      test('ignores every status but failed', () async {
        await subscribe();
        for (final (id, status) in [
          (1, RequestStatus.pending),
          (2, RequestStatus.approved),
          (3, RequestStatus.declined),
          (4, RequestStatus.completed),
          (5, RequestStatus.unknown),
        ]) {
          requests.request(id, status: status, updatedAt: stamp);
        }

        expect(await check(), isEmpty);
      });

      test('ignores every status but failed from a server that answers '
          'every status to the failed filter', () async {
        requests.answersEveryStatusToFailedOnly = true;
        await subscribe();
        for (final (id, status) in [
          (1, RequestStatus.pending),
          (2, RequestStatus.approved),
          (3, RequestStatus.declined),
          (4, RequestStatus.completed),
          (5, RequestStatus.unknown),
        ]) {
          requests.request(id, status: status, updatedAt: stamp);
        }
        requests.request(6, status: RequestStatus.failed, updatedAt: stamp);

        expect(await check(), ['failed 6']);
      });

      test('tells again of one retried that failed again', () async {
        await subscribe();
        requests.request(1, status: RequestStatus.failed, updatedAt: stamp);
        expect(await check(), ['failed 1']);

        requests.request(1, status: RequestStatus.approved, updatedAt: stamp);
        expect(await check(), isEmpty);
        requests.request(
          1,
          status: RequestStatus.failed,
          updatedAt: stamp.add(const Duration(minutes: 20)),
        );

        expect(await check(), ['failed 1']);
        expect(await check(), isEmpty);
      });

      test(
        'tells again of one retried and failed between two checks',
        () async {
          await subscribe();
          requests.request(1, status: RequestStatus.failed, updatedAt: stamp);
          expect(await check(), ['failed 1']);

          requests.request(
            1,
            status: RequestStatus.failed,
            updatedAt: stamp.add(const Duration(minutes: 5)),
          );

          expect(await check(), ['failed 1']);
        },
      );

      test('does not tell twice of one that stays failed, for a new engine '
          'over the same database as after a restart', () async {
        await subscribe();
        requests.request(1, status: RequestStatus.failed, updatedAt: stamp);
        expect(await check(), ['failed 1']);

        expect(
          await NotificationEngine(
            database: world.database,
            log: world.log,
          ).check(world.registry.scope!),
          isEmpty,
        );
      });

      test('keeps what it knew when the list cannot be read', () async {
        await subscribe();
        requests.request(1, status: RequestStatus.failed, updatedAt: stamp);
        expect(await check(), ['failed 1']);
        requests.failing.add(requestsRead);
        expect(await check(), isEmpty);
        requests.comeUp();

        expect(await check(), isEmpty);
        requests.request(2, status: RequestStatus.failed, updatedAt: stamp);
        expect(await check(), ['failed 2']);
      });

      test('asks only for the failed ones, one read for each page', () async {
        requests.requestPageSize = 2;
        await subscribe();
        for (var id = 1; id <= 5; id++) {
          requests.request(id, status: RequestStatus.failed, updatedAt: stamp);
        }
        requests.request(9, updatedAt: stamp);
        requests.reads.clear();

        expect(await check(), hasLength(5));
        expect(requests.reads, List.filled(3, requestsRead));
      });

      test('shares nothing with the other two request switches', () async {
        await world.subscribe(requestsId, [
          NotificationEventType.pendingRequest,
          NotificationEventType.failedRequest,
        ]);
        requests.request(2, status: RequestStatus.failed, updatedAt: stamp);

        expect(await check(), ['failed 2']);
      });
    });

    group('of the user', () {
      Future<void> subscribe() =>
          world.subscribe(requestsId, [NotificationEventType.ownRequestUpdate]);

      for (final status in [RequestStatus.approved, RequestStatus.declined]) {
        test('notify once when ${status.name}', () async {
          requests.request(1, by: me);
          await subscribe();
          requests.request(1, by: me, status: status);

          final notice = (await world.check()).single as OwnRequestNotice;

          expect(notice.instanceId, requestsId);
          expect(notice.request.status, status);
          expect(await check(), isEmpty);
        });
      }

      test('notify when partly available and when available', () async {
        requests.request(1, by: me, status: RequestStatus.approved);
        await subscribe();
        requests.request(
          1,
          by: me,
          status: RequestStatus.approved,
          availability: Availability.processing,
        );
        expect(await check(), isEmpty);
        requests.request(
          1,
          by: me,
          status: RequestStatus.approved,
          availability: Availability.partial,
        );
        expect(await check(), ['own 1 approved partial']);

        requests.request(
          1,
          by: me,
          status: RequestStatus.completed,
          availability: Availability.available,
        );

        expect(await check(), ['own 1 completed available']);
        expect(await check(), isEmpty);
      });

      test('notify once when approved and available at once', () async {
        requests.request(1, by: me);
        await subscribe();

        requests.request(
          1,
          by: me,
          status: RequestStatus.approved,
          availability: Availability.available,
        );

        expect(await check(), ['own 1 approved available']);
      });

      Future<List<(int, RequestChange)>> changes() async => [
        for (final notice in await world.check())
          if (notice case OwnRequestNotice(:final request, :final change))
            (request.id, change),
      ];

      void more(RequestStatus status) => requests.request(
        1,
        by: me,
        status: status,
        availability: Availability.partial,
      );

      test('say nothing of a new one still pending, however much of the title '
          'is there', () async {
        await subscribe();

        more(RequestStatus.pending);
        requests.request(2, by: me, availability: Availability.available);

        expect(await changes(), isEmpty);
      });

      for (final (status, change) in [
        (RequestStatus.approved, RequestChange.approved),
        (RequestStatus.declined, RequestChange.declined),
      ]) {
        test('tell that one for more of a partly available series was '
            '${status.name}', () async {
          await subscribe();
          more(RequestStatus.pending);
          expect(await changes(), isEmpty);

          more(status);

          expect(await changes(), [(1, change)]);
          expect(await changes(), isEmpty);
        });

        test('tell the same of one ${status.name} before it was first '
            'seen', () async {
          await subscribe();

          more(status);

          expect(await changes(), [(1, change)]);
        });
      }

      test('tell what became available', () async {
        more(RequestStatus.approved);
        requests.request(2, by: me, status: RequestStatus.approved);
        await subscribe();

        requests
          ..request(
            1,
            by: me,
            status: RequestStatus.completed,
            availability: Availability.available,
          )
          ..request(
            2,
            by: me,
            status: RequestStatus.approved,
            availability: Availability.partial,
          );

        expect(
          await changes(),
          unorderedEquals([
            (1, RequestChange.available),
            (2, RequestChange.partlyAvailable),
          ]),
        );
      });

      test('tell what became available before it was first seen', () async {
        await subscribe();

        more(RequestStatus.completed);
        requests.request(
          2,
          by: me,
          status: RequestStatus.approved,
          availability: Availability.available,
        );

        expect(
          await changes(),
          unorderedEquals([
            (1, RequestChange.completed),
            (2, RequestChange.available),
          ]),
        );
        expect(await changes(), isEmpty);
      });

      for (final (status, availability) in [
        (RequestStatus.pending, Availability.partial),
        (RequestStatus.approved, Availability.partial),
        (RequestStatus.pending, Availability.unknown),
        (RequestStatus.approved, Availability.processing),
      ]) {
        test('tell once that one ${status.name} on a '
            '${availability.name} series was completed', () async {
          requests.request(
            1,
            by: me,
            status: status,
            availability: availability,
          );
          await subscribe();

          more(RequestStatus.completed);

          expect(await changes(), [(1, RequestChange.completed)]);
          expect(await changes(), isEmpty);
        });
      }

      void completed(Availability availability) => requests.request(
        1,
        by: me,
        status: RequestStatus.completed,
        availability: availability,
      );

      test('tell once when the rest of the series of a completed one '
          'arrives', () async {
        more(RequestStatus.approved);
        await subscribe();
        more(RequestStatus.completed);
        expect(await changes(), [(1, RequestChange.completed)]);

        completed(Availability.available);

        expect(await changes(), [(1, RequestChange.available)]);
        expect(await changes(), isEmpty);
      });

      test('tell the same of one completed before the baseline', () async {
        more(RequestStatus.completed);
        await subscribe();
        expect(await changes(), isEmpty);

        completed(Availability.available);

        expect(await changes(), [(1, RequestChange.available)]);
      });

      for (final less in [
        Availability.partial,
        Availability.processing,
        Availability.deleted,
      ]) {
        test('do not tell twice that a completed one is available, with '
            '${less.name} in between', () async {
          more(RequestStatus.approved);
          await subscribe();
          completed(Availability.available);
          expect(await changes(), [(1, RequestChange.available)]);

          completed(less);
          expect(await changes(), isEmpty);
          completed(Availability.available);

          expect(await changes(), isEmpty);
        });
      }

      test('do not tell of a completed one as partly available after its '
          'completion', () async {
        more(RequestStatus.approved);
        await subscribe();
        more(RequestStatus.completed);
        expect(await changes(), [(1, RequestChange.completed)]);

        completed(Availability.processing);
        expect(await changes(), isEmpty);
        completed(Availability.partial);
        expect(await changes(), isEmpty);

        completed(Availability.available);
        expect(await changes(), [(1, RequestChange.available)]);
      });

      test('say nothing of a completion after the whole title was told '
          'available', () async {
        requests.request(1, by: me);
        await subscribe();
        requests.request(
          1,
          by: me,
          status: RequestStatus.approved,
          availability: Availability.available,
        );
        expect(await changes(), [(1, RequestChange.available)]);

        more(RequestStatus.completed);
        expect(await changes(), isEmpty);
        completed(Availability.available);

        expect(await changes(), isEmpty);
      });

      test('tell a refusal over what else changed with it', () async {
        requests.request(1, by: me);
        await subscribe();

        more(RequestStatus.declined);

        expect(await changes(), [(1, RequestChange.declined)]);
      });

      test('say nothing of what was so already', () async {
        requests.request(
          1,
          by: me,
          status: RequestStatus.approved,
          availability: Availability.available,
        );
        await subscribe();

        expect(await check(), isEmpty);
      });

      test('say nothing of requests of others', () async {
        requests.request(1);
        await subscribe();

        requests.request(
          1,
          status: RequestStatus.approved,
          availability: Availability.available,
        );

        expect(await check(), isEmpty);
      });

      test('are found on later pages of the list', () async {
        requests
          ..requestPageSize = 2
          ..request(1, by: me)
          ..request(2)
          ..request(3);
        await subscribe();

        requests.request(1, by: me, status: RequestStatus.approved);

        expect(await check(), ['own 1 approved unknown']);
      });

      test('wait while the user cannot be told apart', () async {
        requests.request(1, by: me);
        await subscribe();
        requests.request(1, by: me, status: RequestStatus.approved);
        requests.failing.add(sessionRead);
        final meanwhile = await check();

        requests.comeUp();

        expect([...meanwhile, ...await check()], ['own 1 approved unknown']);
      });
    });
  });
}
