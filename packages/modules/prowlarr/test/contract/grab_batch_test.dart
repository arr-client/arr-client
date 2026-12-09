import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prowlarr/src/screens/grabs.dart';
import 'package:prowlarr/src/screens/prowlarr_source.dart';
import 'package:ui/ui.dart';

import 'support.dart';

class _Server extends FakeProwlarr {
  Completer<void>? held;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final answer = await super.send(request);
    await held?.future;
    return answer;
  }
}

class _Setup {
  _Setup(this.harness, this.container, this.source, this.releases);

  final Harness harness;
  final ProviderContainer container;
  final ProwlarrSource source;
  final List<Release> releases;

  FakeProwlarr get server => harness.server;

  GrabsController get grabs => container.read(grabsProvider.notifier);

  GrabMark? mark(Release release) =>
      container.read(grabsProvider)[grabKey(instanceId, release)];
}

Future<_Setup> _setup() async {
  final server = _Server();
  final harness = Harness(server: server);
  server.routes['GET search'] = jsonAnswer(fixture('search_mixed'));
  final releases = await succeed(harness.indexers.search('a'));
  server.requests.clear();
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final source = ProwlarrSource(
    instanceId: instanceId,
    provider: harness.indexers,
    history: harness.history,
    setup: harness.setup,
    logger: harness.logger,
    cache: harness.cache,
  );
  return _Setup(harness, container, source, releases);
}

Map<BatchStatus, int> _count(List<BatchItem> items) => {
  for (final status in BatchStatus.values)
    status: items.where((item) => item.status == status).length,
};

void main() {
  test('marks what Prowlarr grabbed and what it did not report', () async {
    final setup = await _setup();
    setup.server.routes['POST search/bulk'] = jsonAnswer(
      fixture('bulk_partial'),
    );

    final items = await setup.grabs.grabMany(setup.source, [
      setup.releases[0],
      setup.releases[3],
    ])!;

    expect(
      [for (final item in items) item.status],
      [BatchStatus.notReported, BatchStatus.sent],
    );
    expect(setup.mark(setup.releases[0]), GrabMark.unknown);
    expect(setup.mark(setup.releases[3]), GrabMark.accepted);
    expect(setup.server.sent, ['POST search/bulk']);
  });

  test('marks every result while the answer is awaited', () async {
    final setup = await _setup();
    (setup.server as _Server).held = Completer();
    setup.server.routes['POST search/bulk'] = jsonAnswer(
      fixture('bulk_partial'),
    );

    final sending = setup.grabs.grabMany(setup.source, [
      setup.releases[0],
      setup.releases[3],
    ])!;
    await Future<void>.delayed(Duration.zero);

    expect(setup.mark(setup.releases[0]), GrabMark.sending);
    expect(setup.mark(setup.releases[3]), GrabMark.sending);
    expect(setup.grabs.grabMany(setup.source, [setup.releases[0]]), isNull);
    expect(setup.grabs.grab(setup.source, setup.releases[3]), isNull);
    (setup.server as _Server).held!.complete();
    await sending;
    expect(setup.server.sent, ['POST search/bulk']);
  });

  for (final failure in <ServiceFailure>[
    const OutcomeUnknown(),
    const ServerError(statusCode: 500),
    const NotFound(),
    const Conflict(['redacted']),
    const Unreachable(connectionFailed: false),
    const MalformedResponse(),
  ]) {
    test(
      'treats ${failure.runtimeType} as unknown and never resends',
      () async {
        final setup = await _setup();
        setup.server.routes['POST search/bulk'] = failedAnswer(failure);

        final items = await setup.grabs.grabMany(setup.source, [
          setup.releases[0],
          setup.releases[2],
        ])!;

        expect(_count(items)[BatchStatus.unknown], 2);
        expect(setup.mark(setup.releases[0]), GrabMark.unknown);
        expect(setup.mark(setup.releases[2]), GrabMark.unknown);
        expect(
          setup.grabs.grabMany(setup.source, [
            setup.releases[0],
            setup.releases[2],
          ]),
          isNull,
        );
        expect(setup.server.sent, ['POST search/bulk']);
      },
    );
  }

  for (final failure in <ServiceFailure>[
    const Validation(['redacted']),
    const AuthFailed(),
    const Forbidden(),
    const Unreachable(connectionFailed: true),
    const DnsFailure(),
  ]) {
    test('treats ${failure.runtimeType} as not sent', () async {
      final setup = await _setup();
      setup.server.routes['POST search/bulk'] = failedAnswer(failure);

      final items = await setup.grabs.grabMany(setup.source, [
        setup.releases[0],
      ])!;

      expect(items.single.status, BatchStatus.notSent);
      expect(items.single.failure, same(failure));
      expect(setup.mark(setup.releases[0]), isNull);
      expect(setup.server.sent, ['POST search/bulk']);
    });
  }

  test('lets one confirmation be open for a result at a time', () async {
    final setup = await _setup();
    final key = grabKey(instanceId, setup.releases[0]);

    expect(setup.grabs.beginConfirm(key), isTrue);
    expect(setup.grabs.beginConfirm(key), isFalse);
    expect(
      setup.grabs.beginConfirm(grabKey(instanceId, setup.releases[1])),
      isTrue,
    );
    setup.grabs.endConfirm(key);
    expect(setup.grabs.beginConfirm(key), isTrue);
  });

  test('a thrown error is an unknown outcome', () async {
    final setup = await _setup();
    final throwing = ProwlarrSource(
      instanceId: instanceId,
      provider: _Throwing(setup.harness.indexers),
      history: setup.harness.history,
      setup: setup.harness.setup,
      logger: setup.harness.logger,
      cache: setup.harness.cache,
    );

    final items = await setup.grabs.grabMany(throwing, [setup.releases[0]])!;

    expect(items.single.status, BatchStatus.unknown);
    expect(setup.mark(setup.releases[0]), GrabMark.unknown);
  });

  test('leaves out what is pending, accepted or unknown', () async {
    final setup = await _setup();
    setup.server.routes['POST search'] = failedAnswer(const OutcomeUnknown());
    await setup.grabs.grab(setup.source, setup.releases[0]);
    setup.server.routes['POST search'] = jsonAnswer(fixture('grab'));
    await setup.grabs.grab(setup.source, setup.releases[1]);
    setup.server.requests.clear();
    setup.server.routes['POST search/bulk'] = jsonAnswer(
      fixture('bulk_partial'),
    );

    final items = await setup.grabs.grabMany(setup.source, [
      setup.releases[0],
      setup.releases[1],
      setup.releases[3],
    ])!;

    expect(
      [for (final item in items) item.status],
      [BatchStatus.skipped, BatchStatus.skipped, BatchStatus.sent],
    );
    expect(sentBody(setup.server.requests.single), [
      {
        'guid': setup.releases[3].guid,
        'indexerId': setup.releases[3].indexerId,
      },
    ]);
    expect(setup.mark(setup.releases[0]), GrabMark.unknown);
    expect(setup.mark(setup.releases[1]), GrabMark.accepted);
  });

  test('sends nothing when every result was left out', () async {
    final setup = await _setup();
    setup.server.routes['POST search'] = failedAnswer(const OutcomeUnknown());
    await setup.grabs.grab(setup.source, setup.releases[0]);
    setup.server.requests.clear();

    expect(setup.grabs.grabMany(setup.source, [setup.releases[0]]), isNull);
    expect(setup.server.requests, isEmpty);
  });

  test('sends nothing for more results than a batch holds', () async {
    final setup = await _setup();
    final many = [
      for (var index = 0; index <= batchLimit; index++)
        Release(
          guid: 'g$index',
          indexerId: 5,
          indexer: 'i',
          title: 't$index',
          protocol: DownloadProtocol.usenet,
          size: 1,
          ageHours: 1,
          rawJson: const {},
        ),
    ];

    expect(setup.grabs.grabMany(setup.source, many), isNull);
    expect(setup.server.requests, isEmpty);
  });

  test('sends a result listed twice once', () async {
    final setup = await _setup();
    setup.server.routes['POST search/bulk'] = jsonAnswer(
      fixture('bulk_partial'),
    );

    final items = await setup.grabs.grabMany(setup.source, [
      setup.releases[3],
      setup.releases[3],
    ])!;

    expect(items, hasLength(1));
    expect(sentBody(setup.server.requests.single), hasLength(1));
  });

  test(
    'a single grab keeps its confirmation after an unknown outcome',
    () async {
      final setup = await _setup();
      setup.server.routes['POST search'] = failedAnswer(const OutcomeUnknown());

      await setup.grabs.grab(setup.source, setup.releases[0]);

      expect(setup.mark(setup.releases[0]), GrabMark.unknown);
    },
  );
}

class _Throwing implements IndexerSearchProvider {
  _Throwing(this._inner);

  final IndexerSearchProvider _inner;

  @override
  ServiceResult<Set<ReleaseKey>> grabMany(List<Release> releases) =>
      throw StateError('boom');

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Function.apply(_inner.noSuchMethod, [invocation]);
}
