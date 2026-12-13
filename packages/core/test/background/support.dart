library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:drift/drift.dart' show ApplyInterceptor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show IconData;
import 'package:flutter_test/flutter_test.dart';

import '../artwork/support.dart';
import '../network/support.dart';
import '../registry/support.dart' show MemorySecrets;

const eventsSinceRead = 'eventsSince';
const historyRead = 'history';
const queueRead = 'queue';
const healthRead = 'health';
const requestsRead = 'requests';
const sessionRead = 'session';

const me = ServiceUser(id: 7, name: 'me');
const other = ServiceUser(id: 8, name: 'other');

class FakeServer {
  FakeServer(this.name);

  final String name;

  Uri get url => Uri.parse('http://$name.test');

  final events = <HistoryEvent>[];
  final queue = <QueueItem>[];

  final queueReadsWithEpisodes = <bool>[];
  final issues = <HealthIssue>[];
  final requests = <int, MediaRequest>{};

  var now = DateTime.utc(2001);
  var _eventId = 0;

  var requestPageSize = 20;
  var answersEveryStatusToFailedOnly = false;

  final failing = <String>{};

  final throwing = <String>{};

  final reads = <String>[];

  final _held = <String, Completer<void>>{};
  final _arrived = <String, Completer<void>>{};

  void goDown() => failing.addAll(const [
    eventsSinceRead,
    historyRead,
    queueRead,
    healthRead,
    requestsRead,
    sessionRead,
  ]);

  void comeUp() => failing.clear();

  void hold(String read) {
    _held[read] = Completer();
    _arrived[read] = Completer();
  }

  void release(String read) => _held.remove(read)!.complete();

  Future<void> arrival(String read) => _arrived[read]!.future;

  HistoryEvent record(
    HistoryEventType type,
    String title, {
    String? downloadId,
    String? movieTitle,
    bool sameSecond = false,
    MediaKind kind = MediaKind.movie,
  }) {
    if (!sameSecond) now = now.add(const Duration(seconds: 1));
    final event = HistoryEvent(
      id: ++_eventId,
      eventType: type,
      date: now,
      sourceTitle: title,
      downloadId: downloadId,
      seriesTitle: movieTitle,
      itemRef: ItemRef(instanceId: name, kind: kind, remoteId: _eventId),
    );
    events.add(event);
    return event;
  }

  HistoryEvent imported(
    String title, {
    bool sameSecond = false,
    String? movieTitle,
  }) => record(
    HistoryEventType.imported,
    title,
    sameSecond: sameSecond,
    movieTitle: movieTitle,
  );

  HistoryEvent failed(String title, {String? downloadId, String? movieTitle}) =>
      record(
        HistoryEventType.failed,
        title,
        downloadId: downloadId,
        movieTitle: movieTitle,
      );

  void download(
    int id,
    String title,
    QueueSeverity severity, {
    String? downloadId,
    QueueStatus status = QueueStatus.downloading,
    TrackedState trackedState = TrackedState.downloading,
    List<String>? messages,
    QueueMovie? movie,
    QueueBook? book,
  }) {
    queue.removeWhere((item) => item.id == id);
    queue.add(
      QueueItem(
        id: id,
        title: title,
        status: status,
        trackedState: trackedState,
        severity: severity,
        messages:
            messages ??
            (severity == QueueSeverity.warning ||
                    severity == QueueSeverity.error
                ? const ['Problem']
                : const []),
        progress: 0.5,
        sizeLeft: 1,
        protocol: DownloadProtocol.torrent,
        downloadId: downloadId,
        movie: movie,
        book: book,
      ),
    );
  }

  void health(List<(String, String, HealthLevel)> now) {
    issues
      ..clear()
      ..addAll([
        for (final (source, message, level) in now)
          HealthIssue(source: source, level: level, message: message),
      ]);
  }

  void request(
    int id, {
    ServiceUser by = other,
    RequestStatus status = RequestStatus.pending,
    Availability availability = Availability.unknown,
    DateTime? updatedAt,
    bool series = false,
  }) => requests[id] = MediaRequest(
    id: id,
    titleRef: DiscoveryRef(
      mediaType: series ? DiscoveryMediaType.series : DiscoveryMediaType.movie,
      tmdbId: id,
    ),
    requestedBy: by,
    status: status,
    availability: availability,
    is4k: false,
    updatedAt: updatedAt,
  );

  ServiceResult<T> _answer<T>(String read, T Function() value) async {
    reads.add(read);
    final arrived = _arrived[read];
    if (arrived != null && !arrived.isCompleted) arrived.complete();
    await _held[read]?.future;
    if (throwing.contains(read)) throw StateError('broken');
    if (failing.contains(read)) return const Err(Unreachable());
    return Ok(value());
  }

  List<HistoryEvent> get _newestFirst => events.reversed.toList();
}

class _History implements HistoryProvider {
  _History(this.server);

  final FakeServer server;

  @override
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  }) => server._answer(historyRead, () => _page(server._newestFirst, page, 20));

  @override
  ServiceResult<List<HistoryEvent>> eventsSince(DateTime since) {
    final second = since.millisecondsSinceEpoch ~/ 1000;
    return server._answer(
      eventsSinceRead,
      () => [
        for (final event in server._newestFirst)
          if (event.date.millisecondsSinceEpoch ~/ 1000 > second) event,
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Queue implements QueueProvider {
  _Queue(this.server);

  final FakeServer server;

  @override
  ServiceResult<List<QueueItem>> queue({bool withEpisodes = false}) {
    server.queueReadsWithEpisodes.add(withEpisodes);
    return server._answer(queueRead, () => [...server.queue]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Health implements SystemReports {
  _Health(this.server);

  final FakeServer server;

  @override
  ServiceResult<List<HealthIssue>> health() =>
      server._answer(healthRead, () => [...server.issues]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _QuietHealth extends _Health implements WithoutHealthAlerts {
  _QuietHealth(super.server);
}

class _PlainHealth implements HealthProvider {
  _PlainHealth(this.server);

  final FakeServer server;

  @override
  ServiceResult<List<HealthIssue>> health() =>
      server._answer(healthRead, () => [...server.issues]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Requests implements RequestProvider {
  _Requests(this.server);

  final FakeServer server;

  @override
  ServiceResult<SessionUser> session() => server._answer(
    sessionRead,
    () => SessionUser(id: me.id, name: me.name, permissions: const {}),
  );

  @override
  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
    bool failedOnly = false,
  }) => server._answer(requestsRead, () {
    final all =
        server.requests.values
            .where(
              (request) =>
                  !failedOnly ||
                  server.answersEveryStatusToFailedOnly ||
                  request.status == RequestStatus.failed,
            )
            .toList()
          ..sort((a, b) => b.id.compareTo(a.id));
    return _page(all, page, server.requestPageSize);
  });

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ResultPage<T> _page<T>(List<T> all, int page, int size) => ResultPage(
  items: all.skip((page - 1) * size).take(size).toList(),
  page: page,
  hasMore: all.length > page * size,
);

const _arrKinds = <CapabilityKind>{
  CapabilityKind.history,
  CapabilityKind.queue,
  CapabilityKind.health,
};
const _requestKinds = <CapabilityKind>{CapabilityKind.request};
const _plainKinds = <CapabilityKind>{CapabilityKind.health};

class _Module implements ServiceModule {
  _Module(this.id, this.kinds, this.servers);

  @override
  final String id;

  final Set<CapabilityKind> kinds;
  final Map<Uri, FakeServer> servers;

  @override
  ModuleDescriptor get descriptor => ModuleDescriptor(
    displayName: id,
    icon: const IconData(0),
    category: ModuleCategory.movies,
    authKinds: const [AuthKind.apiKey],
    apiKeyHeader: apiKeyHeader,
    defaultPort: 80,
    minimumVersion: '1',
    testedVersion: '1',
  );

  @override
  SessionHandler? get sessionHandler => null;

  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => kinds;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final server = servers[context.instance.url]!;
    final Capability? found = switch (T) {
      const (HistoryProvider) => _History(server),
      const (QueueProvider) => _Queue(server),
      const (HealthProvider) => switch (id) {
        'plain' => _PlainHealth(server),
        'quiet' => _QuietHealth(server),
        _ => _Health(server),
      },
      const (RequestProvider) => _Requests(server),
      _ => null,
    };
    return found as T?;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Navigator implements AppNavigator {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class World {
  World._(QueryInterceptor? interceptor)
    : database = AppDatabase(
        interceptor == null
            ? NativeDatabase.memory()
            : NativeDatabase.memory().interceptWith(interceptor),
      );

  final servers = <Uri, FakeServer>{};
  final AppDatabase database;
  final log = DiagnosticLog();
  final secrets = MemorySecrets();
  final directory = temporaryDirectory();

  late final _modules = [
    _Module('arr', _arrKinds, servers),
    _Module('requests', _requestKinds, servers),
    _Module('plain', _plainKinds, servers),
    _Module('quiet', _plainKinds, servers),
  ];
  late final preferences = PreferencesRepository(database);
  late final profiles = ProfileRepository(
    database: database,
    secrets: secrets,
    log: log,
    preferences: preferences,
    modules: _modules,
  );
  late final InstanceRegistry registry;

  late final String home;

  static Future<World> start({QueryInterceptor? interceptor}) async {
    final world = World._(interceptor);
    addTearDown(world.database.close);
    await world.profiles.ensureDefaultProfile();
    world.home = (await world.profiles.profiles()).single.id;
    world.registry = InstanceRegistry(
      modules: ModuleRegistry(world._modules),
      profiles: world.profiles,
      preferences: world.preferences,
      cache: CacheRepository(world.database),
      artwork: cacheIn(world.directory),
      navigator: _Navigator(),
      log: world.log,
      localNetwork: FakePermission(),
    );
    addTearDown(world.registry.close);
    await world.registry.start();
    return world;
  }

  NotificationEngine get engine =>
      NotificationEngine(database: database, log: log);

  Future<String> profile(String name) async => ((await profiles.createProfile(
    name,
  )) as Ok<Profile, RuleViolation>).value.id;

  InstanceDraft _draft(
    String name,
    String serviceType,
    Uri url, {
    bool enabled = true,
  }) => InstanceDraft(
    name: name,
    serviceType: serviceType,
    url: url,
    authKind: AuthKind.apiKey,
    enabled: enabled,
    probe: ProbeSnapshot(
      product: 'Fake',
      version: '1',
      capabilities: switch (serviceType) {
        'arr' => _arrKinds,
        'plain' || 'quiet' => _plainKinds,
        _ => _requestKinds,
      },
    ),
  );

  Future<String> add(
    FakeServer server, {
    String serviceType = 'arr',
    String? profileId,
  }) async {
    servers[server.url] = server;
    final added = await profiles.addInstance(
      profileId ?? home,
      _draft(server.name, serviceType, server.url),
      credential: const Credential(apiKey: apiKey),
    );
    await registry.refresh();
    return (added as Ok<Instance, RuleViolation>).value.id;
  }

  ActiveInstance active(String id) => registry.scope!.instance(id)!;

  Future<void> subscribe(
    String id, [
    Iterable<NotificationEventType> types = NotificationEventType.values,
  ]) async {
    for (final type in types) {
      await engine.subscribe(active(id), type);
    }
  }

  Future<List<Notice>> check() => engine.check(registry.scope!);

  Future<void> activate(String profileId) async {
    await registry.switchTo(profileId);
    await engine.initialise(registry.scope!.instances);
  }

  Future<void> setEnabled(String id, bool enabled) async {
    final instance = (await profiles.instance(id))!;
    final result = await profiles.updateInstance(
      id,
      _draft(
        instance.name,
        instance.serviceType,
        instance.url,
        enabled: enabled,
      ),
    );
    expect(result, isA<Ok<Instance, RuleViolation>>());
    await registry.refresh();
    if (enabled) await engine.initialise([active(id)]);
  }
}

String describe(Notice notice) => switch (notice) {
  ImportedNotice(:final event) => 'imported ${event.sourceTitle}',
  DownloadProblemNotice(:final title) => 'problem $title',
  HealthNotice(:final issue) => 'health ${issue.message} ${issue.level.name}',
  PendingRequestNotice(:final request) => 'pending ${request.id}',
  FailedRequestNotice(:final request) => 'failed ${request.id}',
  OwnRequestNotice(:final request) =>
    'own ${request.id} ${request.status.name} ${request.availability.name}',
  SummaryNotice(:final count) => 'summary $count',
};

List<String> described(List<Notice> notices) => notices.map(describe).toList();
