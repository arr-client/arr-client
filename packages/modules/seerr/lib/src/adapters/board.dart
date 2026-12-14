library;

import 'package:core/core.dart';

import '../api/permissions.dart';
import '../api/seerr_api.dart';
import 'records.dart';
import 'requests.dart';

typedef _Reading = ({int results, List<UnreachableServer> unreachable});

typedef _Counted = ({
  RequestCounts counts,
  List<UnreachableServer> unreachable,
});

final class SeerrBoardFeed {
  SeerrBoardFeed(InstanceContext context) : _api = SeerrApi(context);

  final SeerrApi _api;

  ServiceResult<RequestBoard>? _reading;

  ServiceResult<RequestBoard> read() {
    final reading = _reading ??= _read().whenComplete(() => _reading = null);
    return reading;
  }

  ServiceResult<RequestBoard> _read() async {
    final me = await readRecord(
      _api,
      'auth/me',
      (object) => (
        id: requireInt(object, 'id'),
        bits: requireInt(object, 'permissions'),
      ),
    );
    switch (me) {
      case Err(:final error):
        return Err(error);
      case Ok(value: (:final id, :final bits)):
        final quota = _quotaOf(id);
        final issues = _openIssues(bits);
        final everyone = seesEveryRequest(bits);
        final board = everyone ? await _everyone() : await _own(id);
        return switch (board) {
          Err(:final error) => Err(error),
          Ok(:final value) => Ok(
            RequestBoard(
              counts: value.counts,
              scope: everyone ? RequestScope.everyone : RequestScope.own,
              unreachable: value.unreachable,
              quota: await quota,
              issues: await issues,
            ),
          ),
        };
    }
  }

  Future<OpenIssues?> _openIssues(int bits) async {
    if (!mayViewIssues(bits)) return null;
    final everyone = seesEveryIssue(bits);
    final answer = await (everyone
        ? readRecord(_api, 'issue/count', (o) => requireInt(o, 'open'))
        : readRecord(
            _api,
            'issue',
            (o) => requireInt(asObject(o['pageInfo']), 'results'),
            query: {
              'take': ['1'],
              'skip': ['0'],
              'filter': ['open'],
            },
          ));
    return switch (answer) {
      Ok(:final value) => OpenIssues(
        open: value,
        scope: everyone ? RequestScope.everyone : RequestScope.own,
      ),
      Err() => null,
    };
  }

  Future<Quota?> _quotaOf(int userId) async => switch (await readRecord(
    _api,
    'user/$userId/quota',
    (object) =>
        Quota(movies: _usage(object['movie']), series: _usage(object['tv'])),
  )) {
    Ok(:final value) => value,
    Err() => null,
  };

  static QuotaUsage? _usage(Object? value) {
    if (value is! JsonObject) return null;
    final used = value['used'];
    if (used is! int) return null;
    final limit = value['limit'];
    final days = value['days'];
    return QuotaUsage(
      used: used,
      limit: limit is int && limit > 0 ? limit : null,
      days: days is int && days > 0 ? days : null,
    );
  }

  Future<Result<_Counted, ServiceFailure>> _everyone() async {
    final counts = readRecord(
      _api,
      'request/count',
      (object) => (
        pending: requireInt(object, 'pending'),
        processing: requireInt(object, 'processing'),
        available: requireInt(object, 'available'),
        completed: _optional(object, 'completed'),
        declined: requireInt(object, 'declined'),
      ),
    );
    final failed = _readFiltered('failed');
    final countsAnswer = await counts;
    final failedAnswer = await failed;
    switch ((countsAnswer, failedAnswer)) {
      case (Err(:final error), _) || (_, Err(:final error)):
        return Err(error);
      case (Ok(value: final count), Ok(value: final failed)):
        return Ok((
          counts: RequestCounts(
            pending: count.pending,
            processing: count.processing,
            available: count.available + count.completed,
            declined: count.declined,
            failed: failed.results,
          ),
          unreachable: failed.unreachable,
        ));
    }
  }

  Future<Result<_Counted, ServiceFailure>> _own(int userId) async {
    final answers = await Future.wait([
      for (final filter in _ownFilters) _readFiltered(filter, userId: userId),
    ]);
    final numbers = <int>[];
    for (final answer in answers) {
      switch (answer) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          numbers.add(value.results);
      }
    }
    final [total, pending, approved, processing, completed, failed] = numbers;
    return Ok((
      counts: RequestCounts(
        pending: pending,
        processing: processing,
        available: approved - processing + completed,
        declined: total - pending - approved - completed - failed,
        failed: failed,
      ),
      unreachable: const [],
    ));
  }

  static const _ownFilters = [
    null,
    'pending',
    'approved',
    'processing',
    'completed',
    'failed',
  ];

  static int _optional(JsonObject object, String field) =>
      switch (object[field]) {
        final int value => value,
        _ => 0,
      };

  ServiceResult<_Reading> _readFiltered(String? filter, {int? userId}) =>
      readRecord(
        _api,
        'request',
        (object) => (
          results: requireInt(asObject(object['pageInfo']), 'results'),
          unreachable: _unreachable(object['serviceErrors']),
        ),
        query: {
          'take': ['1'],
          'skip': ['0'],
          if (filter != null) 'filter': [filter],
          if (userId != null) 'requestedBy': ['$userId'],
        },
      );

  static List<UnreachableServer> _unreachable(Object? errors) {
    if (errors is! JsonObject) return const [];
    return [
      for (final (key, service) in const [
        ('radarr', 'Radarr'),
        ('sonarr', 'Sonarr'),
      ])
        if (errors[key] case final List<Object?> list)
          for (final entry in list)
            if (entry is JsonObject)
              if (entry['name'] case final String name)
                UnreachableServer(service: service, name: name),
    ];
  }
}

final class SeerrRequestBoard extends SeerrRequestAdapter
    implements RequestOverview {
  SeerrRequestBoard(super.context, this._feed, {super.sends});

  final SeerrBoardFeed _feed;

  @override
  ServiceResult<RequestBoard> board() => _feed.read();
}

final class SeerrHealth implements HealthProvider {
  const SeerrHealth(this._feed, this._product);

  final SeerrBoardFeed _feed;

  final String _product;

  @override
  bool get providesDiskSpace => false;

  @override
  ServiceResult<List<HealthIssue>> health() async => switch (await _feed
      .read()) {
    Ok(:final value) => Ok([
      if (value.scope == RequestScope.everyone)
        for (final server in value.unreachable)
          HealthIssue(
            source: _product,
            level: HealthLevel.warning,
            message: '$_product cannot reach ${server.service} ${server.name}',
          ),
    ]),
    Err(:final error) => Err(error),
  };

  @override
  ServiceResult<List<DiskSpace>> diskSpace() async => const Ok([]);
}
