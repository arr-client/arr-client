library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/status/events_controller.dart';
import 'package:arr_client/features/status/events_screen.dart';
import 'package:arr_client/features/status/status_screen.dart';
import 'package:arr_client/features/status/tasks_screen.dart';
import 'package:arr_client/features/status/updates_screen.dart';
import 'package:bazarr/bazarr_module.dart';
import 'package:bazarr/src/subtitles_route.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';
import '../../text_fits.dart';
import 'support.dart';

const _fixtures = '../../packages/modules/bazarr/test/fixtures/1.6.2';

const _password = 'PASSWORD0123456789abcdef';

const _host = 'secret-host.example.com';

const _longMessage =
    'ALongUnbrokenEventMessageFromTheServerThatMustWrapInsteadOfOverflowing';

Object? _fixture(String name) =>
    jsonDecode(File('$_fixtures/$name.json').readAsStringSync());

class _Server implements ServiceHttpClient {
  Result<ServiceResponse, HttpError>? failure;

  List<Map<String, Object?>> jobs = [];

  String jobsFile = 'system_jobs';

  List<Map<String, Object?>>? lines;

  final asked = <String>[];

  final methods = <HttpMethod>{};

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.substring('api/'.length);
    asked.add(path);
    methods.add(request.method);
    if (failure != null) return failure!;
    final body = switch (path) {
      'system/status' => _fixture('system_status'),
      'system/health' => _fixture('system_health'),
      'system/tasks' => _tasks(),
      'system/jobs' => {
        'data': [...jobs, ...(_fixture(jobsFile)! as Map)['data']! as List],
      },
      'system/releases' => _fixture('system_releases'),
      'system/logs' => _logs(),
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

  Object? _tasks() {
    final page = _fixture('system_tasks')! as Map<String, Object?>;
    return page;
  }

  Object? _logs() {
    final own = lines;
    if (own != null) return {'data': own};
    final page = _fixture('system_logs')! as Map<String, Object?>;
    return {
      ...page,
      'data': [
        {
          'timestamp': '2026-12-10 09:00:00',
          'type': 'ERROR',
          'message': _longMessage,
          'exception': null,
        },
        {
          'timestamp': '2026-12-10 08:59:00',
          'type': 'WARNING',
          'message':
              'Provider login failed password=$_password at https://$_host/x',
          'exception':
              'Traceback\\n  File "/app/bazarr/p.py", line 1\\n'
              'ConnectionError: $_host password: $_password',
        },
        ...(page['data']! as List<Object?>),
      ],
    };
  }
}

class _Fake extends Fake implements ArtworkLoader {}

class _Nav extends Fake implements AppNavigator {}

class _Cache extends Fake implements CacheScope {}

class _Log implements Logger {
  final lines = <String>[];

  @override
  void log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) => lines.add('$message $error');
}

class _BazarrModule extends FakeModule {
  _BazarrModule(this.server, this.logger)
    : super(
        'bazarr',
        category: ModuleCategory.subtitles,
        offers: {CapabilityKind.health},
      );

  final _Server server;
  final _Log logger;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    if (T != HealthProvider) return null;
    final real = InstanceContext(
      instance: context.instance,
      http: server,
      artwork: _Fake(),
      navigator: _Nav(),
      cache: _Cache(),
      logger: logger,
    );
    return BazarrModule().capability<T>(real);
  }
}

Future<StatusHarness> _start(
  WidgetTester tester,
  _Server server,
  Widget Function(String id) screen, {
  Size size = const Size(400, 4000),
  double textScale = 1,
  bool trueBlack = false,
  _Log? logger,
}) async {
  final harness = await StatusHarness.start(
    tester,
    size: size,
    using: _BazarrModule(server, logger ?? _Log()),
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
  testWidgets('the status page shows what Bazarr 1.6.2 recorded', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final server = _Server();
    final harness = await _start(tester, server, _status);

    expect(find.text('About'), findsOneWidget);
    expect(find.textContaining('1.6.2'), findsWidgets);
    expect(find.text('Time zone'), findsOneWidget);
    expect(find.text('Sonarr'), findsOneWidget);
    expect(find.text('Radarr'), findsOneWidget);
    expect(find.text('4.0.20.3014'), findsOneWidget);
    expect(find.text('7.0.3.10918'), findsOneWidget);
    expect(find.text('Python 3.12.16'), findsOneWidget);
    expect(find.text('App data folder'), findsNothing);
    expect(find.text('Startup folder'), findsNothing);
    expect(find.text('Root folders'), findsNothing);
    expect(find.text('Disk space'), findsNothing);
    expect(find.text('No root folders.'), findsNothing);
    expect(find.text('No disks reported.'), findsNothing);
    expect(
      server.asked,
      containsAll(['system/status', 'system/health', 'system/jobs']),
    );
    expect(server.methods, {HttpMethod.get});
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('no directory of Bazarr is shown, as text or as a link', (
    tester,
  ) async {
    final harness = await _start(tester, _Server(), _status);
    final data = (_fixture('system_status')! as Map)['data']! as Map;

    expect(find.text(data['bazarr_config_directory']! as String), findsNothing);
    expect(find.text(data['bazarr_directory']! as String), findsNothing);
    expect(find.textContaining('/redacted/'), findsNothing);
    await harness.stop(tester);
  });

  testWidgets('the tasks page lists jobs and tasks, with their state', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final server = _Server()
      ..jobs = [
        {
          'job_id': 40,
          'job_name': 'Syncing series with Sonarr',
          'status': 'running',
          'last_run_time': '2026-12-10T11:00:00+00:00',
          'is_progress': true,
          'is_signalr': false,
          'progress_value': 30,
          'progress_max': 120,
          'progress_message': 'Series 30 of 120',
        },
      ];
    final harness = await _start(tester, server, _tasks);

    expect(find.text('Syncing series with Sonarr'), findsWidgets);
    expect(find.text('25% done'), findsOneWidget);
    expect(find.text('Series 30 of 120'), findsOneWidget);
    expect(find.text('Update Release Info'), findsOneWidget);
    expect(find.text('Every 3 hours'), findsNothing);
    expect(find.text('every 3 hours'), findsOneWidget);
    expect(find.textContaining('in 3 hours'), findsOneWidget);
    expect(find.text('Sync with Sonarr'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Running\. Sync with Sonarr\.')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Scheduled\. Update Release Info\.')),
      findsOneWidget,
    );
    expect(server.asked, containsAll(['system/tasks', 'system/jobs']));
    expect(server.methods, {HttpMethod.get});
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a failed job shows with its name, a failed word and a time', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final server = _Server()..jobsFile = 'system_jobs_failed';
    final harness = await _start(tester, server, _tasks);

    expect(find.text('Finished recently'), findsOneWidget);
    expect(find.text('Nothing is running on the server.'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Completed'), findsNWidgets(5));
    expect(find.text('Searching ZZ for Throwaway Movie'), findsOneWidget);
    expect(find.textContaining('Finished '), findsWidgets);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_outline), findsNWidgets(5));
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Failed\. Searching ZZ for Throwaway Movie\. Finished '),
      ),
      findsOneWidget,
    );
    Color? colorOf(String text) => tester
        .widget<Material>(
          find
              .ancestor(of: find.text(text), matching: find.byType(Material))
              .first,
        )
        .color;
    expect(colorOf('Failed'), ItemStateColors.light.missing.container);
    expect(colorOf('Completed'), ItemStateColors.light.downloaded.container);
    final failed = tester.getTopLeft(find.text('Failed'));
    final completed = tester.getTopLeft(find.text('Completed').first);
    expect(failed.dy, lessThan(completed.dy));
    expect(server.asked.where((path) => path == 'system/jobs'), hasLength(1));
    expect(server.methods, {HttpMethod.get});
    semantics.dispose();
    await harness.stop(tester);
  });

  testWidgets('a failed job message with a path or a password is redacted', (
    tester,
  ) async {
    final server = _Server()
      ..jobs = [
        {
          'job_id': 41,
          'job_name': 'Searching EN for Movie',
          'status': 'failed',
          'last_run_time': '2026-12-10T11:00:00+00:00',
          'is_progress': false,
          'is_signalr': false,
          'progress_value': 0,
          'progress_max': 1,
          'progress_message':
              "Movie path doesn't exists: /srv/private/movie.mkv password=$_password",
        },
      ];
    final harness = await _start(tester, server, _tasks);

    expect(find.textContaining("Movie path doesn't exists"), findsOneWidget);
    expect(find.textContaining('/srv/private'), findsNothing);
    expect(find.textContaining(_password), findsNothing);
    await harness.stop(tester);
  });

  test('the Check Tasks shortcut of Bazarr leads to the shared Tasks page', () {
    expect(tasksLocation('abc'), instanceTasksLocation('abc'));
  });

  testWidgets('the updates page says the installed version is current', (
    tester,
  ) async {
    final server = _Server();
    final harness = await _start(tester, server, _updates);

    expect(find.textContaining('v1.6.2'), findsWidgets);
    expect(find.text('Up to date'), findsOneWidget);
    expect(server.asked, ['system/releases']);
    await harness.stop(tester);
  });

  testWidgets('the events page shows a log line without password or host', (
    tester,
  ) async {
    final server = _Server();
    final logger = _Log();
    final harness = await _start(tester, server, _events, logger: logger);

    expect(find.textContaining(_longMessage), findsOneWidget);
    expect(find.textContaining('Provider login failed'), findsOneWidget);
    expect(find.text('2026-12-10 08:59:00'), findsOneWidget);
    expect(find.textContaining(_password), findsNothing);
    expect(find.textContaining('secret-host'), findsNothing);

    await tester.tap(find.textContaining('Provider login failed'));
    await tester.pumpAndSettle();

    expect(find.textContaining('ConnectionError'), findsOneWidget);
    expect(find.textContaining(_password), findsNothing);
    expect(find.textContaining('secret-host'), findsNothing);
    expect(find.textContaining('/app/bazarr'), findsNothing);
    expect(find.textContaining('2026-12-10 08:59:00'), findsWidgets);
    expect(find.text('Time: 2026-12-10 08:59:00'), findsOneWidget);
    expect(logger.lines.where((line) => line.contains(_password)), isEmpty);
    expect(server.asked, ['system/logs']);
    await harness.stop(tester);
  });

  List<Map<String, Object?>> manyLines(int count, {int warnings = 0}) => [
    for (var i = 0; i < count; i++)
      {
        'timestamp': '2026-12-10 07:00:${(i % 60).toString().padLeft(2, '0')}',
        'type': i < warnings ? 'WARNING' : 'INFO',
        'message': 'Line number $i',
        'exception': null,
      },
  ];

  testWidgets('the log is read once: a filter and Show more page it here', (
    tester,
  ) async {
    final server = _Server()..lines = manyLines(130);
    final harness = await _start(tester, server, _events);
    int reads() => server.asked.where((p) => p == 'system/logs').length;

    expect(reads(), 1);
    await tester.tap(find.byKey(ValueKey(EventFilter.all)));
    await tester.pumpAndSettle();
    expect(find.text('Line number 0'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Show older events'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Show older events'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Line number 60'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(reads(), 1);

    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(reads(), 2);
    await harness.stop(tester);
  });

  testWidgets(
    'a log longer than two thousand lines says the newest are shown',
    (tester) async {
      final server = _Server()..lines = manyLines(2100, warnings: 3);
      final harness = await _start(tester, server, _events);

      expect(find.text('Line number 0'), findsOneWidget);
      expect(
        find.text(
          'The newest 2,000 events are shown. Older ones stay on the server.',
        ),
        findsOneWidget,
      );
      await harness.stop(tester);
    },
  );

  testWidgets('a short log does not say it was cut', (tester) async {
    final server = _Server()..lines = manyLines(30, warnings: 3);
    final harness = await _start(tester, server, _events);

    expect(find.textContaining('The newest'), findsNothing);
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
    expect(find.text('Update Release Info'), findsNothing);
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
    for (final scale in [2.0, 3.0]) {
      for (final trueBlack in [false, true]) {
        testWidgets(
          'the Bazarr $name page is accessible at 320 dp and '
          '${(scale * 100).round()}% text${trueBlack ? ', in true black' : ''}',
          (tester) async {
            final semantics = tester.ensureSemantics();
            final harness = await _start(
              tester,
              _Server()
                ..jobsFile = name == 'tasks'
                    ? 'system_jobs_failed'
                    : 'system_jobs',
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
          },
        );
      }
    }
  }
}
