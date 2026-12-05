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
      'https://[v1.é]',
      'https://[v1.é]/path',
      '//[vf.é]',
      'https://nas:99999999999999999999',
      '//nas:99999999999999999999/path',
      'HTTPS://nas:99999999999999999999',
    ]) {
      expect(tryReadUri(text), isNull, reason: text);
    }
  });
}
