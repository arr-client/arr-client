import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _movie = 'seerr/titles/movie/19';
const _series = 'seerr/titles/series/1100';
const _advanced = 'auth_me_advanced';
const _approvedMovie =
    'This is approved as soon as you send it, so it can start downloading.';
const _heading = 'Where it goes';

Map<String, Object?> _wire(String name) => recorded(name);

List<Map<String, Object?>> _profiles(String name) => [
  for (final profile in _wire(name)['profiles']! as List<Object?>)
    profile! as Map<String, Object?>,
];

String _name(Map<String, Object?> profile) => profile['name']! as String;

HeldServer _server({
  String me = _advanced,
  bool twoServers = false,
  Answer? radarrServer,
}) {
  final listed = [
    for (final server in jsonDecode(fixture('service_radarr')) as List<Object?>)
      server! as Map<String, Object?>,
  ];
  final second = {
    ...listed.first,
    'id': 7,
    'name': 'Another server',
    'isDefault': false,
  };
  return HeldServer()
    ..set('GET api/v1/auth/me', ok(fixture(me)))
    ..set('GET api/v1/user/3/quota', ok(fixture('quota_used')))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
    ..set(
      'GET api/v1/movie/19',
      json({'id': 19, 'title': 'Metropolis', 'releaseDate': '1927-02-06'}),
    )
    ..set(
      'GET api/v1/tv/1100',
      json({...recorded('tv'), 'name': 'A series', 'mediaInfo': null}),
    )
    ..set(
      'GET api/v1/service/radarr',
      json(twoServers ? [listed.first, second, listed.last] : listed),
    )
    ..set(
      'GET api/v1/service/radarr/0',
      radarrServer ?? ok(fixture('service_radarr_server')),
    )
    ..set(
      'GET api/v1/service/radarr/1',
      ok(fixture('service_radarr_4k_server')),
    )
    ..set('GET api/v1/service/radarr/7', ok(fixture('service_radarr_server')))
    ..set('GET api/v1/service/sonarr', ok(fixture('service_sonarr')))
    ..set('GET api/v1/service/sonarr/0', ok(fixture('service_sonarr_server')))
    ..set(
      'POST api/v1/request',
      answered(201, fixture('request_created_chosen')),
    );
}

Future<void> _open(
  WidgetTester tester,
  FakeSeerr server, {
  String at = _movie,
  bool is4k = false,
  Size size = const Size(400, 2400),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) async {
  final router = await openSeerr(
    tester,
    server,
    size: size,
    textScale: textScale,
    brightness: brightness,
    trueBlack: trueBlack,
  );
  unawaited(router.push('/instances/i1/$at/request?is4k=$is4k'));
  await settle(tester);
}

Finder _profile(int id) => find.byKey(ValueKey('profile-$id'));

Finder _serverOption(int id) => find.byKey(ValueKey('server-$id'));

Future<void> _pick(WidgetTester tester, Finder option) async {
  await tester.ensureVisible(option);
  await tapOn(tester, option);
}

void main() {
  group('the request form offers a server and a quality profile', () {
    testWidgets('by name, to an account that holds the right', (tester) async {
      final server = _server();

      await _open(tester, server);

      final names = _profiles('service_radarr_server').map(_name);
      expect(find.text(_heading), findsOneWidget);
      expect(find.text('Quality profile'), findsOneWidget);
      expect(find.text('Server'), findsNothing);
      for (final name in names) {
        expect(find.text(name), findsWidgets);
      }
      expect(find.textContaining('The server\'s default'), findsOneWidget);
      expect(find.text(_approvedMovie), findsOneWidget);
    });

    testWidgets('and names the profile the server uses by itself', (
      tester,
    ) async {
      final server = _server();
      final wire = _wire('service_radarr_server');
      final id = (wire['server']! as Map<String, Object?>)['activeProfileId'];
      final name = _name(
        _profiles('service_radarr_server')
            .singleWhere((profile) => profile['id'] == id),
      );

      await _open(tester, server);

      expect(find.text('The server\'s default: $name'), findsOneWidget);
    });

    testWidgets('sends the chosen profile and the server it belongs to', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      final chosen = _wire('request_created_chosen');

      await _pick(tester, _profile(chosen['profileId']! as int));
      await tapOn(tester, filledButton('Request movie'));

      expect(sent(server.writes.single), {
        'mediaType': 'movie',
        'mediaId': 19,
        'is4k': false,
        'serverId': chosen['serverId'],
        'profileId': chosen['profileId'],
      });
    });

    testWidgets('and sends neither where nothing was chosen', (tester) async {
      final server = _server();
      await _open(tester, server);

      await tapOn(tester, filledButton('Request movie'));

      final body = sent(server.writes.single);
      expect(body.containsKey('serverId'), isFalse);
      expect(body.containsKey('profileId'), isFalse);
    });

    testWidgets('and sends nothing where the default is chosen again', (
      tester,
    ) async {
      final server = _server();
      await _open(tester, server);
      await _pick(tester, _profile(3));

      await _pick(tester, find.byKey(const ValueKey('profile-default')));
      await tapOn(tester, filledButton('Request movie'));

      final body = sent(server.writes.single);
      expect(body.containsKey('serverId'), isFalse);
      expect(body.containsKey('profileId'), isFalse);
    });

    testWidgets('and says the folder is the server\'s own', (tester) async {
      await _open(tester, _server());

      expect(
        find.text(
          'Only the server and the quality profile can be chosen. '
          'The folder is the server\'s own.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('and shows no folder, address or key', (tester) async {
      await _open(tester, _server());

      final wire = _wire('service_radarr_server');
      final folders = wire['rootFolders']! as List<Object?>;
      final path = (folders.first! as Map<String, Object?>)['path']! as String;
      expect(find.textContaining(path), findsNothing);
      expect(find.textContaining('http'), findsNothing);
      expect(find.textContaining('redacted.invalid'), findsNothing);
    });

    testWidgets('and a manager holds the right too', (tester) async {
      final server = _server(me: 'auth_me_admin');

      await _open(tester, server);

      expect(find.text(_heading), findsOneWidget);
    });
  });

  group('the request form offers no choice', () {
    testWidgets('to an account without the right, and reads no server', (
      tester,
    ) async {
      final server = _server(me: 'auth_me_member')
        ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')));

      await _open(tester, server);

      expect(find.text(_heading), findsNothing);
      expect(find.text('Request movie'), findsOneWidget);
      expect(server.reads('service/radarr'), isEmpty);
      expect(server.reads('service/radarr/0'), isEmpty);
    });

    testWidgets('where the one server has one profile (edited copy)', (
      tester,
    ) async {
      final wire = _wire('service_radarr_server');
      final single = {
        ...wire,
        'profiles': [_profiles('service_radarr_server').first],
      };
      final server = _server(radarrServer: json(single));

      await _open(tester, server);

      expect(find.text(_heading), findsNothing);
      await tapOn(tester, filledButton('Request movie'));
      expect(sent(server.writes.single).containsKey('serverId'), isFalse);
    });
  });

  group('with several servers', () {
    testWidgets('lists each by name and marks the default', (tester) async {
      final server = _server(twoServers: true);

      await _open(tester, server);

      final listed = jsonDecode(fixture('service_radarr')) as List<Object?>;
      final first = (listed.first! as Map<String, Object?>)['name'];
      expect(find.text('Server'), findsOneWidget);
      expect(find.text('$first (default)'), findsOneWidget);
      expect(find.text('Another server'), findsOneWidget);
      expect(_serverOption(1), findsNothing);
    });

    testWidgets('sends the server chosen, and not the profile of another', (
      tester,
    ) async {
      final server = _server(twoServers: true);
      await _open(tester, server);
      await _pick(tester, _profile(3));

      await _pick(tester, _serverOption(7));
      await tapOn(tester, filledButton('Request movie'));

      final body = sent(server.writes.single);
      expect(body['serverId'], 7);
      expect(body.containsKey('profileId'), isFalse);
    });

    testWidgets('sends the profile chosen on the second server', (
      tester,
    ) async {
      final server = _server(twoServers: true);
      await _open(tester, server);

      await _pick(tester, _serverOption(7));
      await _pick(tester, _profile(2));
      await tapOn(tester, filledButton('Request movie'));

      final body = sent(server.writes.single);
      expect(body['serverId'], 7);
      expect(body['profileId'], 2);
    });
  });

  group('for 4K and for a series', () {
    testWidgets('a 4K request is offered the 4K server only', (tester) async {
      final server = _server(
        me: 'auth_me_admin',
      )..set('GET api/v1/settings/public', json(publicSettings(movie4k: true)));
      await _open(tester, server, is4k: true);

      await _pick(tester, _profile(6));
      await tapOn(tester, filledButton('Request movie'));

      final body = sent(server.writes.single);
      expect(body['is4k'], isTrue);
      expect(body['serverId'], 1);
      expect(body['profileId'], 6);
      expect(server.reads('service/radarr/0'), isEmpty);
    });

    testWidgets('a series is offered Sonarr and sends its seasons too', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'POST api/v1/request',
          answered(201, fixture('request_created_chosen_tv')),
        );
      await _open(tester, server, at: _series);

      await tapOn(tester, find.text('All seasons'));
      await _pick(tester, _profile(2));
      await tapOn(tester, filledButton('Request 2 seasons'));

      final body = sent(server.writes.single);
      expect(body['mediaType'], 'tv');
      expect(body['seasons'], [1, 2]);
      expect(body['serverId'], 0);
      expect(body['profileId'], 2);
      expect(server.reads('service/radarr'), isEmpty);
    });
  });

  group('names the server gave', () {
    const long =
        'A very long name for a quality profile that goes on and on and on '
        'without any break so that it must wrap on a narrow screen';
    const names = [
      '',
      '   ',
      long,
      'اللغة العربية للملف',
      '<b>bold</b> &amp; <script>x</script>',
    ];

    HeldServer named() {
      final detail = {
        ..._wire('service_radarr_server'),
        'profiles': [
          for (final (index, name) in names.indexed)
            {'id': index + 1, 'name': name},
        ],
      };
      final listed = [
        for (final server
            in jsonDecode(fixture('service_radarr')) as List<Object?>)
          server! as Map<String, Object?>,
      ];
      return _server(twoServers: true, radarrServer: json(detail))..set(
        'GET api/v1/service/radarr',
        json([
          {...listed.first, 'name': '  '},
          {...listed.first, 'id': 7, 'name': '', 'isDefault': false},
          listed.last,
        ]),
      );
    }

    testWidgets('fall back to a plain number where blank (edited copy)', (
      tester,
    ) async {
      await _open(tester, named());

      expect(find.text('Server 1 (default)'), findsOneWidget);
      expect(find.text('Server 2'), findsOneWidget);
      expect(find.text('Profile 1'), findsOneWidget);
      expect(find.text('Profile 2'), findsOneWidget);
      expect(find.bySemanticsLabel('Profile 1'), findsWidgets);
    });

    testWidgets('are shown as plain text, long or right to left or '
        'like markup (edited copy)', (tester) async {
      await _open(tester, named());

      expect(find.text(long), findsOneWidget);
      expect(find.text('اللغة العربية للملف'), findsOneWidget);
      expect(find.text('<b>bold</b> &amp; <script>x</script>'), findsOneWidget);
    });

    testWidgets('fit 320 dp at 300% text (edited copy)', (tester) async {
      await _open(tester, named(), size: const Size(320, 640), textScale: 3);

      await tester.scrollUntilVisible(
        find.text(long),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('a request that fails to send', () {
    Future<void> sendWith(WidgetTester tester, Answer answer) async {
      final server = _server()..set('POST api/v1/request', answer);
      await _open(tester, server);
      await tapOn(tester, filledButton('Request movie'));
    }

    void expectNoAddress() {
      expect(find.textContaining('10.1.2.3'), findsNothing);
      expect(find.textContaining('7878'), findsNothing);
      expect(find.textContaining('radarr.lan'), findsNothing);
      expect(find.textContaining('ECONNREFUSED'), findsNothing);
    }

    testWidgets('shows only the app\'s words for a server error, with an '
        'address in the answer (edited copy)', (tester) async {
      await sendWith(
        tester,
        unsent(
          const ServerError(
            statusCode: 500,
            message: 'connect ECONNREFUSED 10.1.2.3:7878 radarr.lan',
          ),
        ),
      );

      expect(find.textContaining('Metropolis was not requested.'), findsOne);
      expectNoAddress();
    });

    testWidgets('withholds a refusal that names an address (edited copy)', (
      tester,
    ) async {
      await sendWith(
        tester,
        answered(
          403,
          '{"message":"Radarr at radarr.lan:7878 refused: ECONNREFUSED 10.1.2.3"}',
        ),
      );

      expect(find.textContaining('Metropolis was not requested.'), findsOne);
      expect(find.textContaining('The server says'), findsNothing);
      expectNoAddress();
    });

    testWidgets('still shows the recorded refusal in the server\'s words', (
      tester,
    ) async {
      await sendWith(tester, answered(403, fixture('request_over_quota')));

      expect(
        find.text(
          'Metropolis was not requested. The server says: '
          'Movie Quota exceeded.',
        ),
        findsOneWidget,
      );
    });
  });

  group('where the servers cannot be read', () {
    testWidgets('and never shows the text the server sent (edited copy)', (
      tester,
    ) async {
      final server = _server(
        radarrServer: answered(
          500,
          '{"message":"connect ECONNREFUSED 10.1.2.3:7878 for radarr.lan:7878"}',
        ),
      );

      await _open(tester, server);

      expect(find.textContaining('could not be read'), findsOneWidget);
      expect(find.textContaining('10.1.2.3'), findsNothing);
      expect(find.textContaining('7878'), findsNothing);
      expect(find.textContaining('radarr.lan'), findsNothing);
    });

    testWidgets('says so and still lets the request go with the defaults', (
      tester,
    ) async {
      final server = _server(
        radarrServer: answered(500, fixture('service_unreadable')),
      );

      await _open(tester, server);

      expect(
        find.textContaining(
          'The servers Seerr offers could not be read, so the request goes to '
          'Seerr\'s default server and quality profile.',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      await tapOn(tester, filledButton('Request movie'));
      expect(sent(server.writes.single).containsKey('serverId'), isFalse);
    });

    testWidgets('and reads them again on Retry', (tester) async {
      final server = _server(
        radarrServer: answered(500, fixture('service_unreadable')),
      );
      await _open(tester, server);
      server.set(
        'GET api/v1/service/radarr/0',
        ok(fixture('service_radarr_server')),
      );

      await tapOn(tester, find.text('Retry'));

      expect(find.text(_heading), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    });

    testWidgets('keeps the button off while they are being read', (
      tester,
    ) async {
      final server = _server();
      server.held['GET api/v1/service/radarr'] = Completer<void>();
      final router = await openSeerr(
        tester,
        server,
        size: const Size(400, 2400),
      );
      unawaited(router.push('/instances/i1/$_movie/request?is4k=false'));
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(find.text('Reading the servers Seerr offers'), findsOneWidget);
      expect(filledEnabled(tester, 'Request movie'), isFalse);

      server.held['GET api/v1/service/radarr']!.complete();
      await settle(tester);

      expect(filledEnabled(tester, 'Request movie'), isTrue);
    });
  });

  group('fits 320 dp at 300% text', () {
    final themes = {
      'light': (Brightness.light, false),
      'dark': (Brightness.dark, false),
      'true black': (Brightness.dark, true),
    };
    for (final MapEntry(key: name, value: (brightness, trueBlack))
        in themes.entries) {
      testWidgets('in the $name theme, with two servers', (tester) async {
        final server = _server(twoServers: true);
        await _open(
          tester,
          server,
          size: const Size(320, 640),
          textScale: 3,
          brightness: brightness,
          trueBlack: trueBlack,
        );

        expect(tester.takeException(), isNull);
        for (final id in [7, 3]) {
          await tester.scrollUntilVisible(
            id == 7 ? _serverOption(id) : _profile(id),
            100,
            scrollable: find.byType(Scrollable).last,
          );
        }
        await tester.scrollUntilVisible(
          find.textContaining('The folder is the server'),
          100,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text(_heading), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
