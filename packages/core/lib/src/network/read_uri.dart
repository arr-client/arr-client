/// Reading a URI out of text from outside the app.
library;

/// The URI [text] names, or null if it cannot be read. For what is typed or
/// comes from a server, a file or another app.
///
/// `Uri.tryParse` is not enough: it still throws for some inputs, such as the
/// host `[v1.é]`, and may return a URI whose `port` throws, such as one too
/// large for an integer. Those errors quote the text. The getters that decode
/// percent escapes, `pathSegments` and `queryParameters`, can still throw.
Uri? tryReadUri(String text) {
  try {
    final url = Uri.parse(text);
    // Read now, as parsing may leave it for later.
    url.port;
    return url;
  } on FormatException {
    return null;
  } on RangeError {
    return null;
  }
}
