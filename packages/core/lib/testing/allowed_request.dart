import '../src/network/http_method.dart';
import '../src/network/service_request.dart';
import 'body_rule.dart';
import 'param_rule.dart';

enum RequestClass { read, write, authentication }

final class AllowedRequest {
  AllowedRequest.read(String path, {Map<String, ParamRule> query = const {}})
    : this._(
        RequestClass.read,
        HttpMethod.get,
        path,
        query,
        const BodyRule.none(),
      );

  AllowedRequest.write(
    HttpMethod method,
    String path, {
    Map<String, ParamRule> query = const {},
    BodyRule body = const BodyRule.none(),
  }) : this._(RequestClass.write, method, path, query, body);

  AllowedRequest.authentication(
    HttpMethod method,
    String path, {
    Map<String, ParamRule> query = const {},
    BodyRule body = const BodyRule.none(),
  }) : this._(RequestClass.authentication, method, path, query, body);

  AllowedRequest._(
    this.requestClass,
    this.method,
    this.path,
    Map<String, ParamRule> query,
    this.body,
  ) : query = Map.unmodifiable(query),
      _segments = path.split('/') {
    for (final (index, segment) in _segments.indexed) {
      final valid = segment == '**'
          ? requestClass == RequestClass.read &&
                index > 0 &&
                index == _segments.length - 1
          : _placeholder.hasMatch(segment) ||
                (_alternatives(segment)?.every(_isPlain) ?? _isPlain(segment));
      if (!valid) throw ArgumentError.value(path, 'path', 'Not a path pattern');
    }
  }

  static final _plain = RegExp(r'^[A-Za-z0-9._~-]+$');
  static final _number = RegExp(r'^[0-9]+$');
  static final _placeholder = RegExp(r'^\{[A-Za-z]+\}$');

  final RequestClass requestClass;

  final HttpMethod method;

  final String path;

  final Map<String, ParamRule> query;

  final BodyRule body;

  final List<String> _segments;

  bool permits(ServiceRequest request) =>
      request.method == method &&
      _matchesPath(request.path) &&
      ParamRule.permitsAll(query, request.query) &&
      body.permits(request.body);

  bool _matchesPath(String requested) {
    final actual = requested.split('/');
    if (!actual.every(_isPlain)) return false;
    final open = _segments.last == '**';
    final fixed = open ? _segments.length - 1 : _segments.length;
    if (open ? actual.length <= fixed : actual.length != fixed) return false;
    for (var i = 0; i < fixed; i++) {
      final pattern = _segments[i];
      final matches = _placeholder.hasMatch(pattern)
          ? _number.hasMatch(actual[i])
          : _alternatives(pattern)?.contains(actual[i]) ?? pattern == actual[i];
      if (!matches) return false;
    }
    return true;
  }

  static bool _isPlain(String segment) =>
      _plain.hasMatch(segment) && !segment.endsWith('.');

  static List<String>? _alternatives(String segment) =>
      segment.startsWith('{') && segment.endsWith('}') && segment.contains('|')
      ? segment.substring(1, segment.length - 1).split('|')
      : null;
}
