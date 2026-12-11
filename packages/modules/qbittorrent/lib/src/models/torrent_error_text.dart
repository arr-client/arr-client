library;

import 'package:core/core.dart';

const _marker = SecretRedactor.marker;

const _longest = 160;

final _redactor = SecretRedactor();

final _control = RegExp(r'[\u0000-\u001f\u007f-\u009f]+');

final _address = RegExp(r'(?<![A-Za-z0-9+.-])[A-Za-z][A-Za-z0-9+.-]*://\S*');

final _email = RegExp(
  r'(?<![A-Za-z0-9._%+-])[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+',
);

final _bracketed = RegExp(r'\[[0-9A-Fa-f:.]*:[0-9A-Fa-f:.]*\](?::\d{1,5})?');

final _ipv6 = RegExp(
  r'(?<![\w:])(?=[0-9A-Fa-f:]*::|(?:[0-9A-Fa-f]{1,4}:){7})'
  r'[0-9A-Fa-f:]{2,39}(?![\w:])',
);

final _ipv4 = RegExp(r'\d{1,3}(?:\.\d{1,3}){3}(?::\d{1,5})?');

final _hostPort = RegExp(
  r'(?<![\w.-])(?:[A-Za-z0-9][A-Za-z0-9-]{0,62}(?:\.[A-Za-z0-9-]{1,63})+:\d{2,5}'
  r'|[A-Za-z0-9][A-Za-z0-9-]{0,62}:\d{4,5})(?![\w])',
);

final _host = RegExp(
  r'(?<![\w.-])(?:[A-Za-z0-9-]{1,63}\.){1,8}'
  r'(?:com|net|org|io|tv|me|info|local|lan|home|internal|localdomain|'
  r'invalid|test|example|cc|co|us|uk|de|fr|nl|ru|se|no|dk|fi|es|it|pl|br|'
  r'jp|cn|au|ca|eu|xyz|app|dev)(?![\w-])',
  caseSensitive: false,
);

final _absolute = RegExp(
  r'(?<!\S)\S*\\\\[^"<>|?*]*|(?:[A-Za-z]:[\\/]|(?<![\w.\]])/)[^"<>|?*]*',
);

final _relative = RegExp(r'(?<!\S)(?:\.{1,2}[\\/]\S*|[^\s/\\]*[\\/]\S+)');

final _token = RegExp(
  r'(?<![A-Za-z0-9_-])(?=[A-Za-z0-9_-]*\d)(?=[A-Za-z0-9_-]*[A-Za-z])'
  r'[A-Za-z0-9_-]{24,}(?![A-Za-z0-9_-])',
);

final _whitespace = RegExp(r'\s+');

String? redactErrorText(String text) {
  final runes = text.runes.toList();
  final cut = runes.length > _longest;
  var clean = String.fromCharCodes(cut ? runes.take(_longest) : runes)
      .replaceAll(_control, ' ');
  clean = _redactor
      .redact(clean)
      .replaceAll(_address, _marker)
      .replaceAll(_email, _marker)
      .replaceAll(_bracketed, _marker)
      .replaceAll(_ipv6, _marker)
      .replaceAll(_ipv4, _marker)
      .replaceAll(_hostPort, _marker)
      .replaceAll(_host, _marker)
      .replaceAll(_absolute, _marker)
      .replaceAll(_relative, _marker)
      .replaceAll(_token, _marker)
      .replaceAll(_whitespace, ' ')
      .trim();
  if (clean.isEmpty) return null;
  return cut ? '$clean…' : clean;
}
