/// Reading text from outside the app as a URI.
library;

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads what is one', () {
    for (final text in [
      'https://nas.test:7878/radarr',
      'http://[fd00::2]:7878',
      '/moved?x=1',
      '',
    ]) {
      expect(tryReadUri(text), Uri.parse(text), reason: text);
    }
  });

  test('is null for what is none, without throwing', () {
    for (final text in [
      ':',
      'http://nas:port',
      'https://[',
      // `Uri.tryParse` throws a RangeError for these.
      'https://[v1.é]',
      'https://[v1.é]/path',
      '//[vf.é]',
      // It gives a URI for this one, whose port throws.
      'https://nas:99999999999999999999',
      '//nas:99999999999999999999/path',
      // And this one it refuses itself, as it has to be normalised.
      'HTTPS://nas:99999999999999999999',
    ]) {
      expect(tryReadUri(text), isNull, reason: text);
    }
  });
}
