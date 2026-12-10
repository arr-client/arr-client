import 'package:core/core.dart';

const _marker = SecretRedactor.marker;

final _redactor = SecretRedactor();

final _lineBreak = RegExp(r'\r\n?');

final _escapedBreak = RegExp(r'\\[nr]');

final _control = RegExp(
  r'[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f]',
);

final _gap = RegExp(r'[ \t   ]+');

final _blankRun = RegExp(r'\n{3,}');

final _address = RegExp(r'[A-Za-z][A-Za-z0-9+.-]*://\S*');

final _ipv4 = RegExp(
  r'(?<![\d.])\d{1,3}(?:\.\d{1,3}){3}(?::\d{1,5})?(?![\d.])',
);

final _ipv6 = RegExp(r'\[[0-9A-Fa-f:.]*:[0-9A-Fa-f:.]*\](?::\d{1,5})?');

final _host = RegExp(
  r'(?<![\w.-])(?:[A-Za-z0-9-]+\.)+'
  r'(?:com|net|org|io|tv|me|info|local|lan|home|internal|localdomain|'
  r'invalid|test|example|cc|co|us|uk|de|fr|nl|ru|se|no|dk|fi|es|it|pl|br|'
  r'jp|cn|au|ca|eu|xyz|app|dev)(?::\d{1,5})?(?![\w-])',
  caseSensitive: false,
);

final _path = RegExp(r'(?:[A-Za-z]:[\\/]|\\\\|(?<![\w.\]])/)[^"<>|?*\r\n]*');

final _whitespace = RegExp(r'\s+');

String? tidyLogText(String text, {required int cap}) {
  var clean = _head(text, cap * 2)
      .replaceAll(_lineBreak, '\n')
      .replaceAll(_escapedBreak, '\n')
      .replaceAll(_control, ' ');
  clean = _redactor.redact(clean);
  clean = clean
      .replaceAll(_address, _marker)
      .replaceAll(_ipv6, _marker)
      .replaceAll(_ipv4, _marker)
      .replaceAll(_host, _marker)
      .replaceAll(_path, _marker)
      .replaceAll(_gap, ' ')
      .split('\n')
      .map((line) => line.trim())
      .join('\n')
      .replaceAll(_blankRun, '\n\n')
      .trim();
  if (clean.isEmpty) return null;
  final runes = clean.runes;
  return runes.length > cap
      ? '${String.fromCharCodes(runes.take(cap))}…'
      : clean;
}

String _head(String text, int runes) =>
    text.length <= runes ? text : String.fromCharCodes(text.runes.take(runes));

String? tidyLine(String text, {required int cap}) =>
    tidyLogText(text, cap: cap)?.replaceAll(_whitespace, ' ');

String? tidyFact(String text, {required int cap}) {
  final clean = _redactor
      .redact(text.replaceAll(_control, ' '))
      .replaceAll(_whitespace, ' ')
      .trim();
  if (clean.isEmpty) return null;
  final runes = clean.runes;
  return runes.length > cap
      ? '${String.fromCharCodes(runes.take(cap))}…'
      : clean;
}
