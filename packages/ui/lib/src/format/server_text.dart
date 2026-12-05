library;

final _breaks = RegExp(r'[\t\n\v\f\r\u0085\u2028\u2029]+');

final _unprintable = RegExp(r'\p{C}', unicode: true);

const _longest = 500;

String? serverText(String? text) {
  final clean = (text ?? '')
      .replaceAll(_breaks, ' ')
      .replaceAll(_unprintable, '\u{fffd}')
      .trim();
  if (clean.isEmpty) return null;
  return clean.runes.length > _longest
      ? '${String.fromCharCodes(clean.runes.take(_longest))}…'
      : clean;
}
