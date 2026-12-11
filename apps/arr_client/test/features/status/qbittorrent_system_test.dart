library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arr_client/features/status/events_screen.dart';
import 'package:arr_client/features/status/status_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/support.dart';
import '../../text_fits.dart';
import 'support.dart';

const _fixtures = '../../packages/modules/qbittorrent/test/fixtures/5.3.1';

const _hostName = 'secret-host.example.com';

const _torrent = 'Private.Tracker.Show.S01E01.1080p-GRP';

const _longMessage =
    'ALongUnbrokenEventMessageFromTheServerThatMustWrapInsteadOfOverflowing';

String _fixture(String name) => File('$_fixtures/$name').readAsStringSync();

class _Server implements ServiceHttpClient {
  Result<ServiceResponse, HttpError>? failure;

  final asked = <String>[];

  final methods = <HttpMethod>{};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.substring('api/v2/'.length);
    asked.add(path);
    methods.add(request.method);
    if (failure != null) return failure!;
    final body = switch (path) {
      'app/version' => _fixture('app_version.txt'),
      'app/webapiVersion' => _fixture('app_webapi_version.txt'),
      'app/buildInfo' => _fixture('build_info.json'),
      'log/main' => jsonEncode(_lines()),
      'sync/maindata' => _fixture('maindata_full.json'),
      _ => fail('unexpected read $path'),
    };
    return Ok(
      ServiceResponse(
        statusCode: 200,
        headers: {
          'content-type': ['text/plain'],
        },
        bytes: Uint8List.fromList(utf8.encode(body)),
      ),
    );
  }

  List<Map<String, Object?>> _lines() => [
    {
      'id': 1,
      'message': 'qBittorrent v5.3.1 started',
      'timestamp': 1796992214,
      'type': 1,
    },
    {
      'id': 2,
      'message':
          'Torrent: "$_torrent". Tracker: "https://$_hostName/announce" '
          'from 10.1.2.3',
      'timestamp': 1796992300,
      'type': 4,
    },
    {'id': 3, 'message': _longMessage, 'timestamp': 1796992400, 'type': 8},
  ];
}

class _Fake extends Fake implements ArtworkLoader {}

class _Nav extends Fake implements AppNavigator {}

class _Cache extends Fake implements CacheScope {}

class _Log implements Logger {
  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {}
}

class _QbittorrentModule extends FakeModule {
  _QbittorrentModule(this.server)
    : super(
        'qbittorrent',
        category: ModuleCategory.downloadClient,
        offers: {CapabilityKind.health},
      );

  final _Server server;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    if (T != HealthProvider) return null;
    final real = InstanceContext(
      instance: context.instance,
      http: server,
      artwork: _Fake(),
      navigator: _Nav(),
      cache: _Cache(),
      logger: _Log(),
    );
    return QbittorrentModule().capability<T>(real);
  }
}

Future<StatusHarness> _start(
  WidgetTester tester,
  _Server server,
  Widget Function(String id) screen, {
  Size size = const Size(400, 4000),
  double textScale = 1,
  bool trueBlack = false,
}) async {
  final harness = await StatusHarness.start(
    tester,
    size: size,
    using: _QbittorrentModule(server),
  );
  await harness.pump(
    tester,
    screen: screen,
    textScale: textScale,
    trueBlack: trueBlack,
  );
  return harness;
}

StatusScreen _status(String id) => StatusScreen(instanceId: id);
EventsScreen _events(String id) => EventsScreen(instanceId: id);

void main() {
  testWidgets('the status page shows the versions qBittorrent 5.3.1 gave', (
    tester,
  ) async {
    final server = _Server();
    final harness = await _start(tester, server, _status);

    expect(find.text('About'), findsOneWidget);
    expect(find.textContaining('5.3.1'), findsWidgets);
    expect(find.text('Web API'), findsOneWidget);
    expect(find.text('2.16.2'), findsOneWidget);
    expect(find.text('libtorrent'), findsOneWidget);
    expect(find.text('2.1.3.0'), findsOneWidget);
    expect(find.text('Qt'), findsOneWidget);
    expect(find.text('App data folder'), findsNothing);
    expect(find.text('Root folders'), findsNothing);
    expect(find.text('Running now'), findsNothing);
    expect(find.text('Nothing is running on the server.'), findsNothing);
    expect(find.text('Scheduled tasks'), findsNothing);
    expect(find.text('Updates'), findsNothing);
    expect(find.text('Events'), findsOneWidget);
    expect(
      server.asked,
      containsAll(['app/version', 'app/webapiVersion', 'app/buildInfo']),
    );
    expect(server.methods, {HttpMethod.get});
    await harness.stop(tester);
  });

  testWidgets('the events page shows the log without name, host or address', (
    tester,
  ) async {
    final server = _Server();
    final harness = await _start(tester, server, _events);

    expect(find.textContaining(_longMessage), findsOneWidget);
    expect(find.textContaining('qBittorrent v5.3.1 started'), findsNothing);
    expect(find.textContaining('Torrent: [redacted]'), findsOneWidget);
    expect(find.textContaining(_torrent), findsNothing);
    expect(find.textContaining('secret-host'), findsNothing);
    expect(find.textContaining('10.1.2.3'), findsNothing);
    expect(server.asked, contains('log/main'));
    expect(server.methods, {HttpMethod.get});
    await harness.stop(tester);
  });

  testWidgets('an unreachable server on the events read shows a retry', (
    tester,
  ) async {
    final server = _Server()..failure = const Err(HttpError(Unreachable()));
    final harness = await _start(tester, server, _events);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining(_longMessage), findsNothing);
    server.failure = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(find.textContaining(_longMessage), findsOneWidget);
    await harness.stop(tester);
  });

  for (final (name, screen) in [('status', _status), ('events', _events)]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      for (final (theme, dark, trueBlack) in [
        ('light', false, false),
        ('dark', true, false),
        ('true black', true, true),
      ]) {
        testWidgets('the qBittorrent $name page is accessible at 320 dp and '
            '${(scale * 100).round()}% text in the $theme theme', (
          tester,
        ) async {
          tester.platformDispatcher.platformBrightnessTestValue = dark
              ? Brightness.dark
              : Brightness.light;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          final semantics = tester.ensureSemantics();
          final harness = await _start(
            tester,
            _Server(),
            screen,
            size: Size(320, name == 'events' ? 1400 : 640),
            textScale: scale,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          if (name == 'events') {
            expectTextFits(find.textContaining(_longMessage));
          }
          await expectAccessibleThroughout(tester, pages: 160);
          semantics.dispose();
          await harness.stop(tester);
        });
      }
    }
  }
}
