import 'dart:async';

import 'package:core/core.dart';

import '../api/permissions.dart';
import '../api/refusals.dart';
import '../api/seerr_api.dart';
import '../routes.dart';
import 'account.dart';
import 'destinations.dart';
import 'issue_query.dart';
import 'records.dart';
import 'request_query.dart';
import 'server.dart';

const _pageSize = 20;

base class SeerrRequestAdapter implements RequestProvider {
  SeerrRequestAdapter(
    InstanceContext context, {
    StreamController<RequestSend>? sends,
  }) : _sends = sends ?? StreamController<RequestSend>.broadcast(),
       _api = SeerrApi(context),
       _server = SeerrServer.of(context.instance.lastProbe),
       _instanceId = context.instance.id;

  final SeerrApi _api;
  final SeerrServer _server;
  final String _instanceId;
  final StreamController<RequestSend> _sends;

  @override
  Stream<RequestSend> get sends => _sends.stream;

  @override
  ServiceResult<SessionUser> session() async {
    final me = await readRecord(
      _api,
      'auth/me',
      (object) =>
          (user: serviceUser(object), bits: requireInt(object, 'permissions')),
    );
    switch (me) {
      case Err(:final error):
        return Err(error);
      case Ok(value: (:final user, :final bits)):
        final Map<String, Object?> settings;
        switch (await _api.readObject('settings/public')) {
          case Err(:final error):
            return Err(error);
          case Ok(:final value):
            settings = value;
        }
        return Ok(
          SessionUser(
            id: user.id,
            name: user.name,
            permissions: permissionsOf(
              bits,
              movie4k: settings['movie4kEnabled'] == true,
              series4k: settings['series4kEnabled'] == true,
            ),
            quota: switch (await _quotaOf(user.id)) {
              Ok(:final value) => value,
              Err() => null,
            },
          ),
        );
    }
  }

  ServiceResult<SeerrAccount> account() async {
    final me = await readRecord(
      _api,
      'auth/me',
      (object) => (
        user: serviceUser(object),
        bits: requireInt(object, 'permissions'),
        kind: accountKindOf(object['userType']),
      ),
    );
    switch (me) {
      case Err(:final error):
        return Err(error);
      case Ok(value: (:final user, :final bits, :final kind)):
        final Map<String, Object?> settings;
        switch (await _api.readObject('settings/public')) {
          case Err(:final error):
            return Err(error);
          case Ok(:final value):
            settings = value;
        }
        final movie4k = settings['movie4kEnabled'] == true;
        final series4k = settings['series4kEnabled'] == true;
        return Ok(
          SeerrAccount(
            name: user.name,
            kind: kind,
            isAdministrator: bits & 2 != 0,
            seesAllIssues: seesEveryIssue(bits),
            permissions: permissionsOf(
              bits,
              movie4k: movie4k,
              series4k: series4k,
            ),
            movie4kOffered: movie4k,
            series4kOffered: series4k,
            quota: switch (await _quotaOf(user.id)) {
              Ok(:final value) => value,
              Err() => null,
            },
          ),
        );
    }
  }

  @override
  ServiceResult<Quota> quota() async => switch (await _userId()) {
    Err(:final error) => Err(error),
    Ok(:final value) => _quotaOf(value),
  };

  ServiceResult<int> _userId() =>
      readRecord(_api, 'auth/me', (object) => requireInt(object, 'id'));

  ServiceResult<Quota> _quotaOf(int userId) => readRecord(
    _api,
    'user/$userId/quota',
    (object) =>
        Quota(movies: _usage(object['movie']), series: _usage(object['tv'])),
  );

  static QuotaUsage _usage(Object? value) {
    final usage = asObject(value);
    final limit = usage['limit'];
    final days = usage['days'];
    return QuotaUsage(
      used: requireInt(usage, 'used'),
      limit: limit is int && limit > 0 ? limit : null,
      days: days is int && days > 0 ? days : null,
    );
  }

  @override
  ServiceResult<MediaRequest> request(
    DiscoveryTitle title, {
    required bool is4k,
    List<int> seasons = const [],
    Destination? destination,
  }) async {
    final isSeries = title.mediaType == DiscoveryMediaType.series;
    if (isSeries && seasons.isEmpty) return const Err(Validation([]));
    final ref = DiscoveryRef(mediaType: title.mediaType, tmdbId: title.tmdbId);
    _sends.add((title: ref, is4k: is4k, sending: true));
    try {
      return await _send(
        title,
        is4k: is4k,
        seasons: seasons,
        destination: destination,
      );
    } finally {
      _sends.add((title: ref, is4k: is4k, sending: false));
    }
  }

  ServiceResult<MediaRequest> _send(
    DiscoveryTitle title, {
    required bool is4k,
    required List<int> seasons,
    required Destination? destination,
  }) async {
    final isSeries = title.mediaType == DiscoveryMediaType.series;
    final answer = await _api.write(
      HttpMethod.post,
      'request',
      body: {
        'mediaType': wireName(title.mediaType),
        'mediaId': title.tmdbId,
        'is4k': is4k,
        if (isSeries) 'seasons': seasons,
        'serverId': ?destination?.serverId,
        'profileId': ?destination?.profileId,
      },
    );
    switch (answer) {
      case Err(:final error):
        final message = _messageOf(error.response);
        return Err(
          error.failure is Forbidden && message != null
              ? Validation([message])
              : error.failure,
        );
      case Ok(:final value):
        if (value.statusCode == 202) {
          return Err(Validation([?_messageOf(value)]));
        }
        return decode(value, (object) => mediaRequest(object, _server));
    }
  }

  static String? _messageOf(ServiceResponse? response) {
    if (response == null) return null;
    final message = jsonObjectOf(response)?['message'];
    return message is String ? message : null;
  }

  bool get narrowsByType => _server.narrowsRequestsByType;

  bool get ordersBothWays => _server.ordersRequestsBothWays;

  @override
  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
    bool failedOnly = false,
  }) => _list(
    page,
    filter: failedOnly
        ? 'failed'
        : pendingOnly
        ? 'pending'
        : null,
    ownOnly: ownOnly,
  );

  ServiceResult<ResultPage<MediaRequest>> filtered(
    RequestQuery query, {
    int page = 1,
  }) => _list(
    page,
    filter: query.filter.wire,
    ownOnly: query.owner == RequestOwner.mine,
    mediaType: _server.narrowsRequestsByType ? query.kind.wire : null,
    sort: query.sort.wire,
    sortDirection:
        _server.ordersRequestsBothWays && query.order == RequestOrder.oldest
        ? 'asc'
        : null,
  );

  ServiceResult<ResultPage<MediaRequest>> _list(
    int page, {
    String? filter,
    bool ownOnly = false,
    String? mediaType,
    String? sort,
    String? sortDirection,
  }) async {
    int? requestedBy;
    if (ownOnly) {
      switch (await _userId()) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          requestedBy = value;
      }
    }
    return readRecord(
      _api,
      'request',
      (object) => ResultPage(
        items: [
          for (final request in asObjects(object['results']))
            mediaRequest(request, _server),
        ],
        page: page,
        hasMore: _hasMore(object, page),
      ),
      query: {
        ..._paging(page),
        if (filter != null) 'filter': [filter],
        if (mediaType != null) 'mediaType': [mediaType],
        if (sort != null) 'sort': [sort],
        if (sortDirection != null) 'sortDirection': [sortDirection],
        if (requestedBy != null) 'requestedBy': ['$requestedBy'],
      },
    );
  }

  static Map<String, List<String>> _paging(int page) => {
    'take': ['$_pageSize'],
    'skip': ['${(page - 1) * _pageSize}'],
  };

  static bool _hasMore(JsonObject object, int page) =>
      page < requireInt(asObject(object['pageInfo']), 'pages');

  @override
  ServiceResult<RequestStatus> approve(int requestId) =>
      _decide('request/$requestId/approve');

  @override
  ServiceResult<RequestStatus> decline(int requestId) =>
      _decide('request/$requestId/decline');

  @override
  ServiceResult<RequestStatus> retry(int requestId) =>
      _decide('request/$requestId/retry');

  @override
  ServiceResult<void> delete(int requestId) =>
      _change(HttpMethod.delete, 'request/$requestId');

  ServiceResult<void> _change(
    HttpMethod method,
    String path, {
    Object? body,
  }) async => switch (await _api.write(method, path, body: body)) {
    Err(:final error) => Err(error.failure),
    Ok() => const Ok(null),
  };

  ServiceResult<RequestStatus> _decide(String path) async {
    switch (await _api.write(HttpMethod.post, path)) {
      case Err(:final error):
        return Err(error.failure);
      case Ok(:final value):
        return decode(value, (object) => requestStatusOf(object['status']));
    }
  }

  @override
  ServiceResult<ResultPage<Issue>> issues({int page = 1}) =>
      issuesMatching(const IssueChoices(filter: IssueFilter.all), page: page);

  ServiceResult<IssueCounts> issueCounts() async {
    final me = await readRecord(
      _api,
      'auth/me',
      (object) => requireInt(object, 'permissions'),
    );
    switch (me) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value) when seesEveryIssue(value):
        return readRecord(
          _api,
          'issue/count',
          (object) => IssueCounts(
            open: requireInt(object, 'open'),
            resolved: requireInt(object, 'closed'),
            everyone: true,
          ),
        );
      case Ok():
        final (open, resolved) = await (
          _ownIssues(IssueFilter.open),
          _ownIssues(IssueFilter.resolved),
        ).wait;
        return switch ((open, resolved)) {
          (Ok(value: final open), Ok(value: final resolved)) => Ok(
            IssueCounts(open: open, resolved: resolved, everyone: false),
          ),
          (Err(:final error), _) || (_, Err(:final error)) => Err(error),
        };
    }
  }

  ServiceResult<int> _ownIssues(IssueFilter filter) => readRecord(
    _api,
    'issue',
    (object) => requireInt(asObject(object['pageInfo']), 'results'),
    query: {
      'take': ['1'],
      'skip': ['0'],
      'filter': [filter.wire],
    },
  );

  ServiceResult<ResultPage<Issue>> issuesMatching(
    IssueChoices choices, {
    int page = 1,
  }) async {
    final answer = await readRecord(
      _api,
      'issue',
      (object) => (
        results: [
          for (final issue in asObjects(object['results']))
            (record: issue, ref: issueRef(issue)),
        ],
        hasMore: _hasMore(object, page),
      ),
      query: {
        ..._paging(page),
        'filter': [choices.filter.wire],
        if (choices.sort.wire case final sort?) 'sort': [sort],
      },
    );
    switch (answer) {
      case Err(:final error):
        return Err(error);
      case Ok(value: (:final results, :final hasMore)):
        final refs = {for (final issue in results) issue.ref}.toList();
        final names = Map.fromIterables(
          refs,
          await Future.wait(refs.map(_titleOf)),
        );
        return reading(
          () => ResultPage(
            items: [
              for (final issue in results)
                issueRecord(issue.record, title: names[issue.ref]!),
            ],
            page: page,
            hasMore: hasMore,
          ),
        );
    }
  }

  Future<String> _titleOf(DiscoveryRef ref) async {
    final answer = await readRecord(
      _api,
      '${wireName(ref.mediaType)}/${ref.tmdbId}',
      (object) => titleName(object, ref.mediaType),
    );
    return switch (answer) {
      Ok(:final value) => value,
      Err() => '',
    };
  }

  @override
  ServiceResult<Issue> issueDetail(int issueId) async {
    final answer = await readRecord(
      _api,
      'issue/$issueId',
      (object) => (record: object, ref: issueRef(object)),
    );
    switch (answer) {
      case Err(:final error):
        return Err(error);
      case Ok(value: (:final record, :final ref)):
        final title = await _titleOf(ref);
        return reading(
          () => issueRecord(record, title: title, withComments: true),
        );
    }
  }

  @override
  ServiceResult<Issue> reportIssue(
    DiscoveryTitle title,
    IssueType type,
    String message, {
    int? season,
    int? episode,
  }) async {
    final mediaId = title.mediaId;
    if (mediaId == null || message.trim().isEmpty) {
      return const Err(Validation([]));
    }
    final isSeries = title.mediaType == DiscoveryMediaType.series;
    if ((season != null || episode != null) && !isSeries ||
        season != null && season < 1 ||
        episode != null && (season == null || episode < 1)) {
      return const Err(Validation([]));
    }
    final answer = await _api.write(
      HttpMethod.post,
      'issue',
      body: {
        'issueType': switch (type) {
          IssueType.video => 1,
          IssueType.audio => 2,
          IssueType.subtitles => 3,
          IssueType.other => 4,
        },
        'message': message,
        'mediaId': mediaId,
        'problemSeason': ?season,
        'problemEpisode': ?episode,
      },
    );
    return switch (answer) {
      Err(:final error) => Err(error.failure),
      Ok(:final value) => decode(
        value,
        (object) => issueRecord(object, title: title.title, withComments: true),
      ),
    };
  }

  @override
  ServiceResult<void> comment(int issueId, String message) async {
    if (message.trim().isEmpty) return const Err(Validation([]));
    return _change(
      HttpMethod.post,
      'issue/$issueId/comment',
      body: {'message': message},
    );
  }

  @override
  ServiceResult<void> setIssueStatus(int issueId, IssueStatus status) async {
    final segment = switch (status) {
      IssueStatus.open => 'open',
      IssueStatus.resolved => 'resolved',
      IssueStatus.unknown => null,
    };
    if (segment == null) return const Err(Validation([]));
    return _change(HttpMethod.post, 'issue/$issueId/$segment');
  }

  @override
  ModuleRoute requestRoute(DiscoveryTitle title, {required bool is4k}) =>
      ModuleRoute(
        instanceId: _instanceId,
        path: titlePath(requestPattern, title),
        query: {'is4k': '$is4k'},
      );

  @override
  ModuleRoute requestsRoute() =>
      ModuleRoute(instanceId: _instanceId, path: requestsPattern);

  @override
  ModuleRoute issuesRoute() =>
      ModuleRoute(instanceId: _instanceId, path: issuesPattern);
}
