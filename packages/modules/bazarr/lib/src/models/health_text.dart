import 'package:core/core.dart';

const _longest = 300;

const _marker = SecretRedactor.marker;

final _redactor = SecretRedactor();

final _control = RegExp(r'[\u0000-\u001f\u007f-\u009f  ]+');

final _address = RegExp(r'[A-Za-z][A-Za-z0-9+.-]*://\S*');

final _ipv4 = RegExp(
  r'(?<![\d.])\d{1,3}(?:\.\d{1,3}){3}(?::\d{1,5})?(?![\d.])',
);

final _path = RegExp(r'(?:[A-Za-z]:[\\/]|\\\\|(?<![\w.\]])/)[^"<>|?*]*');

String? tidyHealthText(String text) {
  var clean = text.replaceAll(_control, ' ').trim();
  clean = _redactor.redact(clean);
  clean = clean
      .replaceAll(_address, _marker)
      .replaceAll(_ipv4, _marker)
      .replaceAll(_path, _marker)
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (clean.isEmpty) return null;
  return clean.runes.length > _longest
      ? '${String.fromCharCodes(clean.runes.take(_longest))}…'
      : clean;
}
