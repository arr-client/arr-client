import 'package:core/core.dart';

const _longest = 300;

const _marker = SecretRedactor.marker;

final _redactor = SecretRedactor();

final _control = RegExp(r'[\u0000-\u001f\u007f-\u009f  ]+');

final _address = RegExp(r'(?<![A-Za-z0-9+.-])[A-Za-z][A-Za-z0-9+.-]*://\S*');

final _email = RegExp(
  r'(?<![A-Za-z0-9._%+-])[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+',
);

final _ipv6 = RegExp(
  r'(?<![\w:])(?=[0-9A-Fa-f:]*::|(?:[0-9A-Fa-f]{1,4}:){7})'
  r'[0-9A-Fa-f:]{2,39}(?![\w:])',
);

final _ipv4 = RegExp(
  r'(?<![\d.])\d{1,3}(?:\.\d{1,3}){3}(?::\d{1,5})?(?!\d|\.\d)',
);

final _version = RegExp(
  r'(?<![A-Za-z])(?:version|v)\s*$',
  caseSensitive: false,
);

final _hostPort = RegExp(
  r'(?<![\w.-])(?:[A-Za-z0-9][A-Za-z0-9-]{0,62}(?:\.[A-Za-z0-9-]{1,63})+:\d{2,5}'
  r'|[A-Za-z0-9][A-Za-z0-9-]{0,62}:\d{4,5})(?![\w])',
);

final _absolute = RegExp(
  r'\S*\\\\[^"<>|?*]*|(?:[A-Za-z]:[\\/]|(?<![\w.\]])/)[^"<>|?*]*',
);

final _relative = RegExp(
  r'(?<!\S)(?:\.{1,2}[\\/]\S*|[^\s/\\]*[\\/][^\s/\\]*[\\/]\S*)',
);

final _onlyDigitsAndSlashes = RegExp(r'^[\d/]+$');

final _token = RegExp(
  r'(?<![A-Za-z0-9_-])(?=[A-Za-z0-9_-]*\d)(?=[A-Za-z0-9_-]*[A-Za-z])'
  r'[A-Za-z0-9_-]{24,}(?![A-Za-z0-9_-])',
);

String _addresses(String text) => text
    .replaceAll(_address, _marker)
    .replaceAll(_email, _marker)
    .replaceAll(_ipv6, _marker)
    .replaceAllMapped(_ipv4, (match) {
      final octets = match[0]!.split(':').first.split('.');
      final before = match.input.substring(0, match.start);
      final isVersion = _version.hasMatch(before);
      final real = octets.every((part) => int.parse(part) <= 255);
      return real && !isVersion ? _marker : match[0]!;
    })
    .replaceAll(_hostPort, _marker);

String _paths(String text) => text
    .replaceAll(_absolute, _marker)
    .replaceAllMapped(
      _relative,
      (match) =>
          _onlyDigitsAndSlashes.hasMatch(match[0]!) ? match[0]! : _marker,
    )
    .replaceAll(_token, _marker);

String? tidyHealthText(String text) {
  final runes = text.runes.toList();
  final cut = runes.length > _longest;
  var clean = String.fromCharCodes(cut ? runes.take(_longest) : runes)
      .replaceAll(_control, ' ')
      .trim();
  clean = _paths(_addresses(_redactor.redact(clean)));
  clean = clean.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) return null;
  return cut ? '$clean…' : clean;
}
