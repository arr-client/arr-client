import 'dart:async';

import '../instances/auth_kind.dart';
import '../instances/credential.dart';
import '../instances/credential_json.dart';
import '../instances/instance.dart';
import '../instances/instance_rules.dart';
import '../instances/profile_repository.dart';
import '../logging/diagnostic_log.dart';
import '../logging/log_level.dart';
import '../module/api_key_header.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import '../module/service_result.dart';
import '../module/session_authenticator.dart';
import '../module/session_handler.dart';
import '../network/client.dart';
import '../network/connection_settings.dart';
import '../network/http_error.dart';
import '../network/http_method.dart';
import '../network/service_http_client.dart';
import '../network/service_request.dart';
import '../network/service_response.dart';
import '../platform/local_network_permission.dart';

final class InstanceSession implements ServiceHttpClient, SessionAuthenticator {
  InstanceSession({
    required ProfileRepository profiles,
    required String instanceId,
    required this._handler,
    required ApiKeyHeader? apiKeyHeader,
    required DiagnosticLog log,
    required LocalNetworkPermission localNetwork,
    Duration timeout = const Duration(seconds: 30),
    this._now = DateTime.now,
    SharedSignIns? signIns,
  }) : _signIns = signIns ?? SharedSignIns(),
       _profiles = profiles,
       _instanceId = instanceId,
       _log = log,
       _client = InstanceHttpClient.saved(
         profiles: profiles,
         instanceId: instanceId,
         apiKeyHeader: apiKeyHeader,
         log: log,
         localNetwork: localNetwork,
         timeout: timeout,
       );

  static const reloginInterval = Duration(minutes: 1);

  static const refusedRetryInterval = Duration(minutes: 10);

  final DateTime Function() _now;
  final ProfileRepository _profiles;
  final String _instanceId;
  final SessionHandler? _handler;
  final DiagnosticLog _log;
  final InstanceHttpClient _client;

  ServiceResult<void>? _signingIn;

  final SharedSignIns _signIns;

  final _waiting = <bool Function()>[];

  InstanceAccess? _unrecorded;

  DateTime? _renewedAt;

  final _refused = <String, DateTime>{};

  void close() => _client.close();

  @override
  ServiceResult<void> login() {
    _signIns._failed.remove(_instanceId);
    return _signIn(replace: true);
  }

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request, {
    bool Function()? abandoned,
  }) async {
    bool gone() => abandoned?.call() ?? false;
    const dropped = Err<ServiceResponse, HttpError>(HttpError(Unreachable()));
    InstanceAccess used;
    switch (await _access()) {
      case Ok(:final value):
        used = value;
      case Err(:final error):
        return Err(HttpError(error));
    }
    final handler = _signsIn(used) ? _handler : null;
    final first = used.instance;
    bool moved(InstanceAccess access) =>
        access.instance.url != first.url ||
        access.instance.authKind != first.authKind;
    if (handler != null && used.credential?.sessionCookie == null) {
      if (gone()) return dropped;
      switch (await _renew(null, abandoned)) {
        case Ok(:final value):
          if (moved(value)) return dropped;
          used = value;
        case Err(:final error):
          return Err(HttpError(error));
      }
    }

    if (gone()) return dropped;
    final result = await _sendAs(used, request);
    if (request.refusalIsLocal) return result;
    if (handler == null ||
        !_isExpired(handler, result, used.instance.authKind)) {
      if (result is Ok) _refused.remove(request.path);
      return _settle(used, result);
    }
    if (request.method != HttpMethod.get) {
      await _discard(used);
      return result;
    }
    if (_isWithin(refusedRetryInterval, _refused[request.path])) return result;
    if (gone()) return dropped;
    final stale = used.credential?.sessionCookie;
    final tooSoon =
        _signingIn == null && _isWithin(reloginInterval, _renewedAt);
    switch (tooSoon ? await _access() : await _renew(stale, abandoned)) {
      case Ok(:final value):
        if (moved(value)) return dropped;
        used = value;
      case Err(:final error):
        return Err(HttpError(error));
    }
    final session = used.credential?.sessionCookie;
    if (session == null || session == stale) return result;
    if (gone()) return dropped;
    final repeated = await _sendAs(used, request);
    if (!_isExpired(handler, repeated, used.instance.authKind)) {
      return _settle(used, repeated);
    }
    _refused[request.path] = _now();
    return repeated;
  }

  bool _isWithin(Duration interval, DateTime? time) =>
      time != null && _now().difference(time).abs() < interval;

  Future<Result<InstanceAccess, ServiceFailure>> _access() async {
    if (_unrecorded case final rejected?) {
      await _reject(rejected);
      return Err(AuthFailed(authKind: rejected.instance.authKind));
    }
    final InstanceAccess? found;
    try {
      found = await _profiles.instanceWithCredential(_instanceId);
    } catch (error) {
      _warn('The settings could not be read', error);
      return const Err(Unreachable());
    }
    if (found == null) return const Err(Unreachable());
    if (found.instance.authFailed) {
      return Err(AuthFailed(authKind: found.instance.authKind));
    }
    return Ok(found);
  }

  static bool _signsIn(InstanceAccess access) =>
      switch (access.instance.authKind) {
        AuthKind.userPassword ||
        AuthKind.mediaServerAccount ||
        AuthKind.quickConnect => true,
        AuthKind.apiKey || AuthKind.none => false,
      };

  Future<Result<ServiceResponse, HttpError>> _sendAs(
    InstanceAccess access,
    ServiceRequest request,
  ) => _client.sendWith(
    ConnectionSettings.saved(access.instance, access.credential),
    request,
  );

  Future<Result<InstanceAccess, ServiceFailure>> _renew(
    String? stale,
    bool Function()? abandoned,
  ) async {
    if (await _signIn(stale: stale, abandoned: abandoned) case Err(
      :final error,
    )) {
      return Err(error is OutcomeUnknown ? const Unreachable() : error);
    }
    final access = await _access();
    return switch (access) {
      Ok(:final value) when value.credential?.sessionCookie == null =>
        const Err(Unreachable()),
      _ => access,
    };
  }

  ServiceResult<void> _signIn({
    bool replace = false,
    String? stale,
    bool Function()? abandoned,
  }) {
    _waiting.add(abandoned ?? () => false);
    return _signingIn ??=
        _inTurn(() => _attemptSignIn(replace: replace, stale: stale))
            .whenComplete(() {
              _signingIn = null;
              _waiting.clear();
            });
  }

  ServiceResult<void> _inTurn(ServiceResult<void> Function() signIn) async {
    String place;
    while (true) {
      final Instance instance;
      switch (await _access()) {
        case Ok(:final value):
          instance = value.instance;
        case Err(:final error):
          return Err(error);
      }
      final key = '$_instanceId ${instance.authKind.name} ${instance.url}';
      final before = _signIns._underWay[key];
      if (before == null) {
        place = key;
        break;
      }
      await before;
    }
    final ended = Completer<void>();
    _signIns._underWay[place] = ended.future;
    try {
      return await signIn();
    } finally {
      unawaited(_signIns._underWay.remove(place));
      ended.complete();
    }
  }

  ServiceResult<void> _attemptSignIn({
    required bool replace,
    required String? stale,
  }) async {
    final InstanceAccess used;
    switch (await _access()) {
      case Ok(:final value):
        used = value;
      case Err(:final error):
        return Err(error);
    }
    final handler = _handler;
    if (handler == null || !_signsIn(used)) {
      if (replace) throw StateError('The instance has no sign-in');
      return const Err(Unreachable());
    }
    final cookie = used.credential?.sessionCookie;
    if (!replace && cookie != null && cookie != stale) return const Ok(null);
    final credential = withSession(used.credential ?? const Credential(), null);
    if (credential.username == null && credential.password == null) {
      if (used.instance.authKind == AuthKind.quickConnect) await _reject(used);
      return Err(AuthFailed(authKind: used.instance.authKind));
    }
    final settings = _settingsOf(used);
    if (_signIns._failed[_instanceId] case final failed?
        when failed.settings == settings &&
            _isWithin(reloginInterval, failed.at)) {
      return Err(failed.failure);
    }

    if (_waiting.every((gone) => gone())) return const Err(Unreachable());

    if (stale != null) _renewedAt = _now();

    final http = _LoginClient(
      _client,
      ConnectionSettings.saved(used.instance, credential),
    );
    final began = ++_signIns._ticks;
    final result = await _logIn(handler, used, credential, http);
    final held = _signIns._failed[_instanceId];
    final newer =
        held != null && held.settings != settings && held.order > began;
    if (result case Err(:final error)
        when http.mayHaveSent && error is! AuthFailed) {
      if (!newer) {
        _signIns._failed[_instanceId] = (
          settings: settings,
          failure: error,
          at: _now(),
          order: ++_signIns._ticks,
        );
      }
    } else if (!newer) {
      _signIns._failed.remove(_instanceId);
    }
    return result;
  }

  ServiceResult<void> _logIn(
    SessionHandler handler,
    InstanceAccess used,
    Credential credential,
    ServiceHttpClient http,
  ) async {
    final Result<String, ServiceFailure> answer;
    try {
      answer = await handler.login(
        authKind: used.instance.authKind,
        credential: credential,
        http: http,
      );
    } catch (error) {
      _warn('Signing in failed', error);
      return const Err(MalformedResponse());
    }
    switch (answer) {
      case Err(:final error):
        if (error is AuthFailed) {
          await _reject(used);
          return Err(error.named(used.instance.authKind));
        }
        return Err(error);
      case Ok(value: final session):
        if (session.isEmpty) return const Err(MalformedResponse());
        try {
          return await _profiles.saveSession(used, session)
              ? const Ok(null)
              : const Err(Unreachable());
        } catch (error) {
          _warn('A session could not be stored', error);
          return const Err(Unreachable());
        }
    }
  }

  static _SignInSettings _settingsOf(InstanceAccess access) => (
    url: access.instance.url,
    authKind: access.instance.authKind,
    certPin: access.instance.certPin,
    customCa: access.instance.customCa,
    entered: encodeCredential(
      withSession(access.credential ?? const Credential(), null),
    ),
  );

  bool _isExpired(
    SessionHandler handler,
    Result<ServiceResponse, HttpError> result,
    AuthKind authKind,
  ) {
    final response = switch (result) {
      Ok(:final value) => value,
      Err(:final error) => error.response,
    };
    if (response == null) return false;
    return authKind == AuthKind.quickConnect
        ? response.statusCode == 401
        : handler.isSessionExpired(response);
  }

  Future<Result<ServiceResponse, HttpError>> _settle(
    InstanceAccess used,
    Result<ServiceResponse, HttpError> result,
  ) async {
    if (result case Err(error: HttpError(failure: AuthFailed()))) {
      await _reject(used);
    }
    return result;
  }

  Future<void> _reject(InstanceAccess used) async {
    try {
      await _profiles.rejectAuth(used);
      _unrecorded = null;
    } catch (error) {
      _unrecorded = used;
      _warn('A rejected sign-in could not be recorded', error);
    }
  }

  Future<void> _discard(InstanceAccess used) async {
    try {
      await _profiles.dropSession(used);
    } catch (error) {
      _warn('An expired session could not be discarded', error);
    }
  }

  void _warn(String message, Object error) =>
      _log.log(LogLevel.warning, '$message (${error.runtimeType})');
}

final class SharedSignIns {
  final _underWay = <String, Future<void>>{};

  var _ticks = 0;

  final _failed =
      <
        String,
        ({
          _SignInSettings settings,
          ServiceFailure failure,
          DateTime at,
          int order,
        })
      >{};
}

typedef _SignInSettings = ({
  Uri url,
  AuthKind authKind,
  String? certPin,
  String? customCa,
  String entered,
});

final class _LoginClient implements ServiceHttpClient {
  _LoginClient(this._client, this._settings);

  final InstanceHttpClient _client;
  final ConnectionSettings _settings;

  bool mayHaveSent = false;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final result = await _client.sendWith(_settings, request);
    mayHaveSent = mayHaveSent || !_isUnsent(result);
    return result;
  }

  static bool _isUnsent(Result<ServiceResponse, HttpError> result) =>
      switch (result) {
        Err(error: HttpError(response: null, :final failure)) =>
          switch (failure) {
            Unreachable() ||
            DnsFailure() ||
            CertificateUntrusted() ||
            CertificateChanged() ||
            PermissionDenied() ||
            Validation() => true,
            _ => false,
          },
        _ => false,
      };
}
