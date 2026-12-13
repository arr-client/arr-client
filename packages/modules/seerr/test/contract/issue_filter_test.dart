import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/issue_query.dart';
import 'package:seerr/src/adapters/requests.dart';
import 'package:seerr/src/api/permissions.dart';

import 'support.dart';

SeerrRequestAdapter _adapter(FakeSeerr http) =>
    requests(http) as SeerrRequestAdapter;

FakeSeerr _server(Product product, {int permissions = Bits.admin}) =>
    FakeSeerr(product: product)
      ..set(
        'GET api/v1/auth/me',
        json({
          ...recorded('auth_me_member', product),
          'permissions': permissions,
        }),
      )
      ..set('GET api/v1/issue/count', ok(fixture('issue_count', product)))
      ..set(
        'POST api/v1/issue',
        answered(
          product == Product.seerr ? 201 : 200,
          fixture('issue_created_episode', product),
        ),
      );

class _Own extends FakeSeerr {
  _Own(Product product) : super(product: product) {
    set(
      'GET api/v1/auth/me',
      json({
        ...recorded('auth_me_member', product),
        'permissions': Bits.createIssues | Bits.request,
      }),
    );
    set('GET api/v1/issue/count', ok(fixture('issue_count_member', product)));
  }

  @override
  Answer decide(ServiceRequest request) {
    if (request.method == HttpMethod.get && request.path == 'api/v1/issue') {
      return ok(
        fixture(
          request.query['filter']!.single == 'open'
              ? 'issues_member_open_one'
              : 'issues_member_resolved_one',
          product,
        ),
      );
    }
    return super.decide(request);
  }
}

DiscoveryTitle _series() =>
    title(tmdbId: 1396, mediaId: 1, type: DiscoveryMediaType.series);

void main() {
  for (final product in Product.values) {
    group('issue filters on ${product.label}', () {
      final wireFor = {
        IssueFilter.open: 'issues_open',
        IssueFilter.resolved: 'issues_resolved',
      };

      for (final filter in [IssueFilter.open, IssueFilter.resolved]) {
        test('asks for the ${filter.name} ones and reads what came', () async {
          final http = _server(product)
            ..set('GET api/v1/issue', ok(fixture(wireFor[filter]!, product)));

          final page = valueOf(
            await _adapter(http).issuesMatching(IssueChoices(filter: filter)),
          );

          final query = http.reads('issue').single.query;
          expect(query['filter'], [filter.name]);
          expect(query.containsKey('sort'), isFalse);
          final wire = results(wireFor[filter]!, product);
          expect(page.items.map((issue) => issue.id), [
            for (final issue in wire) issue['id'],
          ]);
          expect(page.items.map((issue) => issue.status).toSet(), {
            filter == IssueFilter.open
                ? IssueStatus.open
                : IssueStatus.resolved,
          });
          expect(http.writes, isEmpty);
        });
      }

      test('asks for the order of the last change only when chosen', () async {
        final http = _server(product)
          ..set('GET api/v1/issue', ok(fixture('issues_changed', product)));

        valueOf(
          await _adapter(http).issuesMatching(
            const IssueChoices(
              filter: IssueFilter.all,
              sort: IssueSort.modified,
            ),
          ),
        );
        valueOf(
          await _adapter(http)
              .issuesMatching(const IssueChoices(filter: IssueFilter.all)),
        );

        final reads = http.reads('issue');
        expect(reads.first.query['sort'], ['modified']);
        expect(reads.last.query.containsKey('sort'), isFalse);
      });

      test('reads the season and episode an issue names', () async {
        final http = _server(product)
          ..set('GET api/v1/issue', ok(fixture('issues_changed', product)));

        final page = valueOf(
          await _adapter(http)
              .issuesMatching(const IssueChoices(filter: IssueFilter.all)),
        );

        final wire = results('issues_changed', product);
        for (final (index, issue) in page.items.indexed) {
          final season = wire[index]['problemSeason']! as int;
          final episode = wire[index]['problemEpisode']! as int;
          expect(issue.problemSeason, season == 0 ? null : season);
          expect(issue.problemEpisode, episode == 0 ? null : episode);
        }
        expect(
          page.items.any(
            (issue) =>
                issue.problemSeason != null && issue.problemEpisode != null,
          ),
          isTrue,
        );
        expect(
          page.items.any(
            (issue) =>
                issue.problemSeason != null && issue.problemEpisode == null,
          ),
          isTrue,
        );
        expect(page.items.any((issue) => issue.problemSeason == null), isTrue);
      });

      test('reads the season and episode of one issue', () async {
        final wire = recorded('issue_episode', product);
        final http = _server(product)
          ..set(
            'GET api/v1/issue/${wire['id']}',
            ok(fixture('issue_episode', product)),
          );

        final issue = valueOf(
          await requests(http).issueDetail(wire['id']! as int),
        );

        expect(issue.problemSeason, wire['problemSeason']);
        expect(issue.problemEpisode, wire['problemEpisode']);
        expect(issue.problemEpisode, isNotNull);
      });
    });

    group('issue counts on ${product.label}', () {
      for (final (name, bits) in [
        ('an administrator', Bits.admin),
        ('an account that may view issues', Bits.viewIssues | Bits.request),
        ('an account that may manage issues', Bits.manageIssues),
      ]) {
        test('are the server counts for $name, in one read', () async {
          final http = _server(product, permissions: bits);

          final counts = valueOf(await _adapter(http).issueCounts());

          final wire = recorded('issue_count', product);
          expect(counts.open, wire['open']);
          expect(counts.resolved, wire['closed']);
          expect(counts.all, wire['total']);
          expect(counts.everyone, isTrue);
          expect(http.reads('issue/count'), hasLength(1));
          expect(http.reads('issue'), isEmpty);
        });
      }

      test(
        'are the own ones, never the server wide count, for a member',
        () async {
          final http = _Own(product);
          final server = recorded('issue_count_member', product);
          final open =
              recorded('issues_member_open_one', product)['pageInfo']!
                  as Map<String, Object?>;
          final resolved =
              recorded('issues_member_resolved_one', product)['pageInfo']!
                  as Map<String, Object?>;
          expect(open['results'], lessThan(server['open']! as int));

          final counts = valueOf(await _adapter(http).issueCounts());

          expect(http.reads('issue/count'), isEmpty);
          expect(counts.everyone, isFalse);
          expect(counts.open, open['results']);
          expect(counts.resolved, resolved['results']);
          expect(
            counts.all,
            (open['results']! as int) + (resolved['results']! as int),
          );
          final reads = http.reads('issue');
          expect(reads.map((read) => read.query['filter']!.single).toSet(), {
            'open',
            'resolved',
          });
          expect(
            reads.every((read) => read.query['take']!.single == '1'),
            isTrue,
          );
          expect(
            reads.every((read) => read.query['skip']!.single == '0'),
            isTrue,
          );
          expect(http.writes, isEmpty);
        },
      );

      test('fail when the permissions cannot be read', () async {
        final http = _server(product)
          ..set('GET api/v1/auth/me', answered(500, '{"message":"x"}'));

        expect(
          failureOf(await _adapter(http).issueCounts()),
          isA<ServerError>(),
        );
        expect(http.reads('issue/count'), isEmpty);
      });

      test('fail when the server cannot count', () async {
        final http = _server(product)
          ..set('GET api/v1/issue/count', answered(500, '{"message":"x"}'));

        expect(
          failureOf(await _adapter(http).issueCounts()),
          isA<ServerError>(),
        );
      });

      test('fail for a member when one own read fails', () async {
        final http = _server(product, permissions: Bits.createIssues)
          ..set('GET api/v1/issue', answered(403, noPermission));

        expect(failureOf(await _adapter(http).issueCounts()), isA<Forbidden>());
        expect(http.reads('issue/count'), isEmpty);
      });
    });

    group('a report in ${product.label} that names a place', () {
      test('sends the season and the episode, as numbers', () async {
        final http = _server(product);

        final issue = valueOf(
          await requests(http).reportIssue(
            _series(),
            IssueType.video,
            'Freezes',
            season: 1,
            episode: 2,
          ),
        );

        expect(sent(http.writes.single), {
          'issueType': 1,
          'message': 'Freezes',
          'mediaId': 1,
          'problemSeason': 1,
          'problemEpisode': 2,
        });
        final wire = recorded('issue_created_episode', product);
        expect(issue.problemSeason, wire['problemSeason']);
        expect(issue.problemEpisode, wire['problemEpisode']);
      });

      test('sends the season alone for a whole season', () async {
        final http = _server(product);

        valueOf(
          await requests(http)
              .reportIssue(_series(), IssueType.audio, 'Late', season: 3),
        );

        expect(sent(http.writes.single), {
          'issueType': 2,
          'message': 'Late',
          'mediaId': 1,
          'problemSeason': 3,
        });
      });

      test('sends neither when no place is chosen', () async {
        final http = _server(product);

        valueOf(
          await requests(http).reportIssue(_series(), IssueType.other, 'Odd'),
        );

        expect(sent(http.writes.single).keys, {
          'issueType',
          'message',
          'mediaId',
        });
      });
    });
  }

  group('a report that names a place wrongly', () {
    Future<void> refuses({
      required DiscoveryTitle title,
      int? season,
      int? episode,
    }) async {
      final http = _server(Product.seerr);

      final result = await requests(http).reportIssue(
        title,
        IssueType.video,
        'Broken',
        season: season,
        episode: episode,
      );

      expect(failureOf(result), isA<Validation>());
      expect(http.writes, isEmpty);
    }

    test('is not sent for a film', () async {
      await refuses(title: title(mediaId: 2), season: 1);
      await refuses(title: title(mediaId: 2), season: 1, episode: 1);
    });

    test('is not sent with an episode and no season', () async {
      await refuses(title: _series(), episode: 3);
    });

    test('is not sent with a season or episode below one', () async {
      await refuses(title: _series(), season: 0);
      await refuses(title: _series(), season: -1);
      await refuses(title: _series(), season: 1, episode: 0);
    });
  });

  group('who sees every issue', () {
    final cases = {
      0: false,
      Bits.request: false,
      Bits.createIssues: false,
      Bits.requestView: false,
      Bits.manageRequests: false,
      Bits.viewIssues: true,
      Bits.manageIssues: true,
      Bits.admin: true,
    };
    for (final MapEntry(:key, value: sees) in cases.entries) {
      test('${sees ? 'sees' : 'does not see'} with bits $key', () {
        expect(seesEveryIssue(key), sees);
      });
    }
  });
}
