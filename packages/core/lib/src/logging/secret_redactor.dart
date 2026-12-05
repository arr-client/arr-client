import 'dart:convert';

import '../instances/credential.dart';

final class SecretRedactor {
  static const marker = '[redacted]';

  static const minimumSecretLength = 4;

  final _known = <String, RegExp>{};

  Set<String> addSecrets(Iterable<String> secrets) {
    final added = <String>{};
    for (final secret in secrets) {
      for (final value in {secret, secret.trim()}) {
        if (value.length < minimumSecretLength) continue;
        final json = jsonEncode(value);
        for (final form in [
          value,
          json.substring(1, json.length - 1),
          ..._urlForms(value),
        ]) {
          if (_known.containsKey(form)) continue;
          _known[form] = RegExp(RegExp.escape(form), caseSensitive: false);
          added.add(form);
        }
      }
    }
    return added;
  }

  Set<String> addCredential(Credential credential) {
    final basicUser = credential.basicUser;
    final basicPassword = credential.basicPassword;
    final cookie = credential.sessionCookie;
    return addSecrets([
      ?credential.apiKey,
      ?credential.username,
      ?credential.password,
      ?basicUser,
      ?basicPassword,
      if (basicUser != null)
        base64Encode(utf8.encode('$basicUser:${basicPassword ?? ''}')),
      for (final MapEntry(key: name, :value)
          in credential.customHeaders.entries) ...[
        value,
        if (_headerScheme.matchAsPrefix(value) case final scheme?)
          value.substring(scheme.end),
        if (name.trim().toLowerCase() == 'cookie') ..._cookieValues(value),
      ],
      if (cookie != null) ..._cookieValues(cookie),
    ]);
  }

  static Iterable<String> _cookieValues(String header) sync* {
    for (final pair in header.split(';')) {
      final value = pair.substring(pair.indexOf('=') + 1);
      yield value;
      final bare = value.trim();
      if (bare.length > 1 && bare.startsWith('"') && bare.endsWith('"')) {
        yield bare.substring(1, bare.length - 1);
      }
    }
  }

  static final _headerScheme = RegExp(
    r'\s*(?:bearer|basic|token|apikey)[ \t]+',
    caseSensitive: false,
  );

  String redact(String text) => _guarded(() {
    final spans = [
      for (final pattern in _known.values)
        for (final match in pattern.allMatches(text)) (match.start, match.end),
    ];
    var unseen = text;
    for (final rule in _rules) {
      final found = [
        for (final (start, end) in rule(unseen))
          if (end > start) (start, end),
      ];
      spans.addAll(found);
      unseen = _replace(unseen, found, (length) => '\u0001' * length);
    }
    return _replace(text, spans, (_) => marker);
  });

  static String _guarded(String Function() redaction) {
    try {
      return redaction();
    } catch (_) {
      return marker;
    }
  }

  static String _replace(
    String text,
    List<(int, int)> spans,
    String Function(int length) replacement,
  ) {
    if (spans.isEmpty) return text;
    spans.sort((a, b) => a.$1.compareTo(b.$1));

    final result = StringBuffer();
    var copied = 0;
    var (start, end) = spans.first;
    void replaceSpan() {
      result
        ..write(text.substring(copied, start))
        ..write(replacement(end - start));
      copied = end;
    }

    for (final (nextStart, nextEnd) in spans.skip(1)) {
      if (nextStart <= end) {
        if (nextEnd > end) end = nextEnd;
      } else {
        replaceSpan();
        (start, end) = (nextStart, nextEnd);
      }
    }
    replaceSpan();
    result.write(text.substring(copied));
    return result.toString();
  }

  static List<String> _urlForms(String value) {
    try {
      final component = Uri.encodeComponent(value);
      return [
        component,
        component.replaceAllMapped(
          RegExp("[!'()*]"),
          (m) => '%${m[0]!.codeUnitAt(0).toRadixString(16).toUpperCase()}',
        ),
        Uri.encodeQueryComponent(value),
        Uri.encodeFull(value),
      ];
    } on ArgumentError {
      return const [];
    }
  }

  static final _rules = <Iterable<(int, int)> Function(String)>[
    (text) => _afterPrefix(_userInfo, text, suffix: 1),
    (text) => _afterPrefix(_query, text),
    (text) => _afterPrefix(_fragment, text),
    (text) => _afterPrefix(_headerValueError, text),
    _namedValues,
    _schemeTokens,
    (text) => _hexKey.allMatches(text).map((m) => (m.start, m.end)),
  ];

  static Iterable<(int, int)> _schemeTokens(String text) =>
      _afterPrefix(_scheme, text).where((span) {
        final (start, end) = span;
        return _colon.matchAsPrefix(text, end) == null ||
            !_isExactName(text.substring(start, end));
      });

  static bool _isExactName(String word) {
    final lower = word.toLowerCase();
    final joined = lower.replaceAll(RegExp('[-_]'), '');
    return _sensitiveWords.contains(lower) ||
        _sensitivePart.matchAsPrefix(joined)?.end == joined.length;
  }

  static Iterable<(int, int)> _afterPrefix(
    RegExp pattern,
    String text, {
    int suffix = 0,
  }) => pattern
      .allMatches(text)
      .map((m) => (m.start + m[1]!.length, m.end - suffix));

  static Iterable<(int, int)> _namedValues(String text) sync* {
    var done = 0;
    for (final match in _assignment.allMatches(text)) {
      if (match.start < done || !_isSensitive(match[1]!)) continue;
      var start = match.end;
      if (start == text.length) continue;
      final int end;
      final first = text[start];
      final closing = first == '"' || first == "'"
          ? _closingQuote(text, start)
          : null;
      if (closing != null) {
        start += 1;
        end = closing;
      } else if (first == '{' || first == '[' || first == '(') {
        end = _endOfLine(text, _endOfBrackets(text, start));
      } else {
        end = _endOfLine(text, start);
      }
      yield (start, end);
      done = end;
    }
  }

  static int? _closingQuote(String text, int open) {
    for (var i = open + 1; i < text.length; i++) {
      if (text[i] == '\n' || text[i] == '\r') return null;
      if (text[i] == r'\') {
        i++;
      } else if (text[i] == text[open]) {
        final next = i + 1;
        return next == text.length || _delimiter.hasMatch(text[next])
            ? i
            : null;
      }
    }
    return null;
  }

  static int _endOfLine(String text, int from) {
    final newline = text.indexOf('\n', from);
    return newline < 0 ? text.length : newline;
  }

  static int _endOfBrackets(String text, int from) {
    var depth = 0;
    for (var i = from; i < text.length; i++) {
      if ('{[('.contains(text[i])) depth++;
      if ('}])'.contains(text[i]) && --depth == 0) return i + 1;
    }
    return text.length;
  }

  static bool _isSensitive(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.dart')) return false;
    return _sensitivePart.hasMatch(lower.replaceAll(RegExp('[-_]'), '')) ||
        lower.split(RegExp('[-_.]')).any(_sensitiveWords.contains);
  }

  static const _sensitiveWords = {
    'auth',
    'key',
    'pass',
    'pwd',
    'session',
    'sid',
    'sig',
    'signature',
  };

  static final _sensitivePart = RegExp(
    'apikey|token|password|passwd|passphrase|secret|authorization|cookie|'
    'passkey|rsskey|torrentpass|credential|sessionid|csrf|xsrf|headers|'
    'username|basicuser',
  );

  static final _delimiter = RegExp(r'[\s,;&)}\]]');

  static final _assignment = RegExp(
    r'''(?<![A-Za-z0-9_.-])([A-Za-z0-9_.-]+)(?:\\*["']|\))?[ \t]*[:=]\s*''',
  );

  static final _userInfo = RegExp(
    r'''([a-z0-9+.-]://)[^/?#\s"<>]*@''',
    caseSensitive: false,
  );

  static final _query = RegExp(r'(\?)[^\s"<>]+');

  static final _fragment = RegExp(r'(#)(?=[^\s"<>=#]*=)[^\s"<>]+');

  static final _headerValueError = RegExp(
    r'(header (?:field )?value: ?).*',
    caseSensitive: false,
  );

  static final _scheme = RegExp(
    r'\b((?:[Bb]earer|BEARER|[Bb]asic|BASIC)[ \t]+)(?![a-z]+(?![\w.~+/=-]))'
    r'[\w.~+/=-]{6,}',
  );

  static final _colon = RegExp(r'''["']?[ \t]*:''');

  static final _hexKey = RegExp(
    r'(?<![0-9A-Za-z])[0-9a-fA-F]{32}(?![0-9A-Za-z])',
  );
}
