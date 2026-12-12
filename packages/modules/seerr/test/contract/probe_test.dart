import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/seerr_module.dart';

import 'support.dart';

Future<Result<ProbeResult, ServiceFailure>> _probe(
  FakeSeerr http, {
  AuthKind authKind = AuthKind.apiKey,
}) => SeerrModule().probe(context(http, of: instance(authKind: authKind)));

Future<Result<ProbeResult, ServiceFailure>> _probeVersion(String version) =>
    _probe(
      FakeSeerr()..set(
        'GET api/v1/status',
        json({...recorded('status'), 'version': version}),
      ),
    );

Future<ServiceFailure> _failure(Answer answer) async =>
    failureOf(await _probe(FakeSeerr.always(answer)));

class _OldServer extends FakeSeerr {
  _OldServer(Product product, this.unknownParameter) : super(product: product);

  final Answer unknownParameter;

  @override
  Answer decide(ServiceRequest request) =>
      request.path == 'api/v1/status' && request.query.isNotEmpty
      ? unknownParameter
      : super.decide(request);
}

List<ServiceRequest> _statusReads(FakeSeerr http) => http.reads('status');

void main() {
  group('descriptor', () {
    test('identifies Seerr', () {
      final module = SeerrModule();

      expect(module.id, 'seerr');
      expect(module.descriptor.displayName, 'Seerr');
      expect(module.descriptor.category, ModuleCategory.requests);
      expect(module.descriptor.defaultPort, 5055);
    });

    test('states the supported minimum and the tested version', () {
      final descriptor = SeerrModule().descriptor;

      expect(descriptor.minimumVersion, '3.0');
      expect(descriptor.testedVersion, '3.5.2');
    });

    test(
      'takes a local account, a media server account, Quick Connect or a key',
      () {
        final module = SeerrModule();

        expect(
          module.descriptor.authKinds,
          unorderedEquals([
            AuthKind.userPassword,
            AuthKind.mediaServerAccount,
            AuthKind.quickConnect,
            AuthKind.apiKey,
          ]),
        );
        expect(module.sessionHandler, isNotNull);
        expect(module.descriptor.apiKeyHeader?.name, 'X-Api-Key');
        expect(module.descriptor.apiKeyHeader?.prefix, isEmpty);
      },
    );

    test('does not take every 403 for a rejected key', () {
      expect(SeerrModule().descriptor.apiKeyHeader?.rejectionStatus, isNull);
    });
  });

  group('success', () {
    for (final product in Product.values) {
      test('reports ${product.label} ${product.version}', () async {
        final http = FakeSeerr(product: product);

        final result = valueOf(await _probe(http));

        expect(result.product, product.label);
        expect(result.version, product.version);
        expect(result.newerThanTested, isFalse);
        expect(result.session, isNotNull);
      });
    }

    for (final authKind in [
      AuthKind.apiKey,
      AuthKind.userPassword,
      AuthKind.mediaServerAccount,
    ]) {
      test('only reads, with ${authKind.name}', () async {
        final http = FakeSeerr();

        valueOf(await _probe(http, authKind: authKind));

        expect(http.writes, isEmpty);
        expect(http.reads('status'), isNotEmpty);
        expect(http.reads('auth/me'), isNotEmpty);
      });
    }

    test('asks for the status without the server\'s update check', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/status', ok(fixture('status_quiet')));

      valueOf(await _probe(http));

      expect(_statusReads(http), hasLength(1));
      expect(_statusReads(http).single.query, {
        'checkUpdateAvailable': ['false'],
      });
    });

    for (final product in [Product.jellyseerr, Product.overseerr]) {
      test('reads ${product.label} again plainly when it refuses the '
          'parameter', () async {
        final http = _OldServer(
          product,
          answered(400, fixture('status_unknown_parameter', product)),
        );

        final result = valueOf(await _probe(http));

        expect(result.product, product.label);
        expect(result.version, product.version);
        expect(_statusReads(http).map((r) => r.query), [
          {
            'checkUpdateAvailable': ['false'],
          },
          isEmpty,
        ]);
      });
    }

    test('does not read again after another refusal', () async {
      final http = FakeSeerr.always(answered(403, fixture('auth_me_rejected')));

      await _probe(http);

      expect(_statusReads(http), hasLength(1));
    });

    test('offers discovery, requests and health to any identity', () async {
      final module = SeerrModule();
      for (final product in Product.values) {
        for (final name in ['auth_me_admin', 'auth_me_member']) {
          final http = FakeSeerr(product: product)
            ..set('GET api/v1/auth/me', ok(fixture(name, product)));
          final result = valueOf(await _probe(http));

          expect(module.capabilitiesFor(result, result.session), {
            CapabilityKind.discovery,
            CapabilityKind.request,
            CapabilityKind.health,
          });
        }
      }
    });

    test('provides both without a request', () {
      final http = FakeSeerr();
      final module = SeerrModule();

      expect(module.capability<DiscoveryProvider>(contextOf(http)), isNotNull);
      expect(module.capability<RequestProvider>(contextOf(http)), isNotNull);
      expect(module.capability<LibraryProvider>(contextOf(http)), isNull);
      expect(http.requests, isEmpty);
    });
  });

  group('version', () {
    final accepted = {
      '3.0.0': 'Seerr',
      '3.4.1': 'Seerr',
      '2.0.0': 'Jellyseerr',
      '2.5.2': 'Jellyseerr',
      '1.34.0': 'Overseerr',
    };
    for (final MapEntry(key: version, value: product) in accepted.entries) {
      test('accepts $product $version', () async {
        final result = valueOf(await _probeVersion(version));

        expect(result.product, product);
        expect(result.version, version);
        expect(result.newerThanTested, isFalse);
      });
    }

    final minimums = {
      '1.9.2': '1.34',
      '1.34.0': '1.34',
      '2.0.0': '2.0',
      '2.9.0': '2.0',
      '3.0.0': '3.0',
      '4.1.0': '3.0',
      'develop-0123456': '3.0',
    };
    for (final MapEntry(key: version, value: minimum) in minimums.entries) {
      test('the stored $version is told the minimum $minimum', () {
        expect(SeerrModule().descriptor.minimumFor(version), minimum);
      });
    }

    final refused = {'1.33.2': '1.34', '1.9.2': '1.34', '0.9.0': '1.34'};
    for (final MapEntry(key: version, value: minimum) in refused.entries) {
      test('refuses $version as too old, naming $minimum', () async {
        expect(
          failureOf(await _probeVersion(version)),
          isA<UnsupportedVersion>()
              .having((failure) => failure.version, 'version', version)
              .having((failure) => failure.minimum, 'minimum', minimum),
        );
      });
    }

    for (final version in [
      '3.5.3',
      '3.10.0',
      '4.0.0',
      '10.0.0',
      '2.8.0',
      '1.36.0',
    ]) {
      test('accepts $version with the newer-than-tested notice', () async {
        final result = valueOf(await _probeVersion(version));

        expect(result.newerThanTested, isTrue);
      });
    }
  });

  group('wrong service', () {
    test('recognises a server without the interface', () async {
      expect(
        await _failure(answered(404, '{"message":"Not Found"}')),
        isA<WrongService>(),
      );
    });

    final strangers = {
      'an empty object': '{}',
      'a list': '[]',
      'a number for a version': '{"version":3}',
      'a version that is none': '{"version":"soon"}',
      'plain text': 'OK',
    };
    for (final MapEntry(key: name, value: body) in strangers.entries) {
      test('recognises $name', () async {
        expect(
          await _failure(ok(body)),
          anyOf(isA<WrongService>(), isA<MalformedResponse>()),
        );
      });
    }
  });

  group('authentication', () {
    for (final authKind in [
      AuthKind.userPassword,
      AuthKind.mediaServerAccount,
    ]) {
      test('reports a refused ${authKind.name}', () async {
        final http = FakeSeerr()
          ..set(
            'GET api/v1/auth/me',
            answered(403, fixture('auth_me_rejected')),
          );

        expect(
          failureOf(await _probe(http, authKind: authKind)),
          isA<AuthFailed>(),
        );
        expect(http.reads('auth/me'), hasLength(1));
      });
    }

    test('does not take a firewall\'s page for a rejected API key', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/auth/me',
          answered(
            403,
            '<!DOCTYPE html><html><body>Blocked</body></html>',
            type: 'text/html',
          ),
        );

      expect(failureOf(await _probe(http)), isA<Forbidden>());
    });

    test('reports a request taken for anonymous', () async {
      final http = FakeSeerr()
        ..set(
          'GET api/v1/auth/me',
          answered(401, fixture('auth_me_anonymous')),
        );

      expect(failureOf(await _probe(http)), isA<AuthFailed>());
    });

    test('passes on a rejected login', () async {
      expect(await _failure(unsent(const AuthFailed())), isA<AuthFailed>());
    });
  });

  group('proxy page', () {
    const page = '<!DOCTYPE html><html><body>Sign in</body></html>';

    test('recognises a login page served as success', () async {
      expect(
        await _failure(answered(200, page, type: 'text/html')),
        isA<ProxyInterception>(),
      );
    });

    test('recognises a page without a content type', () async {
      expect(
        await _failure(answered(200, page, type: null)),
        anyOf(isA<ProxyInterception>(), isA<WrongService>()),
      );
    });
  });

  group('other failures of the client', () {
    for (final failure in <ServiceFailure>[
      const Unreachable(),
      const DnsFailure(),
      const Redirected(host: 'login.test'),
      const PermissionDenied(),
      const ServerError(statusCode: 500),
    ]) {
      test('passes on ${failure.runtimeType}', () async {
        expect(await _failure(unsent(failure)), same(failure));
      });
    }
  });
}
