library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arr_client/features/status/events_screen.dart';
import 'package:arr_client/features/status/status_screen.dart';
import 'package:arr_client/features/status/tasks_screen.dart';
import 'package:arr_client/features/status/updates_screen.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prowlarr/prowlarr_module.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/support.dart';
import '../../text_fits.dart';
import 'support.dart';

const _fixtures = '../../packages/modules/prowlarr/test/fixtures/3.1.0.5799';

const _key = '0123456789abcdef0123456789abcdef';

const _longMessage =
    'ALongUnbrokenEventMessageFromTheServerThatMustWrapInsteadOfOverflowingTheScreen';

Object? _fixture(String name) =>
    jsonDecode(File('$_fixtures/$name.json').readAsStringSync());

class _Server implements ServiceHttpClient {
  Result<ServiceResponse, HttpError>? failure;

  final asked = <String>[];

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.substring('api/v1/'.length);
    asked.add(path);
    if (failure != null) return failure!;
    final body = switch (path) {
      'system/status' => _fixture('system_status'),
      'health' => _fixture('health'),
      'command' => _fixture('command_list'),
      'system/task' => _fixture('system_task'),
      'update' => _fixture('update_list'),
      'log' => _log(request.query['level']?.single),
      _ => fail('unexpected read $path'),
    };
    return Ok(
      ServiceResponse(
        statusCode: 200,
        headers: {
          'content-type': ['application/json'],
        },
        bytes: Uint8List.fromList(utf8.encode(jsonEncode(body))),
      ),
    );
  }

  Object? _log(String? level) {
    final page =
        _fixture(level == null ? 'log_info' : 'log_warn')!
            as Map<String, Object?>;
    final records = (page['records']! as List<Object?>).cast<Object?>();
    return {
      ...page,
      'records': [
        {
          'time': '2027-01-07T22:41:00Z',
          'level': 'error',
          'logger': 'CommandExecutor',
          'message': _longMessage,
          'id': 999,
        },
        {
          'time': '2026-12-06T22:41:00Z',
          'level': 'warn',
          'logger': 'Indexer',
          'message': 'Failed https://tracker.test/api?apikey=$_key&t=search',
          'id': 998,
        },
        ...records,
      ],
    };
  }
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

class _ProwlarrModule extends FakeModule {
  _ProwlarrModule(this.server)
    : super(
        'prowlarr',
        category: ModuleCategory.indexers,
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
    return ProwlarrModule().capability<T>(real);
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
    music: true,
    using: _ProwlarrModule(server),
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
TasksScreen _tasks(String id) => TasksScreen(instanceId: id);
UpdatesScreen _updates(String id) => UpdatesScreen(instanceId: id);
EventsScreen _events(String id) => EventsScreen(instanceId: id);

void main() {
  testWidgets('the status page shows what Prowlarr 3.1.0.5799 recorded', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final server = _Server();
    final harness = await _start(tester, server, _status);

    expect(find.text('About'), findsOneWidget);
    expect(find.textContaining('3.1.0.5799'), findsWidgets);
    expect(find.textContaining('3.1.0.5799'), findsWidgets);
    expect(find.text('Root folders'), findsNothing);
    expect(find.text('Disk space'), findsNothing);
    expect(find.text('No root folders.'), findsNothing);
    expect(find.text('No disks reported.'), findsNothing);
    expect(server.asked, containsAll(['system/status', 'health', 'command']));
    expect(server.asked, isNot(contains('rootfolder')));
    expect(server.asked, isNot(contains('diskspace')));
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('the tasks page lists the recorded scheduled tasks', (
    tester,
  ) async {
    final server = _Server();
    final harness = await _start(tester, server, _tasks);

    expect(find.text('Housekeeping'), findsOneWidget);
    expect(find.text('Application Indexer Sync'), findsWidgets);
    expect(server.asked, containsAll(['system/task', 'command']));
    await harness.stop(tester);
  });

  testWidgets('the updates page says the installed version is current', (
    tester,
  ) async {
    final server = _Server();
    final harness = await _start(tester, server, _updates);

    expect(find.textContaining('3.1.0.5799'), findsWidgets);
    expect(server.asked, contains('update'));
    await harness.stop(tester);
  });

  testWidgets('the events page shows a log line without its key', (
    tester,
  ) async {
    final server = _Server();
    final harness = await _start(tester, server, _events);

    expect(find.textContaining('Failed https://'), findsOneWidget);
    expect(find.textContaining(_key), findsNothing);
    expect(find.textContaining('apikey'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('a rejected key on every read shows a retry, not data', (
    tester,
  ) async {
    final server = _Server()
      ..failure = Err(
        HttpError(
          const AuthFailed(),
          response: ServiceResponse(
            statusCode: 401,
            headers: const {},
            bytes: Uint8List(0),
          ),
        ),
      );
    final harness = await _start(tester, server, _tasks);

    expect(find.text('Retry'), findsWidgets);
    expect(find.text('Housekeeping'), findsNothing);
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

  for (final (name, screen) in [
    ('status', _status),
    ('tasks', _tasks),
    ('updates', _updates),
    ('events', _events),
  ]) {
    for (final trueBlack in [false, true]) {
      testWidgets(
        'the Prowlarr $name page is accessible at 320 dp and 300% text'
        '${trueBlack ? ', in true black' : ''}',
        (tester) async {
          final semantics = tester.ensureSemantics();
          final harness = await _start(
            tester,
            _Server(),
            screen,
            size: Size(320, name == 'events' ? 1400 : 640),
            textScale: 3,
            trueBlack: trueBlack,
          );

          expect(tester.takeException(), isNull);
          if (name == 'events') {
            expectTextFits(find.textContaining(_longMessage));
          }
          await expectAccessibleThroughout(tester, pages: 160);
          semantics.dispose();
          await harness.stop(tester);
        },
      );
    }
  }
}
