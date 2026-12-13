library;

import 'package:core/core.dart';

final class ConnectionInput {
  const ConnectionInput({
    required this.url,
    required this.authKind,
    required this.credential,
    this.certPin,
    this.customCa,
    this.httpsAdded = false,
  });

  final Uri url;
  final AuthKind authKind;
  final Credential credential;

  final String? certPin;

  final String? customCa;

  final bool httpsAdded;
}

typedef ExplainLocalNetwork = Future<bool> Function();

Future<bool> mayUseNetwork({
  required String host,
  required LocalNetworkPermission localNetwork,
  required DiagnosticLog log,
  required ExplainLocalNetwork explain,
  required bool Function() cancelled,
}) async {
  try {
    if (await localNetwork.status(host) != LocalNetworkPermissionState.denied) {
      return true;
    }
    if (cancelled() || !await explain() || cancelled()) return false;
    return await localNetwork.request(host) !=
        LocalNetworkPermissionState.denied;
  } catch (error) {
    log.log(
      LogLevel.warning,
      'Local network permission unknown (${error.runtimeType})',
    );
    return true;
  }
}

final class ConnectionTest {
  ConnectionTest({
    required this.module,
    required this.input,
    required this._log,
    required this._localNetwork,
    required this._artwork,
    required this._cache,
    required this._navigator,
    this._timeout = const Duration(seconds: 15),
  });

  static const _unsavedId = 'unsaved';

  final ServiceModule module;
  final ConnectionInput input;
  final DiagnosticLog _log;
  final LocalNetworkPermission _localNetwork;
  final ArtworkCache _artwork;
  final CacheRepository _cache;
  final AppNavigator _navigator;
  final Duration _timeout;

  InstanceHttpClient? _client;
  var _cancelled = false;

  static const _abandoned = Err<ProbeResult, ServiceFailure>(Unreachable());

  void cancel() {
    _cancelled = true;
    _client?.close();
  }

  Future<Result<ProbeResult, ServiceFailure>> run(
    ExplainLocalNetwork explain,
  ) async {
    try {
      if (!await _mayUseNetwork(explain)) {
        return const Err(PermissionDenied());
      }
      if (_cancelled) return _abandoned;

      var credential = input.credential;
      var connected = false;
      final handler = module.sessionHandler;
      final signsIn = switch (input.authKind) {
        AuthKind.userPassword || AuthKind.mediaServerAccount => true,
        AuthKind.apiKey || AuthKind.quickConnect || AuthKind.none => false,
      };
      if (signsIn && handler != null) {
        final http = _StatusClient(_open(credential));
        final login = await handler.login(
          authKind: input.authKind,
          credential: credential,
          http: http,
        );
        _client?.close();
        connected = http.connected;
        switch (login) {
          case Ok(:final value):
            _log.addCredential(Credential(sessionCookie: value));
            credential = _withSession(credential, value);
          case Err(:final error):
            return Err(
              _unlessConnected(_ofSignIn(error, http.status), connected),
            );
        }
        if (_cancelled) return _abandoned;
      }
      final http = _StatusClient(_open(credential));
      final probe = await module.probe(_context(http));
      return switch (probe) {
        Ok() => probe,
        Err(:final error) => Err(
          _unlessConnected(error, connected || http.connected),
        ),
      };
    } catch (error) {
      _log.log(
        LogLevel.error,
        'A connection test failed (${error.runtimeType})',
      );
      return const Err(MalformedResponse());
    } finally {
      _client?.close();
    }
  }

  static ServiceFailure _ofSignIn(ServiceFailure failure, int? status) =>
      switch ((failure, status)) {
        (OutcomeUnknown(), 502 || 504) => ServerError(statusCode: status),
        (OutcomeUnknown(), _) => const Unreachable(),
        _ => failure,
      };

  static ServiceFailure _unlessConnected(
    ServiceFailure failure,
    bool connected,
  ) => switch (failure) {
    Unreachable(connectionFailed: true) when connected => const Unreachable(),
    _ => failure,
  };

  Future<bool> _mayUseNetwork(ExplainLocalNetwork explain) => mayUseNetwork(
    host: input.url.host,
    localNetwork: _localNetwork,
    log: _log,
    explain: explain,
    cancelled: () => _cancelled,
  );

  InstanceHttpClient _open(Credential credential) {
    final settings = ConnectionSettings(
      url: input.url,
      authKind: input.authKind,
      credential: credential,
      certPin: input.certPin,
      customCa: input.customCa,
    );
    final client = _client = InstanceHttpClient(
      settings: () async => settings,
      apiKeyHeader: module.descriptor.apiKeyHeader,
      log: _log,
      localNetwork: _localNetwork,
      timeout: _timeout,
    );
    if (_cancelled) client.close();
    return client;
  }

  InstanceContext _context(ServiceHttpClient http) {
    final now = DateTime.now().toUtc();
    return InstanceContext(
      instance: Instance(
        id: _unsavedId,
        profileId: _unsavedId,
        name: module.descriptor.displayName,
        serviceType: module.id,
        url: input.url,
        authKind: input.authKind,
        certPin: input.certPin,
        customCa: input.customCa,
        createdAt: now,
        updatedAt: now,
      ),
      http: http,
      artwork: _artwork.loaderFor(_unsavedId, http),
      cache: _cache.scope(_unsavedId),
      navigator: _navigator,
      logger: _log,
    );
  }

  static Credential _withSession(Credential credential, String cookie) =>
      Credential(
        apiKey: credential.apiKey,
        username: credential.username,
        password: credential.password,
        basicUser: credential.basicUser,
        basicPassword: credential.basicPassword,
        customHeaders: credential.customHeaders,
        sessionCookie: cookie,
      );
}

final class _StatusClient implements ServiceHttpClient {
  _StatusClient(this._client);

  final ServiceHttpClient _client;

  int? status;

  var connected = false;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final result = await _client.send(request);
    if (result case Ok() || Err(error: HttpError(response: _?))) {
      connected = true;
    }
    status = switch (result) {
      Ok(:final value) => value.statusCode,
      Err(:final error) => error.response?.statusCode,
    };
    return result;
  }
}
