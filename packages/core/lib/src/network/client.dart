library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import '../instances/auth_kind.dart';
import '../instances/credential.dart';
import '../instances/instance_rules.dart';
import '../instances/profile_repository.dart';
import '../logging/diagnostic_log.dart';
import '../logging/log_level.dart';
import '../logging/secret_redactor.dart';
import '../module/api_key_header.dart';
import '../module/result.dart';
import '../module/service_failure.dart';
import '../platform/local_network_permission.dart';
import '../platform/local_network_permission_state.dart';
import 'connection_settings.dart';
import 'http_error.dart';
import 'http_method.dart';
import 'read_uri.dart';
import 'request_body.dart';
import 'service_http_client.dart';
import 'service_request.dart';
import 'service_response.dart';
import 'trust.dart';

const _maximumRedirects = 5;

const _redirectStatuses = {301, 302, 303, 307, 308};

const _attemptSteps = 10;

final class InstanceHttpClient implements ServiceHttpClient {
  InstanceHttpClient({
    required this._settings,
    required this._apiKeyHeader,
    required this._log,
    required this._localNetwork,
    this._timeout = const Duration(seconds: 30),
  });

  InstanceHttpClient.saved({
    required ProfileRepository profiles,
    required String instanceId,
    required ApiKeyHeader? apiKeyHeader,
    required DiagnosticLog log,
    required LocalNetworkPermission localNetwork,
    Duration timeout = const Duration(seconds: 30),
  }) : this(
         settings: () async {
           final found = await profiles.instanceWithCredential(instanceId);
           return found == null
               ? null
               : ConnectionSettings.saved(found.instance, found.credential);
         },
         apiKeyHeader: apiKeyHeader,
         log: log,
         localNetwork: localNetwork,
         timeout: timeout,
       );

  final Future<ConnectionSettings?> Function() _settings;
  final ApiKeyHeader? _apiKeyHeader;
  final DiagnosticLog _log;
  final LocalNetworkPermission _localNetwork;

  final Duration _timeout;

  final _clients = <(String?, String?), Dio>{};

  var _closed = false;

  void close() {
    _closed = true;
    for (final client in _clients.values) {
      client.close(force: true);
    }
  }

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final ConnectionSettings? settings;
    try {
      settings = await _settings();
    } catch (error) {
      return _unsent(
        request,
        const Unreachable(),
        'the settings could not be read (${error.runtimeType})',
      );
    }
    if (settings == null) {
      return _unsent(request, const Unreachable(), 'there are no settings');
    }
    return sendWith(settings, request);
  }

  Future<Result<ServiceResponse, HttpError>> sendWith(
    ConnectionSettings settings,
    ServiceRequest request,
  ) async {
    _log.addCredential(settings.credential);

    if (_closed) {
      return _unsent(request, const Unreachable(), 'the client is closed');
    }
    final url = settings.url;
    if (!(url.isScheme('http') || url.isScheme('https')) ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty) {
      return _unsent(request, const Unreachable(), 'the address is not usable');
    }
    if (!url.isScheme('https') && settings.certPin != null) {
      return _unsent(
        request,
        const Unreachable(),
        'a certificate pin needs https',
      );
    }
    final headers = _headers(request, settings);
    if (headers == null) {
      return _unsent(request, const Validation([]), 'a header cannot be sent');
    }
    final Dio client;
    try {
      client = _clientFor(settings);
    } on TlsException {
      return _unsent(
        request,
        const Unreachable(),
        'the certificate authority cannot be read',
      );
    }
    final result = await _exchange(
      client,
      request,
      settings,
      _address(url, request),
      headers,
      _encodeBody(request.body),
    );
    final check = _apiKeyHeader?.check;
    return check != null &&
            !request.refusalIsLocal &&
            settings.authKind == AuthKind.apiKey &&
            settings.credential.apiKey != null
        ? _checkKey(check, settings, request, result)
        : result;
  }

  Future<Result<ServiceResponse, HttpError>> _checkKey(
    ApiKeyCheck check,
    ConnectionSettings settings,
    ServiceRequest request,
    Result<ServiceResponse, HttpError> result,
  ) async {
    if (result
        case Err(
          error: HttpError(
            :final response?,
            failure: final failure && (AuthFailed() || Forbidden()),
          ),
        )
        when response.statusCode == 401 || check.refuses(response)) {
      var rejected = true;
      if (request.method != HttpMethod.get || request.path != check.path) {
        final answer = await sendWith(
          settings,
          ServiceRequest(HttpMethod.get, check.path),
        );
        rejected = switch (answer) {
          Err(error: HttpError(failure: AuthFailed())) => true,
          _ => false,
        };
      }
      if (rejected == failure is AuthFailed) return result;
      return Err(
        HttpError(
          rejected
              ? AuthFailed(authKind: settings.authKind)
              : const Forbidden(),
          response: response,
        ),
      );
    }
    return result;
  }

  Dio _clientFor(ConnectionSettings settings) {
    final certPin = settings.certPin;
    final customCa = settings.url.isScheme('https') ? settings.customCa : null;
    return _clients[(certPin, customCa)] ??= _newDio(
      _timeout,
      newHttpClient(certPin: certPin, customCa: customCa),
    );
  }

  Future<Result<ServiceResponse, HttpError>> _exchange(
    Dio client,
    ServiceRequest request,
    ConnectionSettings settings,
    Uri address,
    Map<String, String> headers,
    Uint8List? body,
  ) async {
    final isRead = request.method == HttpMethod.get;
    var uri = address;
    var redirects = 0;
    var retried = false;
    while (true) {
      final ServiceResponse response;
      try {
        response = await _attempt(
          client,
          request.method,
          uri,
          headers,
          body,
          request.maxBytes,
          wait: request.timeout,
        );
      } on _ResponseTooLarge {
        return _failed(
          request,
          isRead
              ? const MalformedResponse(tooLarge: true)
              : const OutcomeUnknown(),
          cause: 'the answer is over ${request.maxBytes} bytes',
        );
      } on DioException catch (error) {
        if (error.error case CertificateRefusal(:final failure)) {
          return _failed(request, failure, cause: 'nothing sent');
        }
        final fault = _faultOf(error);
        if (fault == _Fault.lost && isRead && !retried) {
          retried = true;
          continue;
        }
        return _failed(
          request,
          await _failureOfFault(
            fault,
            uri.host,
            isRead: isRead,
            first: !retried && redirects == 0,
          ),
          cause: '${fault.name}, ${error.error.runtimeType}',
        );
      }

      if (!_redirectStatuses.contains(response.statusCode)) {
        final failure = _failureOfResponse(response, settings, isRead: isRead);
        return failure == null
            ? Ok(response)
            : _failed(request, failure, response: response);
      }

      final target = _target(uri, response);
      if (target == null) {
        return _failed(request, const Redirected(), response: response);
      }
      if (isOtherOrigin(address, target)) {
        final host = target.host.isEmpty ? null : target.host;
        return _failed(request, Redirected(host: host), response: response);
      }
      if (!isRead || redirects == _maximumRedirects) {
        return _failed(request, const Redirected(), response: response);
      }
      redirects++;
      uri = target.replace(userInfo: '').removeFragment();
    }
  }

  Future<ServiceResponse> _attempt(
    Dio client,
    HttpMethod method,
    Uri uri,
    Map<String, String> headers,
    Uint8List? body,
    int maxBytes, {
    Duration? wait,
  }) async {
    final cancel = CancelToken();
    final whole = _timeout * _attemptSteps;
    final deadline = Timer(
      wait != null && wait > whole ? wait : whole,
      cancel.cancel,
    );
    try {
      final response = await client.requestUri<ResponseBody>(
        uri,
        data: body,
        cancelToken: cancel,
        options: Options(
          method: method.name.toUpperCase(),
          headers: {...headers},
          receiveTimeout: wait,
          responseType: ResponseType.stream,
        ),
      );
      final stream = response.data!.stream;
      final declared = int.tryParse(
        response.headers.value('content-length') ?? '',
      );
      if (declared != null && declared > maxBytes) {
        await stream.listen(null).cancel();
        throw const _ResponseTooLarge();
      }
      final bytes = BytesBuilder(copy: false);
      final options = response.requestOptions;
      try {
        await for (final chunk in stream.timeout(
          wait ?? _timeout,
          onTimeout: (sink) => sink.addError(
            DioException.receiveTimeout(
              timeout: wait ?? _timeout,
              requestOptions: options,
            ),
          ),
        )) {
          if (cancel.isCancelled) {
            throw DioException.requestCancelled(
              requestOptions: options,
              reason: cancel.cancelError,
            );
          }
          bytes.add(chunk);
          if (bytes.length > maxBytes) {
            cancel.cancel();
            throw const _ResponseTooLarge();
          }
        }
      } on _ResponseTooLarge {
        rethrow;
      } on DioException {
        rethrow;
      } on Object catch (error) {
        throw DioException(requestOptions: options, error: error);
      }
      return ServiceResponse(
        statusCode: response.statusCode!,
        headers: response.headers.map,
        bytes: bytes.takeBytes(),
      );
    } finally {
      deadline.cancel();
    }
  }

  Map<String, String>? _headers(
    ServiceRequest request,
    ConnectionSettings settings,
  ) {
    final credential = settings.credential;
    final headers = <String, String>{
      if (request.body case final body?)
        'content-type': switch (body) {
          JsonBody() => 'application/json; charset=utf-8',
          FormBody() => 'application/x-www-form-urlencoded',
          MultipartBody(:final contentType) => contentType,
        },
    };
    final cookies = <String>[];
    var valid = true;
    void add(String name, String value) {
      valid = valid && isValidHeaderName(name) && _isSendable(value);
      final key = name.toLowerCase();
      if (key == 'cookie') {
        cookies.add(value);
      } else {
        headers[key] = value;
      }
    }

    request.headers.forEach(add);
    credential.customHeaders.forEach(add);
    if (hasBasicAuth(credential)) {
      final login =
          '${credential.basicUser ?? ''}:${credential.basicPassword ?? ''}';
      add('authorization', 'Basic ${base64Encode(utf8.encode(login))}');
    }
    final apiKeyHeader = _apiKeyHeader;
    final apiKey = credential.apiKey;
    if (settings.authKind == AuthKind.apiKey &&
        apiKeyHeader != null &&
        apiKey != null) {
      add(apiKeyHeader.name, '${apiKeyHeader.prefix}$apiKey');
    }
    if (credential.sessionCookie case final session?) add('cookie', session);
    if (cookies.isNotEmpty) headers['cookie'] = cookies.join('; ');
    return valid ? headers : null;
  }

  ServiceFailure? _failureOfResponse(
    ServiceResponse response,
    ConnectionSettings settings, {
    required bool isRead,
  }) => switch (response.statusCode) {
    final status
        when settings.authKind == AuthKind.apiKey &&
            status == _apiKeyHeader?.rejectionStatus =>
      AuthFailed(authKind: settings.authKind),
    >= 200 && < 300 => _isWebPage(response) ? const ProxyInterception() : null,
    400 when response.text.contains('Invalid Hostname') => const HostRejected(),
    400 || 422 => Validation(_messages(response, settings.credential)),
    401 => AuthFailed(authKind: settings.authKind),
    403 => const Forbidden(),
    404 => const NotFound(),
    409 => Conflict(_messages(response, settings.credential)),
    421 => const HostRejected(),
    502 || 504 when !isRead => const OutcomeUnknown(),
    final status => ServerError(
      statusCode: status,
      message: _serverMessage(response, settings.credential),
    ),
  };

  Future<ServiceFailure> _failureOfFault(
    _Fault fault,
    String host, {
    required bool isRead,
    required bool first,
  }) async {
    final timedOut = fault == _Fault.connectTimeout || fault == _Fault.timeout;
    final state = timedOut ? await _permissionState(host) : null;
    if (state == LocalNetworkPermissionState.denied) {
      return const PermissionDenied();
    }
    final failure = switch (fault) {
      _Fault.dns => const DnsFailure(),
      _Fault.notConnected ||
      _Fault.connectTimeout => Unreachable(connectionFailed: first),
      _ when !isRead => const OutcomeUnknown(),
      _Fault.timeout || _Fault.overdue || _Fault.lost => const Unreachable(),
      _Fault.malformed => const MalformedResponse(),
    };
    if (failure is Unreachable &&
        state == LocalNetworkPermissionState.notCovered) {
      return Unreachable(
        connectionFailed: failure.connectionFailed,
        networkNotCovered: true,
      );
    }
    return failure;
  }

  Future<LocalNetworkPermissionState?> _permissionState(String host) async {
    try {
      return await _localNetwork.status(host);
    } catch (error) {
      _log.log(
        LogLevel.warning,
        'Local network permission unknown (${error.runtimeType})',
      );
      return null;
    }
  }

  Result<ServiceResponse, HttpError> _unsent(
    ServiceRequest request,
    ServiceFailure failure,
    String reason,
  ) => _failed(request, failure, cause: 'nothing sent, $reason');

  Result<ServiceResponse, HttpError> _failed(
    ServiceRequest request,
    ServiceFailure failure, {
    ServiceResponse? response,
    String? cause,
  }) {
    _log.log(
      LogLevel.warning,
      [
        'HTTP ${request.method.name} failed: ${failure.runtimeType}',
        if (response != null) 'status ${response.statusCode}',
        ?cause,
      ].join(', '),
    );
    return Err(HttpError(failure, response: response));
  }
}

final class _ResponseTooLarge implements Exception {
  const _ResponseTooLarge();
}

enum _Fault {
  dns,

  notConnected,

  connectTimeout,

  timeout,

  overdue,

  lost,

  malformed,
}

_Fault _faultOf(DioException exception) => switch (exception) {
  DioException(type: DioExceptionType.connectionTimeout) =>
    _Fault.connectTimeout,
  DioException(
    type: DioExceptionType.sendTimeout || DioExceptionType.receiveTimeout,
  ) =>
    _Fault.timeout,
  DioException(type: DioExceptionType.cancel) => _Fault.overdue,
  DioException(
    type: DioExceptionType.connectionError,
    error: SocketException(:final message),
  ) =>
    message.startsWith('Failed host lookup') ? _Fault.dns : _Fault.notConnected,
  DioException(error: HandshakeException() || CertificateException()) =>
    _Fault.notConnected,
  DioException(error: HttpException(:final message))
      when _unreadable.hasMatch(message) =>
    _Fault.malformed,
  DioException(error: FormatException()) => _Fault.malformed,
  _ => _Fault.lost,
};

final _unreadable = RegExp(
  '^(Invalid |Failed to parse HTTP|Illegal value |Chunk size overflows|'
  'Content-Length |The Content-Length header occurred more than once)|'
  r'exceeds the \d+ size limit$',
);

Dio _newDio(Duration timeout, HttpClient httpClient) =>
    Dio(
        BaseOptions(
          connectTimeout: timeout,
          sendTimeout: timeout,
          receiveTimeout: timeout,
          responseType: ResponseType.bytes,
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      )
      ..httpClientAdapter = IOHttpClientAdapter(
        createHttpClient: () => httpClient,
      )
      ..interceptors.removeImplyContentTypeInterceptor();

String _encode(String text) => Uri.encodeComponent(text).replaceAllMapped(
  RegExp("[!'()*]"),
  (m) => '%${m[0]!.codeUnitAt(0).toRadixString(16).toUpperCase()}',
);

Uri _address(Uri url, ServiceRequest request) {
  final base = url.path.replaceFirst(RegExp(r'/+$'), '');
  final path = request.path.split('/').map(_encode).join('/');
  final query = [
    for (final MapEntry(:key, value: values) in request.query.entries)
      for (final value in values) '${_encode(key)}=${_encode(value)}',
  ].join('&');
  return Uri.parse(
    '${url.scheme}://${url.authority}$base/$path'
    '${query.isEmpty ? '' : '?$query'}',
  );
}

Uint8List? _encodeBody(RequestBody? body) => switch (body) {
  null => null,
  JsonBody(:final value) => utf8.encode(jsonEncode(value)),
  FormBody(:final fields) => utf8.encode(
    [
      for (final MapEntry(:key, :value) in fields.entries)
        '${Uri.encodeQueryComponent(key)}=${Uri.encodeQueryComponent(value)}',
    ].join('&'),
  ),
  final MultipartBody multipart => multipart.encode(),
};

bool _isSendable(String value) => value.codeUnits.every(
  (unit) => unit == 0x09 || (unit >= 0x20 && unit < 0x7f),
);

Uri? _target(Uri from, ServiceResponse response) {
  final location = response.headers['location']?.firstOrNull;
  if (location == null) return null;
  final reference = tryReadUri(location);
  return reference == null ? null : from.resolveUri(reference);
}

bool _isWebPage(ServiceResponse response) {
  final type = response.headers['content-type']?.firstOrNull;
  return type?.split(';').first.trim().toLowerCase() == 'text/html';
}

final _url = RegExp(
  r'''[a-z][a-z0-9+.-]*://[^\s"'<>]+''',
  caseSensitive: false,
);

List<String> _messages(ServiceResponse response, Credential credential) {
  final Object? json;
  try {
    json = jsonDecode(response.text);
  } on FormatException {
    return const [];
  }
  return [
    if (json is List<Object?>)
      for (final entry in json)
        if (entry case {'errorMessage': final String message})
          ?_tidy(message, credential),
    if (json case final String message) ?_tidy(message, credential),
    if (json case {'message': final String message})
      ?_tidy(message, credential),
    if (json case {'errors': final Map<String, Object?> errors})
      for (final messages in errors.values)
        if (messages is List<Object?>)
          for (final message in messages)
            if (message is String) ?_tidy(message, credential),
  ];
}

const _messageLimit = 200;

final _invisible = RegExp(
  r'[\p{Cf}\p{Cs}\p{Co}\p{Cn}\u180b-\u180d\ufe00-\ufe0f\u{e0100}-\u{e01ef}]',
  unicode: true,
);

final _marks = RegExp(r'(\p{M}{3})\p{M}+', unicode: true);
final _markup = RegExp(r'<[^>]*>?');
final _controls = RegExp(r'[\p{Cc}\p{Zl}\p{Zp}]+', unicode: true);

String? _serverMessage(ServiceResponse response, Credential credential) {
  try {
    return _cleanServerMessage(response, credential);
    // ignore: avoid_catches_without_on_clauses
  } catch (_) {
    return null;
  }
}

const _messageBodyLimit = 4096;

String? _cleanServerMessage(ServiceResponse response, Credential credential) {
  if (_isWebPage(response) || response.bytes.length > _messageBodyLimit) {
    return null;
  }
  final body = response.text;
  if (body.trim().isEmpty) return null;
  Object? json;
  try {
    json = jsonDecode(body);
  } on FormatException {
    if (body.trimLeft().startsWith('<')) return null;
    json = body;
  }
  final raw = switch (json) {
    final String text => text,
    {'message': final String text} => text,
    {'error': final String text} => text,
    {'detail': final String text} => text,
    _ => null,
  };
  if (raw == null) return null;
  return _tidy(raw, credential);
}

String? _tidy(String raw, Credential credential) {
  final redactor = SecretRedactor()..addCredential(credential);
  final clean = redactor
      .redact(raw.replaceAll(_invisible, ''))
      .replaceAll(_url, SecretRedactor.marker)
      .replaceAll(_markup, ' ')
      .replaceAll(_controls, ' ')
      .replaceAllMapped(_marks, (match) => match[1]!)
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (clean.isEmpty) return null;
  final runes = clean.runes;
  return runes.length <= _messageLimit
      ? clean
      : '${String.fromCharCodes(runes.take(_messageLimit)).trimRight()}...';
}
