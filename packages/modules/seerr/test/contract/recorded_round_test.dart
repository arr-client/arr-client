import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

FakeSeerr _jellyseerr() => FakeSeerr(product: Product.jellyseerr);

Answer _recorded(
  String name,
  int status, [
  Product product = Product.jellyseerr,
]) => answered(status, fixture(name, product));

String _message(ServiceFailure failure) => switch (failure) {
  Validation(:final messages) => messages.join(),
  Conflict(:final messages) => messages.join(),
  _ => '',
};

void main() {
  group('Jellyseerr 2.7.3, recorded on 2026-12-12 and 13', () {
    final created = {
      'request_created_user': (RequestStatus.pending, false),
      'request_created_admin': (RequestStatus.approved, false),
      'request_created_chosen': (RequestStatus.approved, false),
      'request_created_admin_4k': (RequestStatus.approved, true),
    };

    for (final MapEntry(:key, :value) in created.entries) {
      test('reads $key', () async {
        final http = _jellyseerr()
          ..set('POST api/v1/request', _recorded(key, 201));
        final wire = recorded(key, Product.jellyseerr);

        final made = valueOf(
          await requests(http).request(title(tmdbId: 1), is4k: value.$2),
        );

        expect(made.id, wire['id']);
        expect(made.status, value.$1);
        expect(made.is4k, value.$2);
      });
    }

    test('reads a series request with its seasons', () async {
      final http = _jellyseerr()
        ..set('POST api/v1/request', _recorded('request_created_tv', 201));

      final made = valueOf(
        await requests(http).request(
          title(type: DiscoveryMediaType.series),
          is4k: false,
          seasons: const [1, 2],
        ),
      );

      expect(made.status, RequestStatus.pending);
      expect(made.seasons, [1, 2]);
      expect(made.titleRef.mediaType, DiscoveryMediaType.series);
    });

    test('reads the refusals of a request in the server words', () async {
      for (final (name, status, words) in [
        ('request_duplicate', 409, ''),
        (
          'request_no_4k',
          403,
          'You do not have permission to make 4K movie requests.',
        ),
        ('request_over_quota', 403, 'Movie Quota exceeded.'),
      ]) {
        final http = _jellyseerr()
          ..set('POST api/v1/request', _recorded(name, status));

        final failure = failureOf(
          await requests(http).request(title(), is4k: false),
        );

        expect(_message(failure), words, reason: name);
      }
    });

    test('takes the repeated answers as the status they carry', () async {
      for (final (name, route, status, act)
          in <
            (
              String,
              String,
              RequestStatus,
              Future<Result<RequestStatus, ServiceFailure>> Function(
                RequestProvider,
              ),
            )
          >[
            ('approve', 'approve', RequestStatus.approved, (p) => p.approve(9)),
            (
              'approve_again',
              'approve',
              RequestStatus.approved,
              (p) => p.approve(9),
            ),
            ('decline', 'decline', RequestStatus.declined, (p) => p.decline(9)),
            (
              'decline_again',
              'decline',
              RequestStatus.declined,
              (p) => p.decline(9),
            ),
            ('retry', 'retry', RequestStatus.approved, (p) => p.retry(9)),
            (
              'retry_not_failed',
              'retry',
              RequestStatus.approved,
              (p) => p.retry(9),
            ),
          ]) {
        final http = _jellyseerr()
          ..set('POST api/v1/request/9/$route', _recorded(name, 200));

        expect(valueOf(await act(requests(http))), status, reason: name);
      }
    });

    test('refuses an approval without the right and for a missing request', () {
      final forbidden = _jellyseerr()
        ..set(
          'POST api/v1/request/9/approve',
          _recorded('approve_forbidden', 403),
        );
      final missing = _jellyseerr()
        ..set(
          'POST api/v1/request/9/approve',
          _recorded('approve_missing', 404),
        );

      return Future.wait([
        requests(forbidden).approve(9).then((r) {
          expect(failureOf(r), isA<Forbidden>());
        }),
        requests(missing).approve(9).then((r) {
          expect(failureOf(r), isA<NotFound>());
        }),
      ]);
    });

    test('reads the quota of an account that has used it up', () async {
      final http = _jellyseerr()
        ..set('GET api/v1/auth/me', _recorded('auth_me_member', 200))
        ..set('GET api/v1/user/2/quota', _recorded('quota_exhausted', 200));

      final quota = valueOf(await requests(http).quota());

      expect(quota.movies?.used, 1);
      expect(quota.movies?.limit, 1);
      expect(quota.movies?.days, 7);
      expect(quota.series?.used, 0);
    });

    test('reads an issue from its report to its reopening', () async {
      final http = _jellyseerr()
        ..set('POST api/v1/issue', _recorded('issue_created', 200))
        ..set('GET api/v1/movie/157', _recorded('movie_requested', 200));
      final reported = valueOf(
        await requests(http).reportIssue(
          title(tmdbId: 157, mediaId: 4),
          IssueType.video,
          'The picture freezes',
        ),
      );
      expect(reported.status, IssueStatus.open);
      expect(reported.type, IssueType.video);
      expect(reported.comments, hasLength(1));

      final commented = _jellyseerr()
        ..set('POST api/v1/issue/1/comment', _recorded('issue_comment', 200))
        ..set('POST api/v1/issue/1/resolved', _recorded('issue_resolved', 200))
        ..set('POST api/v1/issue/1/open', _recorded('issue_reopened', 200));
      final provider = requests(commented);
      expectOk(await provider.comment(1, 'It happens at the start'));
      expectOk(await provider.setIssueStatus(1, IssueStatus.resolved));
      expectOk(await provider.setIssueStatus(1, IssueStatus.open));
    });

    test('reads the refusals of an issue', () async {
      final forbidden = _jellyseerr()
        ..set('POST api/v1/issue', _recorded('issue_forbidden', 403));
      final missing = _jellyseerr()
        ..set('POST api/v1/issue/9/comment', _recorded('issue_missing', 500));

      expect(
        failureOf(
          await requests(forbidden)
              .reportIssue(title(mediaId: 4), IssueType.other, 'No'),
        ),
        isA<Forbidden>(),
      );
      expect(
        failureOf(await requests(missing).comment(9, 'Hello')),
        isA<ServerError>(),
      );
    });

    test('reads the request lists and the count', () async {
      final http = _jellyseerr()
        ..set('GET api/v1/auth/me', _recorded('auth_me_admin', 200))
        ..set('GET api/v1/request', _recorded('requests_mixed', 200));

      final page = valueOf(await requests(http).list());

      expect(page.items, isNotEmpty);
      expect(
        page.items.map((r) => r.status),
        containsAll([RequestStatus.pending, RequestStatus.approved]),
      );
    });

    test('reads the shelves', () async {
      for (final name in [
        'discover_trending',
        'discover_movies',
        'discover_tv',
        'discover_movies_upcoming',
        'discover_tv_upcoming',
        'search',
      ]) {
        final http = _jellyseerr()
          ..set(
            'GET api/v1/settings/public',
            _recorded('settings_public_4k_cached', 200),
          );
        final route = switch (name) {
          'discover_trending' => 'discover/trending',
          'discover_movies' => 'discover/movies',
          'discover_tv' => 'discover/tv',
          'discover_movies_upcoming' => 'discover/movies/upcoming',
          'discover_tv_upcoming' => 'discover/tv/upcoming',
          _ => 'search',
        };
        http.set('GET api/v1/$route', _recorded(name, 200));
        final provider = discovery(http);

        final page = valueOf(
          name == 'search'
              ? await provider.search('matrix')
              : await provider.discover(switch (name) {
                  'discover_trending' => DiscoveryCategory.trending,
                  'discover_movies' => DiscoveryCategory.popularMovies,
                  'discover_tv' => DiscoveryCategory.popularSeries,
                  'discover_movies_upcoming' =>
                    DiscoveryCategory.upcomingMovies,
                  _ => DiscoveryCategory.upcomingSeries,
                }),
        );

        expect(page.items, isNotEmpty, reason: name);
      }
    });
  });

  group('Seerr 3.5.2, recorded on 2026-12-12 and 13', () {
    test(
      'keeps its 409 for a retry of a request that has not failed',
      () async {
        final http = FakeSeerr()
          ..set(
            'POST api/v1/request/9/retry',
            _recorded('retry_not_failed', 409, Product.seerr),
          );

        final failure = failureOf(await requests(http).retry(9));

        expect(failure, isA<Conflict>());
      },
    );

    test('reads the refusals of an approval and of an issue', () async {
      final forbidden = FakeSeerr()
        ..set(
          'POST api/v1/request/9/approve',
          _recorded('approve_forbidden', 403, Product.seerr),
        );
      final missing = FakeSeerr()
        ..set(
          'POST api/v1/request/9/approve',
          _recorded('approve_missing', 404, Product.seerr),
        );
      final issue = FakeSeerr()
        ..set(
          'POST api/v1/issue',
          _recorded('issue_forbidden', 403, Product.seerr),
        );

      expect(failureOf(await requests(forbidden).approve(9)), isA<Forbidden>());
      expect(failureOf(await requests(missing).approve(9)), isA<NotFound>());
      expect(
        failureOf(
          await requests(issue)
              .reportIssue(title(mediaId: 4), IssueType.other, 'No'),
        ),
        isA<Forbidden>(),
      );
    });

    test('reads a reopened issue and the used-up quota', () async {
      final http = FakeSeerr()
        ..set(
          'POST api/v1/issue/1/open',
          _recorded('issue_reopened', 200, Product.seerr),
        )
        ..set(
          'GET api/v1/auth/me',
          _recorded('auth_me_member', 200, Product.seerr),
        )
        ..set(
          'GET api/v1/user/2/quota',
          _recorded('quota_exhausted', 200, Product.seerr),
        );
      final provider = requests(http);

      expectOk(await provider.setIssueStatus(1, IssueStatus.open));
      expect(valueOf(await provider.quota()).movies?.used, 1);
    });
  });
}
