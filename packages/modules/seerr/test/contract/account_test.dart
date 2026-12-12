import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/src/adapters/account.dart';
import 'package:seerr/src/adapters/requests.dart';

import 'support.dart';

SeerrRequestAdapter _adapter(FakeSeerr http) =>
    requests(http) as SeerrRequestAdapter;

FakeSeerr _server(
  Product product, {
  String me = 'auth_me_member',
  String settings = 'settings_public_4k_cached',
}) {
  final id = recorded(me, product)['id'];
  return FakeSeerr(product: product)
    ..set('GET api/v1/auth/me', ok(fixture(me, product)))
    ..set('GET api/v1/settings/public', ok(fixture(settings, product)))
    ..set('GET api/v1/user/$id/quota', ok(fixture('quota_used', product)));
}

void main() {
  for (final product in Product.values) {
    test('reads a member of ${product.label}', () async {
      final http = _server(product);

      final account = valueOf(await _adapter(http).account());

      expect(account.name, recorded('auth_me_member', product)['displayName']);
      expect(account.kind, SeerrAccountKind.local);
      expect(account.isAdministrator, isFalse);
      expect(account.permissions, {
        ServicePermission.requestMovies,
        ServicePermission.requestSeries,
        ServicePermission.reportIssues,
        ServicePermission.viewIssues,
      });
      expect(account.quota?.movies?.limit, 2);
      expect(account.quota?.series?.limit, 3);
      expect(http.writes, isEmpty);
      expect(
        [for (final request in http.requests) request.path],
        containsAll([
          'api/v1/auth/me',
          'api/v1/settings/public',
          'api/v1/user/${recorded('auth_me_member', product)['id']}/quota',
        ]),
      );
    });

    test('reads the administrator of ${product.label}', () async {
      final http = _server(product, me: 'auth_me_admin');

      final account = valueOf(await _adapter(http).account());

      expect(account.isAdministrator, isTrue);
      expect(account.permissions, {...ServicePermission.values});
      expect(account.movie4kOffered, isTrue);
      expect(account.series4kOffered, isTrue);
    });
  }

  test('names a Jellyfin account', () async {
    final http = _server(Product.seerr, me: 'auth_me_admin');

    final account = valueOf(await _adapter(http).account());

    expect(account.kind, SeerrAccountKind.jellyfin);
  });

  test('leaves 4K out where Seerr has no 4K server', () async {
    final http = _server(
      Product.seerr,
      me: 'auth_me_admin',
      settings: 'settings_public',
    );

    final account = valueOf(await _adapter(http).account());

    expect(account.movie4kOffered, isFalse);
    expect(account.series4kOffered, isFalse);
    expect(
      account.permissions,
      isNot(contains(ServicePermission.request4kMovies)),
    );
    expect(
      account.permissions,
      isNot(contains(ServicePermission.request4kSeries)),
    );
  });

  group('on an edited copy of a recorded answer', () {
    final kinds = {
      1: SeerrAccountKind.plex,
      2: SeerrAccountKind.local,
      3: SeerrAccountKind.jellyfin,
      4: SeerrAccountKind.emby,
      9: SeerrAccountKind.unknown,
    };
    for (final MapEntry(key: type, value: kind) in kinds.entries) {
      test('userType $type is $kind', () async {
        final http = _server(Product.seerr)
          ..set(
            'GET api/v1/auth/me',
            json({...recorded('auth_me_member'), 'userType': type}),
          );

        expect(valueOf(await _adapter(http).account()).kind, kind);
      });
    }

    for (final name in ['someone@example.test', 'a@b.c', 'x@y.z.org']) {
      test('displayName $name is an email and is not kept', () async {
        final http = _server(Product.seerr)
          ..set(
            'GET api/v1/auth/me',
            json({...recorded('auth_me_member'), 'displayName': name}),
          );

        expect(valueOf(await _adapter(http).account()).name, '');
      });
    }

    test('a name with an at sign and no dot after it is kept', () async {
      final http = _server(Product.seerr)
        ..set(
          'GET api/v1/auth/me',
          json({...recorded('auth_me_member'), 'displayName': 'at@home'}),
        );

      expect(valueOf(await _adapter(http).account()).name, 'at@home');
    });

    test('issues of others are seen with the view or manage right', () async {
      for (final (bits, all) in [
        (Bits.createIssues, false),
        (Bits.viewIssues, true),
        (Bits.manageIssues, true),
        (Bits.admin, true),
        (0, false),
      ]) {
        final http = _server(Product.seerr)
          ..set(
            'GET api/v1/auth/me',
            json({...recorded('auth_me_member'), 'permissions': bits}),
          );

        expect(
          valueOf(await _adapter(http).account()).seesAllIssues,
          all,
          reason: '$bits',
        );
      }
    });

    test('a missing userType is not recognised', () async {
      final http = _server(Product.seerr)
        ..set(
          'GET api/v1/auth/me',
          json({...recorded('auth_me_member')}..remove('userType')),
        );

      expect(
        valueOf(await _adapter(http).account()).kind,
        SeerrAccountKind.unknown,
      );
    });

    test('a member that may approve and manage issues', () async {
      final http = _server(Product.seerr)
        ..set(
          'GET api/v1/auth/me',
          json({
            ...recorded('auth_me_member'),
            'permissions': Bits.autoApproveMovie | Bits.manageIssues,
          }),
        );

      final account = valueOf(await _adapter(http).account());

      expect(account.isAdministrator, isFalse);
      expect(account.permissions, {
        ServicePermission.autoApproveMovies,
        ServicePermission.reportIssues,
        ServicePermission.viewIssues,
        ServicePermission.manageIssues,
      });
    });
  });

  test('keeps the account when the quota cannot be read', () async {
    final http = _server(Product.seerr)
      ..set('GET api/v1/user/2/quota', answered(500, '{}'));

    final account = valueOf(await _adapter(http).account());

    expect(account.quota, isNull);
    expect(account.name, isNotEmpty);
  });

  test('fails when auth/me cannot be read', () async {
    final http = _server(Product.seerr)
      ..set('GET api/v1/auth/me', answered(500, '{}'));

    final failure = failureOf(await _adapter(http).account());

    expect(failure, isA<ServerError>());
    expect((failure as ServerError).statusCode, 500);
  });

  test('fails when auth/me is not an account', () async {
    final http = _server(Product.seerr)
      ..set('GET api/v1/auth/me', json({'displayName': 'a'}));

    expect(failureOf(await _adapter(http).account()), isA<MalformedResponse>());
  });

  test('fails when the settings cannot be read', () async {
    final http = _server(Product.seerr)
      ..set('GET api/v1/settings/public', unsent(const Unreachable()));

    expect(failureOf(await _adapter(http).account()), const Unreachable());
  });
}
