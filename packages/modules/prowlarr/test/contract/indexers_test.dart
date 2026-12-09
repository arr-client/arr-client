import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Matcher _moment(Object? wire) => isA<DateTime>().having(
  (time) => time.isAtSameMomentAs(DateTime.parse(wire! as String)),
  'is the recorded moment',
  isTrue,
);

void main() {
  group('indexers', () {
    test('reads the indexers and their status', () async {
      final harness = Harness();

      await succeed(harness.indexers.indexers());

      expect(
        harness.server.sent,
        unorderedEquals(['GET indexer', 'GET indexerstatus']),
      );
      for (final request in harness.server.requests) {
        expect(request.query, isEmpty);
        expect(request.body, isNull);
      }
    });

    test('read whether an indexer supports pages', () async {
      final wire = records(fixture('indexer'));
      final harness = Harness();

      final found = await succeed(harness.indexers.indexers());

      expect(
        found.map((indexer) => indexer.supportsPagination),
        wire.map((record) => record['supportsPagination'] == true),
      );
      expect(found.every((indexer) => indexer.supportsPagination), isTrue);
    });

    test('are not taken to support pages when the server says no', () async {
      final wire = records(fixture('indexer_paging'));
      wire[0]['supportsPagination'] = false;
      wire[1].remove('supportsPagination');
      final harness = Harness();
      harness.server.routes['GET indexer'] = jsonAnswer(wire);

      final found = await succeed(harness.indexers.indexers());

      expect(found.map((indexer) => indexer.supportsPagination), [
        false,
        false,
      ]);
    });

    test('read the privacy, priority and what they serve', () async {
      final wire = records(fixture('indexer'));
      final found = await succeed(Harness().indexers.indexers());

      expect(found.map((indexer) => indexer.privacy), [
        IndexerPrivacy.private,
        IndexerPrivacy.private,
      ]);
      expect(
        found.map((indexer) => indexer.priority),
        wire.map((record) => record['priority']).toList().cast<int>(),
      );
      expect(found.map((indexer) => indexer.content), [
        {IndexerContent.movies, IndexerContent.tv},
        {IndexerContent.movies, IndexerContent.tv},
      ]);
    });

    test('read each privacy, and what is not known', () async {
      final wire = records(fixture('indexer'));
      wire[0]['privacy'] = 'public';
      wire[1]['privacy'] = 'semiPrivate';
      final harness = Harness();
      harness.server.routes['GET indexer'] = jsonAnswer(wire);
      expect(
        (await succeed(harness.indexers.indexers())).map((i) => i.privacy),
        [IndexerPrivacy.public, IndexerPrivacy.semiPrivate],
      );

      wire[0]['privacy'] = 'somethingNew';
      wire[1].remove('privacy');
      wire[0]['priority'] = '25';
      wire[1].remove('priority');
      harness.server.routes['GET indexer'] = jsonAnswer(wire);
      final found = await succeed(harness.indexers.indexers());
      expect(found.map((i) => i.privacy), everyElement(IndexerPrivacy.unknown));
      expect(found.map((i) => i.priority), everyElement(isNull));
    });

    test('read audio and books, and not a custom category', () async {
      final wire = records(fixture('indexer'));
      wire[0]['capabilities'] = {
        'categories': [
          {
            'id': 3000,
            'name': 'Audio',
            'subCategories': [
              {'id': 7020, 'name': 'Books/Ebook', 'subCategories': <Object?>[]},
            ],
          },
          {'id': 102000, 'name': 'Movies', 'subCategories': <Object?>[]},
          {'id': 4000, 'name': 'PC', 'subCategories': <Object?>[]},
        ],
      };
      wire[1].remove('capabilities');
      final harness = Harness();
      harness.server.routes['GET indexer'] = jsonAnswer(wire);

      final found = await succeed(harness.indexers.indexers());

      expect(found[0].content, {IndexerContent.audio, IndexerContent.books});
      expect(found[1].content, isEmpty);
    });

    test('lists them as the server does, with recent failures', () async {
      final wire = records(fixture('indexer'));
      final status = records(fixture('indexerstatus')).single;
      expect(status['indexerId'], 2);

      final found = await succeed(Harness().indexers.indexers());

      expect(found.map((indexer) => indexer.id), [2, 1]);
      expect(
        found.map((indexer) => indexer.name),
        wire.map((record) => record['name']),
      );
      expect(found.map((indexer) => indexer.protocol), [
        DownloadProtocol.usenet,
        DownloadProtocol.torrent,
      ]);
      expect(found.map((indexer) => indexer.enabled), [true, true]);
      expect(found[0].failureUntil, _moment(status['disabledTill']));
      expect(found[0].lastFailure, _moment(status['mostRecentFailure']));
      expect(found[1].failureUntil, isNull);
      expect(found[1].lastFailure, isNull);
    });

    test('shows a disabled one, and a protocol it does not know', () async {
      final wire = records(fixture('indexer'));
      wire[0]['enable'] = false;
      wire[1]['protocol'] = 'carrierPigeon';
      final harness = Harness()
        ..server.routes['GET indexer'] = jsonAnswer(wire);

      final found = await succeed(harness.indexers.indexers());

      expect(found[0].enabled, isFalse);
      expect(found[1].protocol, DownloadProtocol.unknown);
    });

    test('copes with a status without times, or of no indexer', () async {
      final harness = Harness()
        ..server.routes['GET indexerstatus'] = jsonAnswer([
          {'indexerId': 2},
          {'indexerId': 99, 'disabledTill': '2026-11-26T00:00:00Z'},
        ]);

      final found = await succeed(harness.indexers.indexers());

      expect(found, hasLength(2));
      for (final indexer in found) {
        expect(indexer.failureUntil, isNull);
        expect(indexer.lastFailure, isNull);
      }
    });

    test('lists none where there is none', () async {
      final harness = Harness()
        ..server.routes['GET indexer'] = jsonAnswer(<Object>[])
        ..server.routes['GET indexerstatus'] = jsonAnswer(<Object>[]);

      expect(await succeed(harness.indexers.indexers()), isEmpty);
    });

    test('passes on a failure of GET indexer', () async {
      const failure = ServerError(statusCode: 500);
      final harness = Harness()
        ..server.routes['GET indexer'] = failedAnswer(failure, status: 500);

      expect(await failureOf(harness.indexers.indexers()), same(failure));
      expect(harness.server.sent.where((sent) => sent == 'GET indexer'), [
        'GET indexer',
      ]);
    });

    test(
      'cannot understand an answer to GET indexer that is no list',
      () async {
        final harness = Harness()
          ..server.routes['GET indexer'] = jsonAnswer(<String, Object?>{});

        expect(
          await failureOf(harness.indexers.indexers()),
          isA<MalformedResponse>(),
        );
      },
    );

    for (final (name, answer) in <(String, Result<ServiceResponse, HttpError>)>[
      (
        'a server error',
        failedAnswer(const ServerError(statusCode: 500), status: 500),
      ),
      ('no list', jsonAnswer(<String, Object?>{})),
      ('unreachable', failedAnswer(const Unreachable())),
    ]) {
      test('still lists the indexers when the status is $name', () async {
        final harness = Harness()..server.routes['GET indexerstatus'] = answer;

        final found = await succeed(harness.indexers.indexers());

        expect(found.map((indexer) => indexer.id), [2, 1]);
        for (final indexer in found) {
          expect(indexer.failuresRead, isFalse);
          expect(indexer.failureUntil, isNull);
        }
      });
    }

    test('reads the failures as read when the status answers', () async {
      final found = await succeed(Harness().indexers.indexers());

      for (final indexer in found) {
        expect(indexer.failuresRead, isTrue);
      }
    });

    test('skips a status record it cannot read and keeps the rest', () async {
      final harness = Harness()
        ..server.routes['GET indexerstatus'] = jsonAnswer([
          {'disabledTill': '2026-11-26T00:00:00Z'},
          'nonsense',
          {'indexerId': 'two'},
          {'indexerId': 2, 'disabledTill': '2026-11-26T00:00:00Z'},
        ]);

      final found = await succeed(harness.indexers.indexers());

      expect(found[0].failureUntil, _moment('2026-11-26T00:00:00Z'));
      expect(found[1].failureUntil, isNull);
      expect(found.every((indexer) => indexer.failuresRead), isTrue);
    });

    test(
      'fails when both reads fail, with the failure of the indexers',
      () async {
        const failure = ServerError(statusCode: 500);
        final harness = Harness()
          ..server.routes['GET indexer'] = failedAnswer(failure, status: 500)
          ..server.routes['GET indexerstatus'] = failedAnswer(
            const Unreachable(),
          );

        expect(await failureOf(harness.indexers.indexers()), same(failure));
      },
    );

    for (final field in ['id', 'name']) {
      test('cannot understand an indexer without its $field', () async {
        final wire = records(fixture('indexer'));
        wire.first.remove(field);
        final harness = Harness()
          ..server.routes['GET indexer'] = jsonAnswer(wire);

        expect(
          await failureOf(harness.indexers.indexers()),
          isA<MalformedResponse>(),
        );
      });
    }
  });

  group('categories', () {
    test('lists every category, each followed by its subcategories', () async {
      final harness = Harness();

      final found = await succeed(harness.indexers.categories());

      final wire = [
        for (final parent in records(fixture('indexer_categories'))) ...[
          parent,
          ...records(parent['subCategories']),
        ],
      ];
      expect(
        found.map((category) => (category.id, category.name)),
        wire.map((record) => (record['id'], record['name'])),
      );
      expect(found.map((c) => (c.id, c.name)), contains((2000, 'Movies')));
      expect(found.map((c) => (c.id, c.name)), contains((2040, 'Movies/HD')));
      final request = harness.server.requests.single;
      expect(asked(request), 'GET indexer/categories');
      expect(request.query, isEmpty);
      expect(request.body, isNull);
    });

    test('passes on a failure, asking once', () async {
      const failure = Unreachable();
      final harness = Harness()..server.down = failedAnswer(failure);

      expect(await failureOf(harness.indexers.categories()), same(failure));
      expect(harness.server.requests, hasLength(1));
    });

    test('cannot understand an answer that is no list', () async {
      final harness = Harness()
        ..server.routes['GET indexer/categories'] = textAnswer('{"id":');

      expect(
        await failureOf(harness.indexers.categories()),
        isA<MalformedResponse>(),
      );
    });
  });
}
