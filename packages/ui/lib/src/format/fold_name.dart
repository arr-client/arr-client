import 'server_text.dart';

const _folds = {
  'a': 'àáâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ďđ',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'h': 'ĥħ',
  'i': 'ìíîïĩīĭįı',
  'j': 'ĵ',
  'k': 'ķ',
  'l': 'ĺļľŀł',
  'n': 'ñńņňŉ',
  'o': 'òóôõöøōŏő',
  'r': 'ŕŗř',
  's': 'śŝşš',
  't': 'ţťŧ',
  'u': 'ùúûüũūŭůűų',
  'w': 'ŵ',
  'y': 'ýÿŷ',
  'z': 'źżž',
};

final _combining = RegExp('[\u0300-\u036f]');

final _folded = {
  for (final MapEntry(:key, :value) in _folds.entries)
    for (final letter in value.split('')) letter: key,
};

String foldName(String name) {
  final shown = (serverText(name) ?? '').toLowerCase().replaceAll(
    _combining,
    '',
  );
  return shown.split('').map((letter) => _folded[letter] ?? letter).join();
}
