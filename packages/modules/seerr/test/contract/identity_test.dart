import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/seerr_module.dart';

import 'support.dart';

const _movies = ServicePermission.requestMovies;
const _series = ServicePermission.requestSeries;
const _movies4k = ServicePermission.request4kMovies;
const _series4k = ServicePermission.request4kSeries;
const _manage = ServicePermission.manageRequests;
const _viewRequests = ServicePermission.viewRequests;
const _approveMovies = ServicePermission.autoApproveMovies;
const _approveSeries = ServicePermission.autoApproveSeries;
const _approve4kMovies = ServicePermission.autoApprove4kMovies;
const _approve4kSeries = ServicePermission.autoApprove4kSeries;
const _report = ServicePermission.reportIssues;
const _view = ServicePermission.viewIssues;
const _resolve = ServicePermission.manageIssues;
const _choose = ServicePermission.chooseDestination;

FakeSeerr _server(
  int permissions, {
  Product product = Product.seerr,
  bool movie4k = true,
  bool series4k = true,
}) => FakeSeerr(product: product)
  ..set(
    'GET api/v1/auth/me',
    json({...recorded('auth_me_member', product), 'permissions': permissions}),
  )
  ..set(
    'GET api/v1/settings/public',
    json(
      publicSettings(product: product, movie4k: movie4k, series4k: series4k),
    ),
  );

Future<Set<ServicePermission>> _granted(FakeSeerr http) async =>
    valueOf(await SeerrModule().probe(contextOf(http))).session!.permissions;

void main() {
  group('permission bits', () {
    final cases = <String, (int, Set<ServicePermission>)>{
      'none': (0, {}),
      'administrator': (Bits.admin, {...ServicePermission.values}),
      'request': (Bits.request, {_movies, _series}),
      'request movies': (Bits.requestMovie, {_movies}),
      'request series': (Bits.requestTv, {_series}),
      '4K': (Bits.request4k, {_movies4k, _series4k}),
      '4K movies': (Bits.request4kMovie, {_movies4k}),
      '4K series': (Bits.request4kTv, {_series4k}),
      'manage requests': (
        Bits.manageRequests,
        {
          _manage,
          _viewRequests,
          _approveMovies,
          _approveSeries,
          _approve4kMovies,
          _approve4kSeries,
          _choose,
        },
      ),
      'request advanced': (Bits.requestAdvanced, {_choose}),
      'auto-approve': (Bits.autoApprove, {_approveMovies, _approveSeries}),
      'auto-approve movies': (Bits.autoApproveMovie, {_approveMovies}),
      'auto-approve series': (Bits.autoApproveTv, {_approveSeries}),
      'auto-approve 4K': (
        Bits.autoApprove4k,
        {_approve4kMovies, _approve4kSeries},
      ),
      'auto-approve 4K movies': (Bits.autoApprove4kMovie, {_approve4kMovies}),
      'auto-approve 4K series': (Bits.autoApprove4kTv, {_approve4kSeries}),
      'create issues': (Bits.createIssues, {_report, _view}),
      'view issues': (Bits.viewIssues, {_view}),
      'manage issues': (Bits.manageIssues, {_report, _view, _resolve}),
      'bits the app has no use for': (Bits.manageUsers, {}),
      'view requests': (Bits.requestView, {_viewRequests}),
      'several': (
        Bits.request | Bits.request4kTv | Bits.createIssues,
        {_movies, _series, _series4k, _report, _view},
      ),
    };
    for (final MapEntry(key: name, value: (bits, expected)) in cases.entries) {
      test('map $name', () async {
        expect(await _granted(_server(bits)), expected);
      });
    }

    for (final product in Product.values) {
      test(
        'of an account that approves its own requests on ${product.label}',
        () async {
          final http = _server(
            Bits.autoApproveMovie | Bits.autoApprove4kTv,
            product: product,
          );

          expect(await _granted(http), {_approveMovies, _approve4kSeries});
        },
      );

      test('of an administrator of ${product.label}', () async {
        final http = _server(Bits.admin, product: product);

        expect(await _granted(http), {...ServicePermission.values});
      });
    }
  });

  group('the right to choose a server and a quality profile', () {
    Future<Set<ServicePermission>> recordedAs(String name) async {
      final http = FakeSeerr()
        ..set('GET api/v1/auth/me', ok(fixture(name)))
        ..set(
          'GET api/v1/settings/public',
          json(publicSettings(movie4k: true, series4k: true)),
        );
      return _granted(http);
    }

    test('belongs to the recorded account with the advanced right', () async {
      expect(await recordedAs('auth_me_advanced'), contains(_choose));
    });

    test('is not held by the recorded member', () async {
      expect(await recordedAs('auth_me_member'), isNot(contains(_choose)));
    });

    test('is not held by a member with every other request right', () async {
      final others =
          Bits.request |
          Bits.autoApprove |
          Bits.request4k |
          Bits.autoApprove4k |
          Bits.requestView |
          Bits.manageUsers;

      expect(await _granted(_server(others)), isNot(contains(_choose)));
    });

    for (final product in Product.values) {
      test('is held by an administrator of ${product.label}', () async {
        expect(
          await _granted(_server(Bits.admin, product: product)),
          contains(_choose),
        );
      });
    }
  });

  group('4K', () {
    test('is not offered for movies without a 4K server', () async {
      final granted = await _granted(_server(Bits.admin, movie4k: false));

      expect(granted, isNot(contains(_movies4k)));
      expect(granted, containsAll([_movies, _series4k]));
    });

    test('is not offered for series without a 4K server', () async {
      final granted = await _granted(_server(Bits.admin, series4k: false));

      expect(granted, isNot(contains(_series4k)));
      expect(granted, containsAll([_series, _movies4k]));
    });
  });

  group('session', () {
    for (final product in Product.values) {
      test('reads the identity from ${product.label}', () async {
        final me = recorded('auth_me_member', product);
        final http = FakeSeerr(product: product)
          ..set('GET api/v1/auth/me', json(me))
          ..set(
            'GET api/v1/user/${me['id']}/quota',
            ok(fixture('quota_used', product)),
          );

        final user = valueOf(await requests(http).session());

        expect(user.id, me['id']);
        expect(user.name, me['displayName']);
        expect(user.permissions, {_movies, _series, _report, _view});
        expect(http.writes, isEmpty);
      });
    }
  });

  group('quota', () {
    FakeSeerr server(Product product, Map<String, Object?> quota) {
      final id = recorded('auth_me_member', product)['id'];
      return FakeSeerr(product: product)
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_member', product)))
        ..set('GET api/v1/user/$id/quota', json(quota));
    }

    for (final product in Product.values) {
      test('of the signed-in user of ${product.label}', () async {
        final http = server(product, recorded('quota_used', product));

        final quota = valueOf(await requests(http).quota());

        expect(quota.movies?.used, 2);
        expect(quota.movies?.limit, 2);
        expect(quota.movies?.days, 7);
        expect(quota.series?.used, 2);
        expect(quota.series?.limit, 3);
        expect(quota.series?.days, 7);
      });
    }

    test('without a limit', () async {
      final http = server(Product.seerr, {
        'movie': {'used': 0, 'restricted': false},
        'tv': {'limit': 0, 'used': 0, 'restricted': false},
      });

      final quota = valueOf(await requests(http).quota());

      expect(quota.movies?.limit, isNull);
      expect(quota.series?.limit, isNull);
    });
  });
}
