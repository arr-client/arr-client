import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

const _series = DiscoveryRef(
  mediaType: DiscoveryMediaType.series,
  tmdbId: 1100,
);

DiscoveryRef _movie(int id) =>
    DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: id);

RequestLookup _lookup(FakeSeerr http) {
  final provider = requests(http);
  if (provider is! RequestLookup) {
    throw StateError('Seerr offers no request lookup');
  }
  return provider;
}

Map<String, Object?> _requestedBy(
  Map<String, Object?> title,
  int user,
  String name,
) {
  final info = Map<String, Object?>.from(
    title['mediaInfo']! as Map<String, Object?>,
  );
  final first =
      (info['requests']! as List<Object?>).first! as Map<String, Object?>;
  info['requests'] = [
    {
      ...first,
      'requestedBy': {
        ...(first['requestedBy']! as Map<String, Object?>),
        'id': user,
        'displayName': name,
      },
    },
  ];
  return {...title, 'mediaInfo': info};
}

void main() {
  group('the recorded series of Seerr 3.5.2', () {
    FakeSeerr server({String me = 'auth_me_admin'}) => FakeSeerr()
      ..set('GET api/v1/auth/me', ok(fixture(me)))
      ..set('GET api/v1/tv/1100', json(recorded('tv')));

    test('names the request, its state and its requester', () async {
      final found = valueOf(await _lookup(server()).requestsOf(_series));

      expect(found.ref, _series);
      expect(found.entries, hasLength(1));
      expect(found.entries.single.status, RequestStatus.pending);
      expect(found.entries.single.is4k, isFalse);
      expect(found.entries.single.requester, 'redacted-10');
      expect(found.availability, Availability.pending);
      expect(found.availability4k, Availability.unknown);
    });

    test('is one read of the series and one of the account', () async {
      final http = server();

      await _lookup(http).requestsOf(_series);

      expect(http.requests.map((request) => request.path).toSet(), {
        'api/v1/tv/1100',
        'api/v1/auth/me',
      });
      expect(http.reads('tv/1100'), hasLength(1));
      expect(http.reads('auth/me'), hasLength(1));
      expect(http.writes, isEmpty);
    });

    test('asks with the short timeout of the lookup', () async {
      final http = server();

      await _lookup(http).requestsOf(_series);

      expect(RequestLookup.readTimeout, const Duration(seconds: 8));
      expect([
        for (final request in http.requests) request.timeout,
      ], everyElement(RequestLookup.readTimeout));
      expect(http.requests, hasLength(2));
    });

    test('shows an account its own request', () async {
      final found = valueOf(
        await _lookup(server(me: 'auth_me_member')).requestsOf(_series),
      );

      expect(found.entries.single.status, RequestStatus.pending);
    });

    test('hides the request of another account from an account without the '
        'right (an edited copy of the recording)', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_member')))
        ..set(
          'GET api/v1/tv/1100',
          json(_requestedBy(recorded('tv'), 7, 'Someone else')),
        );

      final found = valueOf(await _lookup(http).requestsOf(_series));

      expect(found.entries, isEmpty);
      expect(found.isEmpty, isTrue);
    });

    test('shows an administrator the request of another account (an edited '
        'copy of the recording)', () async {
      final http = FakeSeerr()
        ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
        ..set(
          'GET api/v1/tv/1100',
          json(_requestedBy(recorded('tv'), 7, 'Someone else')),
        );

      final found = valueOf(await _lookup(http).requestsOf(_series));

      expect(found.entries.single.requester, 'Someone else');
    });

    test('shows no request when the account cannot be read', () async {
      final http = server()..set('GET api/v1/auth/me', json({}, status: 403));

      final found = valueOf(await _lookup(http).requestsOf(_series));

      expect(found.entries, isEmpty);
    });
  });

  group('the recorded movies of Seerr 3.5.2', () {
    FakeSeerr server() => FakeSeerr()
      ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
      ..set('GET api/v1/movie/653', ok(fixture('movie_4k')))
      ..set('GET api/v1/movie/19', ok(fixture('movie_unknown')));

    test('reads a failed request of the 4K version', () async {
      final found = valueOf(await _lookup(server()).requestsOf(_movie(653)));

      expect(found.newest(is4k: false), isNull);
      expect(found.newest(is4k: true)?.status, RequestStatus.failed);
    });

    test('says nothing of a movie nobody requested', () async {
      final found = valueOf(await _lookup(server()).requestsOf(_movie(19)));

      expect(found.isEmpty, isTrue);
    });

    test('is a not-found failure for a movie Seerr does not know', () async {
      final http = server()
        ..set('GET api/v1/movie/5', json({'status': 404}, status: 404));

      expect(
        failureOf(await _lookup(http).requestsOf(_movie(5))),
        isA<NotFound>(),
      );
    });

    test('is a failure when the server fails', () async {
      final http = server()..set('GET api/v1/movie/5', json({}, status: 500));

      expect(
        failureOf(await _lookup(http).requestsOf(_movie(5))),
        isA<ServerError>(),
      );
    });

    test('is a failure when the answer is not a title', () async {
      final http = server()..set('GET api/v1/movie/5', ok('[]'));

      expect(
        failureOf(await _lookup(http).requestsOf(_movie(5))),
        isA<MalformedResponse>(),
      );
    });
  });

  for (final product in [Product.jellyseerr, Product.overseerr]) {
    test(
      'reads the recorded movie of ${product.label} ${product.version}',
      () async {
        final http = FakeSeerr(product: product)
          ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin', product)))
          ..set(
            'GET api/v1/movie/10331',
            ok(fixture('movie_requested', product)),
          );

        final found = valueOf(await _lookup(http).requestsOf(_movie(10331)));

        expect(found.entries.single.status, RequestStatus.pending);
        expect(found.availability, Availability.pending);
        expect(http.writes, isEmpty);
      },
    );
  }
}
