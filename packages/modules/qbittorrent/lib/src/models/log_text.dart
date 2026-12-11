library;

import 'package:core/core.dart';

const _marker = SecretRedactor.marker;

final _doubleQuoted = RegExp(r'"[^"\r\n]*"');

final _singleQuoted = RegExp(r"(?<!\w)'[^'\r\n]*'(?!\w)");

final _lineBreaks = RegExp(r'\s+');

const messageCap = 400;

String tidyLogMessage(String text, {int cap = messageCap}) {
  final room = cap * 4;
  final runes = text.runes;
  final cutEarly = runes.length > room;
  final head = cutEarly ? String.fromCharCodes(runes.take(room)) : text;
  final hidden = head
      .replaceAll(_doubleQuoted, _marker)
      .replaceAll(_singleQuoted, _marker)
      .replaceAll(_lineBreaks, ' ');
  final tidy = redactText(hidden, cap: cap) ?? '';
  return cutEarly && !tidy.endsWith('…') ? '$tidy…' : tidy;
}
