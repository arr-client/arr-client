library;

import 'package:core/core.dart';

const _marker = SecretRedactor.marker;

const messageCap = 400;

final _whitespace = RegExp(r'\s+');

const _space = 0x20;

const _doubleQuote = 0x22;

const _singleQuote = 0x27;

const _labels = [
  'torrent file:',
  'existing torrent:',
  'torrent name:',
  'torrent:',
  'source:',
  'file:',
  'name:',
  'username:',
  'user:',
  'hash:',
  'url:',
  'uri:',
  'path:',
  'save path:',
  'folder:',
  'directory:',
  'tracker:',
  'category:',
  'tags:',
  'at:',
];

const _punctuation = {0x2e, 0x2c, 0x3b, 0x3a, 0x29, 0x5d, 0x21, 0x3f};

bool _isQuote(int unit) => unit == _doubleQuote || unit == _singleQuote;

bool _isWord(int unit) =>
    (unit >= 0x30 && unit <= 0x39) ||
    (unit >= 0x41 && unit <= 0x5a) ||
    (unit >= 0x61 && unit <= 0x7a) ||
    unit == 0x5f ||
    unit > 0x7f;

bool _isCapital(int unit) => unit >= 0x41 && unit <= 0x5a;

int _labelAt(String line, int at) {
  if (at > 0 && _isWord(line.codeUnitAt(at - 1))) return 0;
  for (final label in _labels) {
    if (at + label.length > line.length) continue;
    var matches = true;
    for (var k = 0; k < label.length; k++) {
      final unit = line.codeUnitAt(at + k);
      final lower = unit >= 0x41 && unit <= 0x5a ? unit + 0x20 : unit;
      if (lower != label.codeUnitAt(k)) {
        matches = false;
        break;
      }
    }
    if (matches) return label.length;
  }
  return 0;
}

bool _opens(String line, int at) =>
    line.codeUnitAt(at) == _doubleQuote ||
    at == 0 ||
    !_isWord(line.codeUnitAt(at - 1));

bool _closes(String line, int at) {
  final next = at + 1;
  if (next >= line.length) return true;
  final unit = line.codeUnitAt(next);
  if (unit == _space) {
    return next + 1 >= line.length || _isCapital(line.codeUnitAt(next + 1));
  }
  if (_punctuation.contains(unit)) {
    return next + 1 >= line.length || line.codeUnitAt(next + 1) == _space;
  }
  return false;
}

int _spanEnd(String line, int open) {
  final quote = line.codeUnitAt(open);
  var last = -1;
  for (var at = open + 1; at < line.length; at++) {
    if (line.codeUnitAt(at) == quote && _closes(line, at)) last = at;
  }
  return last < 0 ? line.length : last + 1;
}

String _hide(String line) {
  final out = StringBuffer();
  var copied = 0;
  var at = 0;
  while (at < line.length) {
    final label = _labelAt(line, at);
    if (label > 0) {
      var start = at + label;
      while (start < line.length && line.codeUnitAt(start) == _space) {
        start++;
      }
      out
        ..write(line.substring(copied, at + label))
        ..write(' ')
        ..write(_marker);
      copied = at = start < line.length && _isQuote(line.codeUnitAt(start))
          ? _spanEnd(line, start)
          : line.length;
      continue;
    }
    if (_isQuote(line.codeUnitAt(at)) && _opens(line, at)) {
      out
        ..write(line.substring(copied, at))
        ..write(_marker);
      copied = at = _spanEnd(line, at);
      continue;
    }
    at++;
  }
  out.write(line.substring(copied));
  return out.toString();
}

String tidyLogMessage(String text, {int cap = messageCap}) {
  final room = cap * 4;
  final runes = text.runes;
  final cutEarly = runes.length > room;
  final head = cutEarly ? String.fromCharCodes(runes.take(room)) : text;
  final line = head.replaceAll(_whitespace, ' ').trim();
  final tidy = redactText(_hide(line), cap: cap) ?? '';
  return cutEarly && !tidy.endsWith('…') ? '$tidy…' : tidy;
}
