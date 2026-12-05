import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _main = 'android/app/src/main';

String _code(String source) => source
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp('//.*'), '')
    .replaceAll(RegExp(r'\s+'), '');

void main() {
  final activity = _code(
    File('$_main/kotlin/io/github/arrclient/app/MainActivity.kt')
        .readAsStringSync(),
  );

  const fromIntent = {
    'the route': 'overridefungetInitialRoute():String?=null',
    'the window mode':
        'overridefungetBackgroundMode():BackgroundMode=BackgroundMode.opaque',
    'whether the engine goes with the activity':
        'overridefunshouldDestroyEngineWithHost():Boolean=true',
  };
  for (final MapEntry(key: what, value: override) in fromIntent.entries) {
    test('$what is not taken from the intent that starts the app', () {
      expect(activity, contains(override));
    });
  }

  test('whether state is restored is not either', () {
    if (!activity.contains('classMainActivity:FlutterActivity()')) return;
    expect(
      activity,
      contains('overridefunshouldRestoreAndSaveState():Boolean=true'),
    );
  });

  test('an override that is commented out does not count', () {
    expect(_code('// override fun getInitialRoute(): String? = null'), isEmpty);
    expect(_code('/* override fun a() = 1 */ x'), 'x');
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
