import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/seerr_module.dart';

import 'support.dart';

class _Server extends FakeSeerr {
  _Server({
    super.product,
    this.me = 'auth_me_admin',
    Map<String, Object?>? count,
    Map<String?, String>? lists,
    this.quota,
    this.issueCount = 'issue_count',
  }) : count = count ?? recorded('request_count'),
       lists = lists ?? {'failed': fixture('requests_failed')};

  final String me;

  final Map<String, Object?> count;

  final Map<String?, String> lists;

  final String? quota;

  final String issueCount;

  @override
  Answer decide(ServiceRequest request) => switch (request.path) {
    _ when on['GET ${request.path}'] != null => on['GET ${request.path}']!,
    'api/v1/auth/me' => ok(fixture(me, product)),
    'api/v1/request/count' => json(count),
    'api/v1/issue/count' => ok(fixture(issueCount, product)),
    'api/v1/issue' => ok(fixture('issues_member_open_one', product)),
    'api/v1/user/1/quota' ||
    'api/v1/user/2/quota' => quota == null ? answered(404, '{}') : ok(quota!),
    'api/v1/request' => switch (lists[request.query['filter']?.single]) {
      final body? => ok(body),
      null => answered(404, '{"message":"not found"}'),
    },
    _ => super.decide(request),
  };
}

RequestOverview _overview(FakeSeerr http) =>
    SeerrModule().capability<RequestProvider>(contextOf(http))!
        as RequestOverview;

HealthProvider _health(FakeSeerr http) =>
    SeerrModule().capability<HealthProvider>(contextOf(http))!;

String _listOf(int results) => jsonEncode({
  'pageInfo': {'pages': results, 'pageSize': 1, 'results': results, 'page': 1},
  'results': <Object?>[],
});

Map<String?, String> _memberLists({
  int total = 3,
  int pending = 1,
  int approved = 0,
  int processing = 0,
  int completed = 0,
  int failed = 1,
}) => {
  null: _listOf(total),
  'pending': _listOf(pending),
  'approved': _listOf(approved),
  'processing': _listOf(processing),
  'completed': _listOf(completed),
  'failed': _listOf(failed),
};

void main() {
  group('an account that sees every request', () {
    test(
      'reads the server wide counts once and the failed ones from the list',
      () async {
        final http = _Server(quota: fixture('quota_used'));

        final board = valueOf(await _overview(http).board());

        expect(board.scope, RequestScope.everyone);
        expect(board.counts.pending, 1);
        expect(board.counts.declined, 1);
        expect(board.counts.processing, 0);
        expect(board.counts.available, 0);
        expect(board.counts.failed, 2);
        expect(http.reads('request/count'), hasLength(1));
        final lists = http.reads('request');
        expect(lists, hasLength(1));
        expect(lists.single.query, {
          'take': ['1'],
          'skip': ['0'],
          'filter': ['failed'],
        });
        expect(http.writes, isEmpty);
      },
    );

    test('puts a completed request with the available ones', () async {
      final http = _Server(
        count: {
          ...recorded('request_count'),
          'processing': 3,
          'available': 4,
          'completed': 5,
        },
      );

      final board = valueOf(await _overview(http).board());

      expect(board.counts.processing, 3);
      expect(board.counts.available, 9);
    });

    test('counts available alone where the server has no completed', () async {
      final count = {...recorded('request_count'), 'available': 4}
        ..remove('completed');
      final http = _Server(count: count);

      expect(valueOf(await _overview(http).board()).counts.available, 4);
    });

    test('names the servers Seerr cannot reach', () async {
      final http = _Server();

      final board = valueOf(await _overview(http).board());

      expect(
        [for (final server in board.unreachable) (server.service, server.name)],
        [('Radarr', 'redacted-3'), ('Sonarr', 'redacted-4')],
      );
    });

    test('names the server of a cold cache read by its name only', () async {
      final http = _Server(
        lists: {'failed': fixture('requests_failed_cold_cache')},
      );

      final board = valueOf(await _overview(http).board());
      final issues = valueOf(await _health(http).health());

      expect(
        [for (final server in board.unreachable) (server.service, server.name)],
        [('Radarr', 'redacted-3')],
      );
      expect(
        [for (final issue in issues) issue.message],
        ['Seerr cannot reach Radarr redacted-3'],
      );
      expect(issues.single.level, HealthLevel.warning);
    });

    test('warns about nothing on a warm cache read', () async {
      final http = _Server(
        lists: {'failed': fixture('requests_failed_warm_cache')},
      );

      final board = valueOf(await _overview(http).board());
      final issues = valueOf(await _health(http).health());

      expect(board.unreachable, isEmpty);
      expect(board.counts.failed, 1);
      expect(issues, isEmpty);
    });

    test('warns about nothing from a Jellyseerr 2.7.3 recording', () async {
      final http = _Server(
        product: Product.jellyseerr,
        lists: {'failed': fixture('requests_failed', Product.jellyseerr)},
      );

      final board = valueOf(await _overview(http).board());
      final issues = valueOf(await _health(http).health());

      expect(board.unreachable, isEmpty);
      expect(issues, isEmpty);
    });

    test('warns about nothing from an Overseerr 1.35.0 recording', () async {
      final http = _Server(
        product: Product.overseerr,
        lists: {'failed': fixture('requests', Product.overseerr)},
      );

      final board = valueOf(await _overview(http).board());
      final issues = valueOf(await _health(http).health());

      expect(board.unreachable, isEmpty);
      expect(issues, isEmpty);
    });

    test('reads no unreachable server from an answer without any', () async {
      final http = _Server(
        product: Product.jellyseerr,
        lists: {'failed': _listOf(0)},
      );

      final board = valueOf(await _overview(http).board());

      expect(board.unreachable, isEmpty);
      expect(board.counts.failed, 0);
    });

    test('an account that views requests sees every request too', () async {
      final http = _Server(me: 'auth_me_member');
      http.set(
        'GET api/v1/auth/me',
        ok(
          jsonEncode({
            ...recorded('auth_me_member'),
            'permissions': Bits.requestView,
          }),
        ),
      );

      final board = valueOf(await _overview(http).board());

      expect(board.scope, RequestScope.everyone);
      expect(http.reads('request/count'), hasLength(1));
    });

    test('shows the quota of the account and none when it is unread', () async {
      final withQuota = _Server(quota: fixture('quota_used'));
      final without = _Server();

      final board = valueOf(await _overview(withQuota).board());
      final none = valueOf(await _overview(without).board());

      expect(board.quota?.movies?.used, 2);
      expect(board.quota?.movies?.limit, 2);
      expect(board.quota?.series?.days, 7);
      expect(none.quota, isNull);
    });

    test('fails when the counts cannot be read', () async {
      final http = _Server();
      http.set('GET api/v1/request/count', answered(500, '{}'));

      expect(failureOf(await _overview(http).board()), isA<ServerError>());
    });

    test('fails when a count is missing', () async {
      final count = {...recorded('request_count')}..remove('pending');
      final http = _Server(count: count);

      expect(
        failureOf(await _overview(http).board()),
        isA<MalformedResponse>(),
      );
    });

    test('shares one read between two readers', () async {
      final http = _Server();
      final module = SeerrModule();
      final context = contextOf(http);
      final overview =
          module.capability<RequestProvider>(context)! as RequestOverview;
      final health = module.capability<HealthProvider>(context)!;

      await Future.wait([overview.board(), health.health()]);

      expect(http.reads('request/count'), hasLength(1));
    });
  });

  group('a member', () {
    test(
      'counts the own requests from the filtered list, not the server',
      () async {
        final http = _Server(
          me: 'auth_me_member',
          lists: {
            null: fixture('requests_member_all'),
            'pending': fixture('requests_member_pending'),
            'approved': fixture('requests_member_completed'),
            'processing': fixture('requests_member_completed'),
            'completed': fixture('requests_member_completed'),
            'failed': _listOf(1),
          },
        );

        final board = valueOf(await _overview(http).board());

        expect(board.scope, RequestScope.own);
        expect(board.counts.pending, 1);
        expect(board.counts.declined, 1);
        expect(board.counts.processing, 0);
        expect(board.counts.available, 0);
        expect(board.counts.failed, 1);
        expect(http.reads('request/count'), isEmpty);
        final reads = http.reads('request');
        expect(reads, hasLength(6));
        for (final read in reads) {
          expect(read.query['requestedBy'], ['2']);
          expect(read.query['take'], ['1']);
          expect(read.query['skip'], ['0']);
        }
        expect(
          {for (final read in reads) read.query['filter']?.single},
          {null, 'pending', 'approved', 'processing', 'completed', 'failed'},
        );
      },
    );

    test('reads available and declined by subtraction', () async {
      final http = _Server(
        me: 'auth_me_member',
        lists: _memberLists(
          total: 10,
          pending: 1,
          approved: 5,
          processing: 2,
          completed: 1,
          failed: 1,
        ),
      );

      final board = valueOf(await _overview(http).board());

      expect(board.counts.pending, 1);
      expect(board.counts.processing, 2);
      expect(board.counts.available, 4);
      expect(board.counts.failed, 1);
      expect(board.counts.declined, 2);
    });

    test('sees no unreachable server', () async {
      final lists = _memberLists();
      final http = _Server(me: 'auth_me_member', lists: lists);
      http.set('GET api/v1/request', ok(fixture('requests_failed')));

      final board = valueOf(await _overview(http).board());
      final issues = valueOf(await _health(http).health());

      expect(board.unreachable, isEmpty);
      expect(issues, isEmpty);
    });
  });

  group('the open issues', () {
    test('an account that sees every issue gets the server count', () async {
      final http = _Server();

      final board = valueOf(await _overview(http).board());

      expect(board.issues?.open, recorded('issue_count')['open']);
      expect(board.issues?.scope, RequestScope.everyone);
      expect(http.reads('issue/count'), hasLength(1));
      expect(http.reads('issue'), isEmpty);
    });

    test('an account that views issues gets the server count', () async {
      final http = _Server(me: 'auth_me_member', lists: _memberLists());
      http.set(
        'GET api/v1/auth/me',
        ok(
          jsonEncode({
            ...recorded('auth_me_member'),
            'permissions': Bits.viewIssues,
          }),
        ),
      );

      final board = valueOf(await _overview(http).board());

      expect(board.issues?.scope, RequestScope.everyone);
      expect(http.reads('issue/count'), hasLength(1));
    });

    test('a member gets the own count, never the server count', () async {
      final http = _Server(
        me: 'auth_me_member',
        lists: _memberLists(),
        issueCount: 'issue_count_member',
      );

      final board = valueOf(await _overview(http).board());

      final own = recorded('issues_member_open_one')['pageInfo']! as Map;
      expect(board.issues?.open, own['results']);
      expect(board.issues?.open, isNot(recorded('issue_count_member')['open']));
      expect(board.issues?.scope, RequestScope.own);
      expect(http.reads('issue/count'), isEmpty);
      final reads = http.reads('issue');
      expect(reads, hasLength(1));
      expect(reads.single.query, {
        'take': ['1'],
        'skip': ['0'],
        'filter': ['open'],
      });
    });

    test(
      'an account that may not see issues reads none and shows none',
      () async {
        final http = _Server(me: 'auth_me_member', lists: _memberLists());
        http.set(
          'GET api/v1/auth/me',
          ok(
            jsonEncode({
              ...recorded('auth_me_member'),
              'permissions': Bits.request,
            }),
          ),
        );

        final board = valueOf(await _overview(http).board());

        expect(board.issues, isNull);
        expect(http.reads('issue/count'), isEmpty);
        expect(http.reads('issue'), isEmpty);
      },
    );

    test('a count that fails leaves the rest of the board', () async {
      final http = _Server();
      http.set('GET api/v1/issue/count', answered(500, '{}'));

      final board = valueOf(await _overview(http).board());

      expect(board.issues, isNull);
      expect(board.counts.pending, 1);
    });

    test('a member count that fails leaves the rest of the board', () async {
      final http = _Server(me: 'auth_me_member', lists: _memberLists());
      http.set('GET api/v1/issue', answered(500, '{}'));

      final board = valueOf(await _overview(http).board());

      expect(board.issues, isNull);
      expect(board.counts.pending, 1);
    });

    test('shares the one read between the board and the health', () async {
      final http = _Server();
      final module = SeerrModule();
      final context = contextOf(http);
      final overview =
          module.capability<RequestProvider>(context)! as RequestOverview;
      final health = module.capability<HealthProvider>(context)!;

      await Future.wait([overview.board(), health.health()]);

      expect(http.reads('issue/count'), hasLength(1));
    });
  });

  group('health', () {
    test('warns about each server Seerr cannot reach', () async {
      final http = _Server();

      final issues = valueOf(await _health(http).health());

      expect(
        [for (final issue in issues) issue.message],
        [
          'Seerr cannot reach Radarr redacted-3',
          'Seerr cannot reach Sonarr redacted-4',
        ],
      );
      expect(
        issues.every((issue) => issue.level == HealthLevel.warning),
        isTrue,
      );
      expect(issues.every((issue) => issue.messageKey == null), isTrue);
    });

    test('has no problem when every server answers', () async {
      final http = _Server(lists: {'failed': _listOf(0)});

      expect(valueOf(await _health(http).health()), isEmpty);
    });

    test('is no system report, so no alert is offered for it', () {
      expect(_health(_Server()), isNot(isA<SystemReports>()));
      expect(_health(_Server()).providesDiskSpace, isFalse);
    });

    test('is offered by the module', () {
      expect(
        SeerrModule().capabilitiesFor(
          const ProbeResult(product: 'Seerr', version: '3.5.2'),
          null,
        ),
        contains(CapabilityKind.health),
      );
    });
  });

  group('the allow-list', () {
    test('lets the board read and nothing else', () async {
      final http = _Server();

      valueOf(await _overview(http).board());

      expect(http.requests, isNotEmpty);
      for (final request in http.requests) {
        expect(request.method, HttpMethod.get);
      }
    });
  });
}
