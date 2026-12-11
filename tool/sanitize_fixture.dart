import 'dart:convert';
import 'dart:io';

import 'fixture_allow_list.dart';

class UnsanitizableInput implements Exception {
  const UnsanitizableInput(this.message);

  final String message;

  @override
  String toString() => message;
}

class FixtureSanitizer {
  final _placeholders = <String, String>{};
  final _hashes = <String, String>{};
  final _keys = <String, String>{};

  String sanitize(String body) {
    final text = body.trim();
    if (isSafePlainText(text)) return text.isEmpty ? '' : '$text\n';
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      throw const UnsanitizableInput(
        'Not JSON and not a known plain text response.',
      );
    }
    return '${const JsonEncoder.withIndent('  ').convert(sanitizeJson(json))}\n';
  }

  Object? sanitizeJson(Object? json) => _value(json, '', private: false);

  Object? _value(Object? value, String field, {required bool private}) {
    return switch (value) {
      null || bool() => value,
      num() when !value.isFinite => throw const UnsanitizableInput(
        'A number is out of range.',
      ),
      num() => private ? 0 : value,
      String() => private ? _privateString(value) : _string(value, field),
      List<Object?>() => [
        for (final item in value) _value(item, field, private: private),
      ],
      Map<String, Object?>() => _object(value, private: private),
      _ => throw const UnsanitizableInput('Unsupported value.'),
    };
  }

  Map<String, Object?> _object(
    Map<String, Object?> object, {
    required bool private,
  }) {
    final isSetting = object.keys.map(_normalize).any(_settingNames.contains);
    final result = <String, Object?>{};
    for (final MapEntry(:key, :value) in object.entries) {
      var name = _hexHash.hasMatch(key)
          ? _fakeHash(key)
          : _isFieldName(key)
          ? key
          : _renamedKey(key);
      while (result.containsKey(name)) {
        name = '${name}_';
      }
      result[name] = _value(
        value,
        _normalize(key),
        private:
            private ||
            _isPrivateName(key) ||
            (isSetting && _normalize(key) == 'value'),
      );
    }
    return result;
  }

  String _renamedKey(String key) =>
      _keys.putIfAbsent(key, () => 'redactedKey${_keys.length + 1}');

  String _privateString(String value) => value.isEmpty ? '' : 'redacted';

  String _string(String value, String field) {
    if (value.isEmpty || isAllowedString(value, field)) return value;
    if (_hashFields.contains(field) && _hexHash.hasMatch(value)) {
      return _fakeHash(value);
    }
    return _placeholders.putIfAbsent(
      value,
      () => _placeholder(value, _placeholders.length + 1),
    );
  }

  String _fakeHash(String value) {
    final fake = _hashes.putIfAbsent(
      value.toLowerCase(),
      () => 'abcdef${'${_hashes.length + 1}'.padLeft(value.length - 6, '0')}',
    );
    return value == value.toUpperCase() ? fake.toUpperCase() : fake;
  }
}

String _placeholder(String value, int n) {
  final match = _extension.firstMatch(value);
  final extension = match == null ? '' : '.${match[1]!.toLowerCase()}';
  final lower = value.toLowerCase();
  for (final scheme in const ['http', 'https']) {
    if (lower.startsWith('$scheme://')) {
      return '$scheme://redacted.invalid/$n$extension';
    }
  }
  if (_email.hasMatch(value)) return 'user$n@redacted.invalid';
  if (value.startsWith(r'\\')) return '\\\\redacted.invalid\\$n$extension';
  if (_drive.hasMatch(value)) return 'C:\\redacted\\$n$extension';
  if (value.startsWith('/')) return '/redacted/$n$extension';
  return 'redacted-$n';
}

bool _isFieldName(String key) =>
    knownFieldNames.contains(key) ||
    _seasonNumber.hasMatch(key) ||
    (_identifier.hasMatch(key) && _digit.allMatches(key).length <= 3);

String _normalize(String key) =>
    key.toLowerCase().replaceAll(_notAlphanumeric, '');

bool _isPrivateName(String key) {
  final joined = _normalize(key);
  if (joined == 'key' || _privateFragments.any(joined.contains)) return true;
  return _word
      .allMatches(key)
      .any((word) => _privateWords.contains(word[0]!.toLowerCase()));
}

final _hexHash = RegExp(r'^([0-9a-fA-F]{32}|[0-9a-fA-F]{40}|[0-9a-fA-F]{64})$');
final _email = RegExp(r'^[^\s/\\:]+@[^\s/\\:]+$');
final _drive = RegExp(r'^[A-Za-z]:[\\/]');
final _extension = RegExp(
  r'\.(jpg|jpeg|png|mkv|mp4|avi|srt|ass|flac|mp3|m4a|epub|mobi|nzb|torrent)$',
  caseSensitive: false,
);
final _identifier = RegExp(r'^[A-Za-z_][A-Za-z0-9_]{0,39}$');
final _seasonNumber = RegExp(r'^\d{1,3}$');
final _digit = RegExp(r'\d');
final _notAlphanumeric = RegExp('[^a-z0-9]');
final _word = RegExp('[A-Z]+(?![a-z])|[A-Z]?[a-z]+');

const _settingNames = {'name', 'key', 'label'};

const _hashFields = {
  'hash',
  'infohash',
  'infohashv1',
  'infohashv2',
  'torrentinfohash',
  'torrentsremoved',
  'downloadid',
};

const _privateFragments = [
  'password',
  'passwd',
  'passphrase',
  'passkey',
  'secret',
  'token',
  'apikey',
  'accesskey',
  'privatekey',
  'rsskey',
  'cookie',
  'credential',
  'chatid',
  'webhook',
];

const _privateWords = {
  'address',
  'auth',
  'chat',
  'csrf',
  'discord',
  'email',
  'gid',
  'host',
  'ip',
  'jellyfin',
  'latitude',
  'longitude',
  'otp',
  'pass',
  'phone',
  'pin',
  'plex',
  'port',
  'pwd',
  'salt',
  'sender',
  'session',
  'sid',
  'telegram',
  'uid',
  'xsrf',
};

Future<int> run(List<String> arguments, StringSink errors) async {
  if (arguments.isEmpty || arguments.length.isOdd) {
    errors.writeln(
      'Usage: dart run tool/sanitize_fixture.dart <raw> <sanitized> [...]',
    );
    return 64;
  }
  final sanitizer = FixtureSanitizer();
  final outputs = <String, String>{};
  for (var i = 0; i < arguments.length; i += 2) {
    try {
      final body = await File(arguments[i]).readAsString();
      final output = arguments[i + 1];
      if (!File(output).parent.existsSync() || Directory(output).existsSync()) {
        errors.writeln(
          'Output ${i ~/ 2 + 1}: not a file in an existing directory. '
          'Nothing was written.',
        );
        return 73;
      }
      outputs[output] = sanitizer.sanitize(body);
    } on UnsanitizableInput catch (e) {
      errors.writeln('Input ${i ~/ 2 + 1}: $e Nothing was written.');
      return 65;
    } on FileSystemException {
      errors.writeln(
        'Input ${i ~/ 2 + 1}: cannot be read as UTF-8 text. Nothing was written.',
      );
      return 66;
    }
  }
  for (final MapEntry(:key, :value) in outputs.entries) {
    try {
      await File(key).writeAsString(value);
    } on FileSystemException {
      errors.writeln('Cannot write $key. Other outputs may have been written.');
      return 73;
    }
  }
  return 0;
}

Future<void> main(List<String> arguments) async {
  exitCode = await run(arguments, stderr);
}
