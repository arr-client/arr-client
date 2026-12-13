import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:core/testing/allow_list.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/seerr_module.dart';

import '../allow_list.dart';
import '../contract/support.dart' as contract;

const configVariable = 'SEERR_ROUND';
const phasesVariable = 'SEERR_PHASES';

bool get enabled => Platform.environment[configVariable] != null;

Set<String> get phases =>
    (Platform.environment[phasesVariable] ?? '').split(',').toSet();

bool phaseOff(String name) => !enabled || !phases.contains(name);

class Config {
  Config(this.values);

  factory Config.load() => Config(
    jsonDecode(File(Platform.environment[configVariable]!).readAsStringSync())
        as Map<String, Object?>,
  );

  final Map<String, Object?> values;

  String text(String key) => values[key]! as String;

  int number(String key) => values[key]! as int;

  Map<String, Object?> map(String key) => values[key]! as Map<String, Object?>;

  Uri get url => Uri.parse(text('url'));

  String get label => text('label');

  String get rawDir => text('rawDir');
}

class _Secrets implements SecretStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _NoPermissionNeeded implements LocalNetworkPermission {
  @override
  Future<LocalNetworkPermissionState> status(String host) async =>
      LocalNetworkPermissionState.notRequired;

  @override
  Future<LocalNetworkPermissionState> request(String host) => status(host);
}

String describe(ServiceFailure failure) => switch (failure) {
  final ServerError error => 'ServerError(${error.statusCode})',
  final Validation error => 'Validation(${error.messages})',
  final Conflict error => 'Conflict(${error.messages})',
  final UnsupportedVersion error =>
    'UnsupportedVersion(${error.version}, minimum ${error.minimum})',
  _ => failure.runtimeType.toString(),
};

List<String> names(Set<ServicePermission>? permissions) => [
  for (final permission in permissions ?? const <ServicePermission>{})
    permission.name,
]..sort();

String show<T>(Result<T, ServiceFailure> result, String Function(T) ok) =>
    switch (result) {
      Ok(:final value) => 'ok: ${ok(value)}',
      Err(:final error) => 'refused: ${describe(error)}',
    };

class Round {
  Round._(this.config, this.module, this.database, this.profiles, this.log);

  static Future<Round> start(Config config) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final module = SeerrModule();
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final log = DiagnosticLog();
    final profiles = ProfileRepository(
      database: database,
      secrets: _Secrets(),
      log: log,
      preferences: PreferencesRepository(database),
      modules: [module],
    );
    await profiles.ensureDefaultProfile();
    Directory(config.rawDir).createSync(recursive: true);
    return Round._(config, module, database, profiles, log);
  }

  final Config config;
  final SeerrModule module;
  final AppDatabase database;
  final ProfileRepository profiles;
  final DiagnosticLog log;

  var _sequence = 0;
  var _opened = 0;
  final _sessions = <InstanceSession>[];

  File get _log => File('${config.rawDir}/round.log');

  void note(String who, String operation, String text) {
    _log.writeAsStringSync(
      '${jsonEncode({'who': who, 'op': operation, 'text': text})}\n',
      mode: FileMode.append,
    );
  }

  void record(
    String who,
    ServiceRequest request,
    Result<ServiceResponse, HttpError> answer,
    Duration elapsed,
  ) {
    _sequence++;
    final response = switch (answer) {
      Ok(:final value) => value,
      Err(:final error) => error.response,
    };
    final status = response?.statusCode ?? 0;
    final path = request.path.replaceAll('/', '_');
    final name =
        '${_sequence.toString().padLeft(4, '0')}_${who}_'
        '${request.method.name}_${path}_$status';
    if (response != null) {
      File('${config.rawDir}/$name.txt').writeAsBytesSync(response.bytes);
    }
    final failure = switch (answer) {
      Ok() => 'ok',
      Err(:final error) => describe(error.failure),
    };
    note(
      who,
      'wire',
      '${request.method.name.toUpperCase()} ${request.path} '
          '${request.query} -> $status $failure '
          '${elapsed.inMilliseconds} ms ${response?.bytes.length ?? 0} bytes '
          'as $name',
    );
  }

  ServiceHttpClient bare(String who, {Uri? url}) {
    final client = InstanceHttpClient(
      settings: () async => ConnectionSettings(
        url: url ?? config.url,
        authKind: AuthKind.quickConnect,
      ),
      apiKeyHeader: module.descriptor.apiKeyHeader,
      log: log,
      localNetwork: _NoPermissionNeeded(),
      timeout: const Duration(seconds: 30),
    );
    addTearDown(client.close);
    return Tap(AllowListClient(allowList, client), this, who);
  }

  Future<Seat> open(
    String who,
    AuthKind kind,
    Credential credential, {
    Uri? url,
  }) async {
    final profile = (await profiles.profiles()).first.id;
    final added = await profiles.addInstance(
      profile,
      InstanceDraft(
        name: '$who ${_opened++}',
        serviceType: 'seerr',
        url: url ?? config.url,
        authKind: kind,
      ),
      credential: credential,
    );
    final saved = (added as Ok<Instance, RuleViolation>).value;
    final session = InstanceSession(
      profiles: profiles,
      instanceId: saved.id,
      handler: _TappedHandler(module.sessionHandler!, this, who),
      apiKeyHeader: module.descriptor.apiKeyHeader,
      log: log,
      localNetwork: _NoPermissionNeeded(),
      timeout: const Duration(seconds: 30),
    );
    addTearDown(session.close);
    _sessions.add(session);
    return Seat._(this, who, saved, session);
  }
}

class Tap implements ServiceHttpClient {
  Tap(this._inner, this._round, this._who);

  final ServiceHttpClient _inner;
  final Round _round;
  final String _who;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final clock = Stopwatch()..start();
    final answer = await _inner.send(request);
    _round.record(_who, request, answer, clock.elapsed);
    return answer;
  }
}

class _TappedHandler implements SessionHandler {
  _TappedHandler(this._inner, this._round, this._who);

  final SessionHandler _inner;
  final Round _round;
  final String _who;

  @override
  ServiceResult<String> login({
    required AuthKind authKind,
    required Credential credential,
    required ServiceHttpClient http,
  }) => _inner.login(
    authKind: authKind,
    credential: credential,
    http: Tap(http, _round, '$_who-signin'),
  );

  @override
  bool isSessionExpired(ServiceResponse response) =>
      _inner.isSessionExpired(response);
}

class Seat {
  Seat._(this.round, this.who, this._saved, this.session);

  final Round round;
  final String who;
  final Instance _saved;
  final InstanceSession session;

  ProbeResult? probed;

  Instance get instance => probed == null
      ? _saved
      : Instance(
          id: _saved.id,
          profileId: _saved.profileId,
          name: _saved.name,
          serviceType: _saved.serviceType,
          url: _saved.url,
          authKind: _saved.authKind,
          detectedVersion: probed!.version,
          lastProbe: ProbeSnapshot(
            product: probed!.product,
            version: probed!.version,
            capabilities: round.module.capabilitiesFor(
              probed!,
              probed!.session,
            ),
            permissions: probed!.session?.permissions ?? const {},
            newerThanTested: probed!.newerThanTested,
          ),
          createdAt: _saved.createdAt,
          updatedAt: _saved.updatedAt,
        );

  InstanceContext get context => contract.context(
    Tap(session, round, who),
    of: instance,
    session: session,
  );

  Future<Result<ProbeResult, ServiceFailure>> probe() async {
    final clock = Stopwatch()..start();
    final result = await round.module.probe(
      contract.context(Tap(session, round, who), of: _saved, session: session),
    );
    if (result case Ok(:final value)) probed = value;
    round.note(
      who,
      'probe',
      '${show(result, (p) => '${p.product} ${p.version} '
              'newer=${p.newerThanTested} '
              'permissions=${names(p.session?.permissions)}')} '
          'in ${clock.elapsedMilliseconds} ms',
    );
    return result;
  }

  Future<bool> latched() async =>
      (await round.profiles.instance(_saved.id))!.authFailed;

  T provider<T extends Capability>() => round.module.capability<T>(context)!;
}

class Peek {
  Peek(this.base, this.key);

  final String base;
  final String key;

  Future<Object?> get(String path) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse('$base$path'));
      request.headers.set('X-Api-Key', key);
      final response = await request.close();
      final body = await utf8.decodeStream(response);
      return body.isEmpty ? null : jsonDecode(body);
    } finally {
      client.close(force: true);
    }
  }
}

Future<void> container(String action, String name) async {
  final result = await Process.run('podman', [action, name]);
  if (result.exitCode != 0) fail('podman $action $name: ${result.stderr}');
}
