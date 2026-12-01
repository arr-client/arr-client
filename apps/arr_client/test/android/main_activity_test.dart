import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _main = 'android/app/src/main';

// No test here starts the activity, so what it must not take from another app is
// checked in its source.
void main() {
  final activity = File('$_main/kotlin/io/github/arrclient/app/MainActivity.kt')
      .readAsStringSync()
      .replaceAll(RegExp('//.*'), '');

  test('no route is taken from the intent that starts the app', () {
    expect(
      activity,
      contains('override fun getInitialRoute(): String? = null'),
    );
  });

  test('no window mode is taken from the intent that starts the app', () {
    expect(
      activity,
      contains(
        'override fun getBackgroundMode(): BackgroundMode = '
        'BackgroundMode.opaque',
      ),
    );
  });

  test('Flutter opens no links from outside', () {
    final manifest = File('$_main/AndroidManifest.xml')
        .readAsStringSync()
        .replaceAll(RegExp('<!--.*?-->', dotAll: true), '');

    expect(
      manifest,
      matches(
        RegExp(
          r'android:name="flutter_deeplinking_enabled"\s+android:value="false"',
        ),
      ),
    );
  });
}
