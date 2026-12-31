import 'dart:io';

import 'package:arr_client/app/platform/launcher_shortcuts.dart';
import 'package:flutter_test/flutter_test.dart';

const _main = 'android/app/src/main';

String _read(String path) => File('$_main/$path').readAsStringSync();

String _withoutComments(String xml) =>
    xml.replaceAll(RegExp('<!--.*?-->', dotAll: true), '');

String _code(String source) => source
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp('//.*'), '')
    .replaceAll(RegExp(r'\s+'), '');

String? _attribute(String element, String name) =>
    RegExp('android:$name="([^"]*)"').firstMatch(element)?.group(1);

class _Shortcut {
  _Shortcut(this.element);

  final String element;

  String get id => _attribute(element, 'shortcutId')!;
  String get icon => _attribute(element, 'icon')!;
  String get shortLabel => _attribute(element, 'shortcutShortLabel')!;
  String get longLabel => _attribute(element, 'shortcutLongLabel')!;
  String get enabled => _attribute(element, 'enabled')!;
  String get action => _attribute(element, 'action')!;
  String get targetPackage => _attribute(element, 'targetPackage')!;
  String get targetClass => _attribute(element, 'targetClass')!;
  String get extraName =>
      RegExp(r'<extra[^>]*android:name="([^"]*)"')
          .firstMatch(element)!
          .group(1)!;
  String get extraValue =>
      RegExp(r'<extra[^>]*android:value="([^"]*)"')
          .firstMatch(element)!
          .group(1)!;
}

List<_Shortcut> _shortcuts() => [
  for (final match in RegExp(
    r'<shortcut\b.*?</shortcut>',
    dotAll: true,
  ).allMatches(_withoutComments(_read('res/xml/shortcuts.xml'))))
    _Shortcut(match.group(0)!),
];

Map<String, String> _strings() => {
  for (final match in RegExp(
    r'<string name="([^"]+)">([^<]*)</string>',
  ).allMatches(_withoutComments(_read('res/values/strings.xml'))))
    match.group(1)!: match.group(2)!,
};

String _referenced(String reference, String kind) {
  expect(reference, startsWith('@$kind/'));
  return reference.substring(kind.length + 2);
}

void main() {
  final manifest = _withoutComments(_read('AndroidManifest.xml'));
  final intents = _code(
    _read('kotlin/io/github/arrclient/app/ShortcutIntents.kt'),
  );
  final rules = _code(_read('kotlin/io/github/arrclient/app/ShortcutRules.kt'));
  final activity = _code(
    _read('kotlin/io/github/arrclient/app/MainActivity.kt'),
  );

  test(
    'the activity that starts from the launcher names the shortcuts file',
    () {
      final launcher = RegExp(
        r'<activity\b.*?</activity>',
        dotAll: true,
      ).firstMatch(manifest)!.group(0)!;

      expect(launcher, contains('android.intent.action.MAIN'));
      expect(
        launcher,
        matches(
          RegExp(
            r'<meta-data\s+android:name="android.app.shortcuts"\s+'
            r'android:resource="@xml/shortcuts"\s*/>',
          ),
        ),
      );
    },
  );

  test('there is one shortcut for each one the app can open, in order', () {
    expect(
      [for (final shortcut in _shortcuts()) shortcut.id],
      [for (final shortcut in LauncherShortcut.values) shortcut.name],
    );
  });

  test('each shortcut opens the main activity with its own name', () {
    final package = RegExp(r'namespace\s*=\s*"([^"]+)"')
        .firstMatch(
          File('android/app/build.gradle.kts').existsSync()
              ? File('android/app/build.gradle.kts').readAsStringSync()
              : File('android/app/build.gradle').readAsStringSync(),
        )!
        .group(1)!;

    for (final shortcut in _shortcuts()) {
      expect(shortcut.enabled, 'true', reason: shortcut.id);
      expect(shortcut.targetPackage, package, reason: shortcut.id);
      expect(
        shortcut.targetClass,
        '$package.MainActivity',
        reason: shortcut.id,
      );
      expect(shortcut.extraValue, shortcut.id, reason: shortcut.id);
      expect(
        shortcut.action,
        'io.github.arrclient.app.SHORTCUT',
        reason: shortcut.id,
      );
      expect(shortcut.extraName, 'shortcut', reason: shortcut.id);
    }
  });

  test('the rules accept only the app action, never from Recents, once', () {
    expect(
      rules,
      'packageio.github.arrclient.appobjectShortcutRules{'
      'constvalCHANNEL="${SystemLauncherShortcuts.channel.name}"'
      'constvalACTION="io.github.arrclient.app.SHORTCUT"'
      'constvalEXTRA="shortcut"'
      'constvalLAUNCHED_FROM_HISTORY=0x00100000'
      'funshortcutOf(action:String?,extra:String?,flags:Int):String?='
      'if(action==ACTION&&(flagsandLAUNCHED_FROM_HISTORY)==0)extraelsenull'
      'funfirstOf(restored:Boolean,action:String?,extra:String?,flags:Int):FirstShortcut='
      'FirstShortcut(if(restored)nullelseshortcutOf(action,extra,flags))}'
      'classFirstShortcut(privatevarpending:String?){'
      'funtake():String?{valshortcut=pending'
      'pending=null'
      'returnshortcut}}',
    );
  });

  test('the shortcut intents use only the rules and answer once', () {
    expect(
      intents,
      'packageio.github.arrclient.app'
      'importandroid.content.Intent'
      'importio.flutter.plugin.common.BinaryMessenger'
      'importio.flutter.plugin.common.MethodChannel'
      'classShortcutIntents(messenger:BinaryMessenger,restored:Boolean,first:Intent?){'
      'privatevalfirstShortcut=ShortcutRules.firstOf('
      'restored,first?.action,first?.getStringExtra(ShortcutRules.EXTRA),first?.flags?:0,)'
      'privatevalchannel=MethodChannel(messenger,ShortcutRules.CHANNEL)'
      'init{channel.setMethodCallHandler{call,result->'
      'if(call.method=="initial"){result.success(firstShortcut.take())}'
      'else{result.notImplemented()}}}'
      'funonNewIntent(intent:Intent){'
      'valshortcut=ShortcutRules.shortcutOf('
      'intent.action,intent.getStringExtra(ShortcutRules.EXTRA),intent.flags,)'
      'if(shortcut!=null)channel.invokeMethod("opened",shortcut)}}',
    );
  });

  test(
    'the activity hands on a new intent and says whether it was restored',
    () {
      expect(
        activity,
        contains(
          'overridefunonCreate(savedInstanceState:Bundle?){'
          'restored=savedInstanceState!=null'
          'lock.secure()'
          'super.onCreate(savedInstanceState)}',
        ),
      );
      expect(
        activity,
        contains(
          'overridefunonNewIntent(intent:Intent){'
          'super.onNewIntent(intent)'
          'setIntent(intent)'
          'shortcuts?.onNewIntent(intent)'
          'widget?.onNewIntent(intent)'
          'incoming?.arrived(intent)}',
        ),
      );
      expect(
        activity,
        contains(
          'shortcuts=ShortcutIntents('
          'flutterEngine.dartExecutor.binaryMessenger,restored,intent,)',
        ),
      );
      expect(RegExp('restored=').allMatches(activity), hasLength(2));
      expect(activity, contains('privatevarrestored=false'));
    },
  );

  test('every label and icon exists, and the labels stay short', () {
    final strings = _strings();
    for (final shortcut in _shortcuts()) {
      final short = strings[_referenced(shortcut.shortLabel, 'string')];
      final long = strings[_referenced(shortcut.longLabel, 'string')];

      expect(short, isNotNull, reason: shortcut.id);
      expect(long, isNotNull, reason: shortcut.id);
      expect(short!.trim(), isNotEmpty, reason: shortcut.id);
      expect(short.length, lessThanOrEqualTo(10), reason: shortcut.id);
      expect(long!.length, lessThanOrEqualTo(25), reason: shortcut.id);
      expect(long.length, greaterThan(short.length), reason: shortcut.id);
      expect(
        File(
          '$_main/res/drawable/${_referenced(shortcut.icon, 'drawable')}.xml',
        ).existsSync(),
        isTrue,
        reason: shortcut.id,
      );
    }
  });

  test('the four plain labels are the ones the story names', () {
    final strings = _strings();
    final shorts = {
      for (final shortcut in _shortcuts())
        shortcut.id: strings[_referenced(shortcut.shortLabel, 'string')],
    };

    expect(shorts, {
      'tonight': 'Tonight',
      'search': 'Search',
      'calendar': 'Calendar',
      'discover': 'Discover',
      'activity': 'Activity',
    });
  });

  test('shortcuts ask for no permission', () {
    final permissions = RegExp(r'<uses-permission\s+android:name="([^"]+)"')
        .allMatches(manifest)
        .map((match) => match.group(1))
        .toSet();

    expect(permissions, {
      'android.permission.INTERNET',
      'android.permission.ACCESS_LOCAL_NETWORK',
      'android.permission.POST_NOTIFICATIONS',
      'android.permission.FOREGROUND_SERVICE',
      'android.permission.FOREGROUND_SERVICE_SHORT_SERVICE',
    });
    expect(
      _withoutComments(_read('res/xml/shortcuts.xml')),
      isNot(contains('permission')),
    );
  });

  test('a commented-out meta-data does not count', () {
    expect(
      _withoutComments(
        '<!-- <meta-data android:name="android.app.shortcuts" /> -->',
      ),
      isEmpty,
    );
  });
}
