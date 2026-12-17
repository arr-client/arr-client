import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qbittorrent/qbittorrent_module.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';

const _hash = 'abcdef0000000000000000000000000000000001';

const _board = '/instances/i1/qbittorrent/torrents';

const _detail = '/instances/i1/qbittorrent/torrent?hash=$_hash';

Map<String, Object?> _torrent(double progress) => {
  'name': 'Sample.Show.S01',
  'state': 'downloading',
  'progress': progress,
  'size': 30200,
  'dlspeed': 1000,
  'upspeed': 0,
  'eta': 600,
  'ratio': 0,
  'category': '',
  'tags': '',
  'added_on': 1795700540,
  'num_seeds': 0,
  'num_leechs': 0,
};

class _Slow implements ServiceHttpClient {
  _Slow(this.inner);

  final FakeHttp inner;

  Completer<void>? hold;

  var running = 0;

  var widest = 0;

  @override
  Future<Answer> send(ServiceRequest request) async {
    running++;
    if (running > widest) widest = running;
    final gate = hold;
    if (gate != null) await gate.future;
    final answer = await inner.send(request);
    running--;
    return answer;
  }
}

class _Server {
  _Server([this.instance = 'i1']);

  final String instance;

  var maindataReads = 0;

  var failing = false;

  final rids = <int>[];

  final others = <String>[];

  late final _Slow wire = _Slow(http);

  late final FakeHttp http = FakeHttp((request) {
    final recorded = switch (request.path) {
      'api/v2/torrents/properties' => 'properties_complete.json',
      'api/v2/torrents/files' => 'files_complete.json',
      'api/v2/torrents/trackers' => 'trackers_private.json',
      _ => null,
    };
    if (recorded != null) {
      others.add(request.path);
      return ok(fixture('5.3.1', recorded), type: 'application/json');
    }
    if (request.path != 'api/v2/sync/maindata') {
      others.add(request.path);
      return error(const NotFound(), status: 404, body: 'Not Found');
    }
    maindataReads++;
    rids.add(int.parse(request.query['rid']!.single));
    if (failing) return error(const Unreachable());
    final percent = (maindataReads * 10).clamp(0, 99) / 100;
    return maindataReads == 1
        ? json({
            'rid': 1,
            'full_update': true,
            'torrents': {_hash: _torrent(percent)},
          })
        : json({
            'rid': maindataReads,
            'torrents': {
              _hash: {'progress': percent},
            },
          });
  });
}

Future<GoRouter> _open(
  WidgetTester tester,
  _Server server, {
  String location = _board,
}) async {
  tester.view.physicalSize = const Size(400, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final instance = context(
    server.wire,
    cache: FakeCache(),
    instance: Instance(
      id: server.instance,
      profileId: 'p1',
      name: 'Downloads ${server.instance}',
      serviceType: 'qbittorrent',
      url: Uri.parse('http://${server.instance}.test/qbittorrent'),
      authKind: AuthKind.userPassword,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    ),
  );
  final module = QbittorrentModule();
  final router = GoRouter(
    initialLocation: location,
    routes: [
      for (final screen in module.routes())
        GoRoute(
          path: '/instances/:instanceId/${screen.path}',
          builder: (context, state) => screen.builder(context, instance, {
            ...state.pathParameters,
            ...state.uri.queryParameters,
          }),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        theme: ArrTheme.light(),
        localizationsDelegates: const [
          QbittorrentLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return router;
}

Future<void> _wait(WidgetTester tester, int seconds) async {
  await tester.pump(Duration(seconds: seconds));
  await tester.pump();
}

void main() {
  testWidgets('the list reads again on its own with the rid it was given', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server);
    expect(server.maindataReads, 1);
    expect(find.text('10%'), findsOneWidget);
    await _wait(tester, 4);
    expect(server.maindataReads, 2);
    expect(find.text('20%'), findsOneWidget);
    await _wait(tester, 4);
    expect(server.maindataReads, 3);
    expect(find.text('30%'), findsOneWidget);
    expect(server.rids, [0, 1, 2]);
    expect(server.others, isEmpty);
  });

  testWidgets('a failed read keeps the rows, says so, and backs off', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server);
    await _wait(tester, 4);
    expect(server.maindataReads, 2);
    server.failing = true;
    await _wait(tester, 4);
    expect(server.maindataReads, 3);
    expect(find.text('Sample.Show.S01'), findsOneWidget);
    expect(find.byType(StaleNotice), findsOneWidget);
    await _wait(tester, 7);
    expect(server.maindataReads, 3);
    await _wait(tester, 1);
    expect(server.maindataReads, 4);
    expect(find.text('Sample.Show.S01'), findsOneWidget);
    server.failing = false;
    await _wait(tester, 16);
    expect(server.maindataReads, 5);
    expect(find.byType(StaleNotice), findsNothing);
    await _wait(tester, 4);
    expect(server.maindataReads, 6);
  });

  testWidgets('a slow server never gets a second read on top', (tester) async {
    final server = _Server();
    await _open(tester, server);
    expect(server.maindataReads, 1);
    final gate = Completer<void>();
    server.wire.hold = gate;
    await _wait(tester, 4);
    await _wait(tester, 120);
    expect(server.wire.running, 1);
    expect(server.wire.widest, 1);
    gate.complete();
    server.wire.hold = null;
    await _wait(tester, 1);
    expect(server.maindataReads, 2);
    await _wait(tester, 4);
    expect(server.maindataReads, 3);
    expect(server.wire.widest, 1);
  });

  testWidgets('stops when the screen is left', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _wait(tester, 4);
    expect(server.maindataReads, 2);
    await tester.pumpWidget(const SizedBox());
    await _wait(tester, 120);
    expect(server.maindataReads, 2);
  });

  testWidgets('stops in the background and reads again on return', (
    tester,
  ) async {
    final server = _Server();
    await _open(tester, server);
    await _wait(tester, 4);
    expect(server.maindataReads, 2);
    for (final step in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(step);
    }
    await _wait(tester, 120);
    expect(server.maindataReads, 2);
    for (final step in const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(step);
    }
    await _wait(tester, 1);
    expect(server.maindataReads, 3);
  });

  testWidgets('only the instance on screen is read', (tester) async {
    final first = _Server();
    final second = _Server('i2');
    await _open(tester, first);
    await _wait(tester, 20);
    expect(first.maindataReads, greaterThan(2));
    expect(second.maindataReads, 0);
    expect(second.http.requests, isEmpty);
    expect(
      first.http.requests.every((r) => r.path == 'api/v2/sync/maindata'),
      isTrue,
    );
  });

  testWidgets('a pull reads at once and restarts the wait', (tester) async {
    final server = _Server();
    await _open(tester, server);
    await _wait(tester, 3);
    await tester.fling(
      find.byType(Scrollable).first,
      const Offset(0, 400),
      800,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(server.maindataReads, 2);
    await _wait(tester, 3);
    expect(server.maindataReads, 2);
    await _wait(tester, 1);
    expect(server.maindataReads, 3);
  });

  testWidgets('the screen of a torrent reads on its own, once per turn', (
    tester,
  ) async {
    final server = _Server();
    final router = await _open(tester, server);
    unawaited(router.push(_detail));
    await tester.pumpAndSettle();
    final before = server.maindataReads;
    await _wait(tester, 4);
    await _wait(tester, 4);
    expect(server.maindataReads - before, 2);
    expect(
      server.others.where((path) => path == 'api/v2/torrents/properties'),
      isNotEmpty,
    );
    router.pop();
    await tester.pumpAndSettle();
    final back = server.maindataReads;
    await _wait(tester, 4);
    expect(server.maindataReads - back, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
    final done = server.maindataReads;
    await _wait(tester, 120);
    expect(server.maindataReads, done);
  });
}
