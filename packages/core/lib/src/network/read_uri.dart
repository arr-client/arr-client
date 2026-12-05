library;

Uri? tryReadUri(String text) {
  try {
    final url = Uri.parse(text);
    url.port;
    return url;
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}
