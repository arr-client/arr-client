String kotlinCode(String source) {
  final out = StringBuffer();
  var at = 0;
  while (at < source.length) {
    final char = source[at];
    final next = at + 1 < source.length ? source[at + 1] : '';
    if (char == '/' && next == '/') {
      while (at < source.length && source[at] != '\n') {
        at++;
      }
    } else if (char == '/' && next == '*') {
      final end = source.indexOf('*/', at + 2);
      at = end < 0 ? source.length : end + 2;
    } else if (char == '"' || char == "'") {
      var end = at + 1;
      while (end < source.length && source[end] != char) {
        end += source[end] == r'\' ? 2 : 1;
      }
      out.write(source.substring(at, end + 1));
      at = end + 1;
    } else {
      if (char.trim().isNotEmpty) out.write(char);
      at++;
    }
  }
  return out.toString();
}

String xmlText(String source) {
  final text = source.replaceAll(RegExp('<!--.*?-->', dotAll: true), '');
  final out = StringBuffer();
  var quote = '';
  for (final char in text.split('')) {
    if (quote.isNotEmpty) {
      out.write(char);
      if (char == quote) quote = '';
    } else if (char == '"') {
      quote = char;
      out.write(char);
    } else if (char.trim().isNotEmpty) {
      out.write(char);
    }
  }
  return out.toString();
}
