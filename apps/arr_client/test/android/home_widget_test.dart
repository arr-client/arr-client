import 'dart:io';
import 'dart:math';

import 'package:arr_client/app/platform/home_widget.dart';
import 'package:flutter_test/flutter_test.dart';

const _main = 'android/app/src/main';
const _kotlin = 'kotlin/io/github/arrclient/app';

String _read(String path) => File('$_main/$path').readAsStringSync();

String _withoutComments(String xml) =>
    xml.replaceAll(RegExp('<!--.*?-->', dotAll: true), '');

String _squash(String xml) =>
    _withoutComments(xml).replaceAll(RegExp(r'\s+'), '');

String _code(String source) => source
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp('//.*'), '')
    .replaceAll(RegExp(r'\s+'), '');

String? _attribute(String element, String name) =>
    RegExp('android:$name="([^"]*)"').firstMatch(element)?.group(1);

Map<String, String> _colors(String path) => {
  for (final match in RegExp(
    r'<color name="([^"]+)">#([0-9A-Fa-f]{8})</color>',
  ).allMatches(_withoutComments(_read(path))))
    match.group(1)!: match.group(2)!,
};

Map<String, String> _strings() => {
  for (final match in RegExp(
    r'<string name="([^"]+)">([^<]*)</string>',
  ).allMatches(_withoutComments(_read('res/values/strings.xml'))))
    match.group(1)!: match.group(2)!,
};

String _constant(String source, String name) =>
    RegExp('const val $name = "([^"]*)"').firstMatch(source)!.group(1)!;

double _luminance(String argb) {
  double channel(int from) {
    final value = int.parse(argb.substring(from, from + 2), radix: 16) / 255;
    return value <= 0.03928
        ? value / 12.92
        : pow((value + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(2) + 0.7152 * channel(4) + 0.0722 * channel(6);
}

double _contrast(String a, String b) {
  final high = max(_luminance(a), _luminance(b));
  final low = min(_luminance(a), _luminance(b));
  return (high + 0.05) / (low + 0.05);
}

String _element(String layout, String id) => RegExp(
  r'<[A-Za-z]+\b[^>]*android:id="@\+id/' + id + r'"[^>]*>',
  dotAll: true,
).firstMatch(layout)!.group(0)!;

void main() {
  final manifest = _withoutComments(_read('AndroidManifest.xml'));
  final info = _withoutComments(_read('res/xml/tonight_widget_info.xml'));
  final layout = _withoutComments(_read('res/layout/widget_tonight.xml'));
  final rulesSource = _read('$_kotlin/WidgetRules.kt');
  final rules = _code(rulesSource);
  final store = _code(_read('$_kotlin/WidgetStore.kt'));
  final provider = _code(_read('$_kotlin/TonightWidgetProvider.kt'));
  final intents = _code(_read('$_kotlin/WidgetIntents.kt'));
  final activity = _code(_read('$_kotlin/MainActivity.kt'));

  test('the manifest offers the widget to the picker and keeps it private', () {
    final receiver = RegExp(
      r'<receiver\b.*?</receiver>',
      dotAll: true,
    ).firstMatch(manifest)!.group(0)!;

    expect(_attribute(receiver, 'name'), '.TonightWidgetProvider');
    expect(_attribute(receiver, 'exported'), 'false');
    expect(receiver, contains('android.appwidget.action.APPWIDGET_UPDATE'));
    expect(
      receiver,
      matches(
        RegExp(
          r'<meta-data\s+android:name="android.appwidget.provider"\s+'
          r'android:resource="@xml/tonight_widget_info"\s*/>',
        ),
      ),
    );
  });

  test('the widget is resizable, from 2 by 2, with a preview and a '
      'description', () {
    expect(_attribute(info, 'resizeMode'), 'horizontal|vertical');
    expect(_attribute(info, 'targetCellWidth'), '2');
    expect(_attribute(info, 'targetCellHeight'), '2');
    expect(_attribute(info, 'widgetCategory'), 'home_screen');
    expect(_attribute(info, 'updatePeriodMillis'), '0');
    expect(_attribute(info, 'initialLayout'), '@layout/widget_tonight');
    expect(_attribute(info, 'previewImage'), '@drawable/widget_preview');
    expect(_attribute(info, 'description'), '@string/widget_description');
    expect(File('$_main/res/drawable/widget_preview.xml').existsSync(), isTrue);
    expect(_strings().keys, contains('widget_description'));
    expect(
      int.parse(_attribute(info, 'minResizeWidth')!.replaceAll('dp', '')),
      lessThanOrEqualTo(110),
    );
  });

  test('Kotlin and Dart agree on the channel, the route and the keys', () {
    expect(_constant(rulesSource, 'CHANNEL'), 'io.github.arrclient.app/widget');
    expect(_constant(rulesSource, 'ROUTE_PREFIX'), homeWidgetRoutePrefix);
    expect({
      _constant(rulesSource, 'KEY_TITLE'),
      _constant(rulesSource, 'KEY_STATE'),
      _constant(rulesSource, 'KEY_READY'),
      _constant(rulesSource, 'KEY_ROUTE'),
      _constant(rulesSource, 'KEY_POSTER'),
    }, homeWidgetKeys);
    expect(RegExp('constvalKEY_').allMatches(rules), hasLength(5));
  });

  test('the stored values are those five and nothing else', () {
    final puts = RegExp(
      r'\.put(?:String|Boolean|Int|Long|Float)\(WidgetRules\.(\w+),',
    ).allMatches(store).map((match) => match.group(1)).toList();

    expect(puts, [
      'KEY_TITLE',
      'KEY_STATE',
      'KEY_READY',
      'KEY_ROUTE',
      'KEY_POSTER',
    ]);
    expect(
      RegExp(r'arguments\[(.*?)\]').allMatches(store).map((m) => m.group(1)),
      [
        'WidgetRules.KEY_TITLE',
        'WidgetRules.KEY_STATE',
        'WidgetRules.KEY_ROUTE',
        'WidgetRules.KEY_POSTER',
        'WidgetRules.KEY_READY',
      ],
    );
    expect(
      store,
      contains('preferences.edit().clear().putString(WidgetRules.KEY_TITLE'),
    );
    expect(store, contains('if(title==null||state==null||!WidgetRules.safe'));
  });

  test('every widget file is exactly the one pinned in widget_golden', () {
    final names = Directory('test/android/widget_golden')
        .listSync()
        .whereType<File>()
        .map((file) => file.uri.pathSegments.last)
        .toList();

    expect(names, hasLength(16));
    for (final name in names) {
      final source = name
          .replaceAll(RegExp(r'\.txt$'), '')
          .replaceAll('__', '/');
      final golden = File('test/android/widget_golden/$name')
          .readAsStringSync();
      final actual = _read(source);
      expect(
        source.endsWith('.kt') ? _code(actual) : _squash(actual),
        source.endsWith('.kt') ? _code(golden) : _squash(golden),
        reason: source,
      );
    }
  });

  test('the widget strings and the manifest receiver are those pinned', () {
    expect(
      {
        for (final e in _strings().entries)
          if (e.key.startsWith('widget_')) e.key: e.value,
      },
      {
        'widget_label': 'Tonight',
        'widget_description': "Tonight\\'s pick with its poster",
        'widget_empty': 'Open to see tonight',
        'widget_empty_description': "Open the app to see tonight\\'s pick",
        'widget_else': 'Something else',
        'widget_else_description': 'Something else to watch tonight',
        'widget_open_title': r'Open %1$s',
        'widget_preview_title': "Tonight\\'s pick",
      },
    );
    final receiver = RegExp(
      r'<receiver\b.*?</receiver>',
      dotAll: true,
    ).firstMatch(manifest)!.group(0)!;
    expect(
      _squash(receiver),
      _squash(
        '<receiver android:name=".TonightWidgetProvider" '
        'android:exported="false" android:label="@string/widget_label">'
        '<intent-filter><action '
        'android:name="android.appwidget.action.APPWIDGET_UPDATE" />'
        '</intent-filter><meta-data '
        'android:name="android.appwidget.provider" '
        'android:resource="@xml/tonight_widget_info" /></receiver>',
      ),
    );
  });

  test('every backup and transfer section leaves out the stored values', () {
    final sections = {
      'res/xml/backup_rules.xml': ['full-backup-content'],
      'res/xml/data_extraction_rules.xml': ['cloud-backup', 'device-transfer'],
    };
    for (final MapEntry(key: file, value: names) in sections.entries) {
      final xml = _withoutComments(_read(file));
      for (final name in names) {
        final section = RegExp(
          '<$name>(.*?)</$name>|<$name\\b[^>]*>(.*?)</$name>',
          dotAll: true,
        ).firstMatch(xml)!.group(0)!;
        expect(
          section,
          contains('domain="sharedpref" path="."'),
          reason: '$file $name',
        );
        expect(
          section,
          contains('domain="file" path="."'),
          reason: '$file $name',
        );
      }
    }
  });

  test('the layout uses the colours that the contrast test measures', () {
    String colour(String id, String name) =>
        _attribute(_element(layout, id), name)!;
    String solid(String drawable) =>
        RegExp(r'<solid android:color="@color/(\w+)"')
            .firstMatch(_read('res/drawable/$drawable.xml'))!
            .group(1)!;

    expect(colour('widget_state', 'textColor'), '@color/widget_on_state');
    expect(colour('widget_else', 'textColor'), '@color/widget_on_state');
    expect(colour('widget_title', 'textColor'), '@color/widget_on_scrim');
    expect(
      colour('widget_else', 'background'),
      '@drawable/widget_button_background',
    );
    expect(solid('widget_button_background'), 'widget_button');
    expect(solid('widget_state_ready'), 'widget_ready');
    expect(solid('widget_state_waiting'), 'widget_waiting');
    expect(solid('widget_background'), 'widget_surface');
    expect(
      RegExp(r'android:background="@color/widget_scrim"').allMatches(layout),
      hasLength(1),
    );
    final emptyText = RegExp(
      r'<TextView\b[^>]*android:text="@string/widget_empty"[^>]*>',
      dotAll: true,
    ).firstMatch(layout)!.group(0)!;
    expect(_attribute(emptyText, 'textColor'), '@color/widget_text');
    expect(_attribute(_element(layout, 'widget_pick'), 'visibility'), 'gone');
  });

  test('the widget never reads the network', () {
    for (final file in [
      'WidgetRules.kt',
      'WidgetStore.kt',
      'WidgetIntents.kt',
      'TonightWidgetProvider.kt',
    ]) {
      final source = _code(_read('$_kotlin/$file'));
      for (final word in [
        'java.net',
        'okhttp',
        'HttpURLConnection',
        'URL(',
        'WebView',
        'Socket',
        'INTERNET',
      ]) {
        expect(source, isNot(contains(word)), reason: '$file $word');
      }
    }
  });

  test('a route is accepted only when it is inside the app, from a fresh '
      'launch', () {
    expect(
      rules,
      contains(
        'funrouteOf(action:String?,extra:String?,flags:Int):String?='
        'if(action==ACTION_OPEN&&'
        '(flagsandShortcutRules.LAUNCHED_FROM_HISTORY)==0&&safe(extra))'
        'extraelsenull',
      ),
    );
    expect(
      rules,
      contains(
        'funfirstOf(restored:Boolean,action:String?,extra:String?,flags:Int)'
        ':FirstShortcut=FirstShortcut(if(restored)nullelse'
        'routeOf(action,extra,flags))',
      ),
    );
    expect(
      rules,
      contains(
        'route!=null&&route.length<=LONGEST_ROUTE&&'
        'route.startsWith(ROUTE_PREFIX)&&pathIsPlain(route)',
      ),
    );
    expect(
      rules,
      contains(
        'funshown(title:String?,route:String?):Boolean='
        '!title.isNullOrEmpty()&&safe(route)',
      ),
    );
  });

  test('the platform handler stores, clears and hands out the first route '
      'once', () {
    expect(intents, contains('"initial"->result.success(firstRoute.take())'));
    expect(
      intents,
      contains(
        'if(arguments!=null)WidgetStore(context).save(arguments)'
        'elseWidgetStore(context).clear()',
      ),
    );
    expect(intents, contains('"clear"->{WidgetStore(context).clear()'));
    expect(
      RegExp('TonightWidgetProvider.refresh').allMatches(intents),
      hasLength(2),
    );
    expect(
      intents,
      contains('if(route!=null)channel.invokeMethod("opened",route)'),
    );
  });

  test('the activity hands new intents and the restore flag to the '
      'widget', () {
    expect(activity, contains('widget?.onNewIntent(intent)'));
    expect(
      activity,
      contains(
        'widget=WidgetIntents(applicationContext,'
        'flutterEngine.dartExecutor.binaryMessenger,restored,intent,)',
      ),
    );
  });

  test('with nothing stored the widget shows only the app mark', () {
    expect(
      provider,
      contains(
        'if(WidgetRules.shown(title,route)){showPick(context,views,store,'
        'title!!,route!!)}else{showEmpty(context,views)}',
      ),
    );
    final empty = provider.substring(provider.indexOf('privatefunshowEmpty'));
    expect(empty, isNot(contains('store.')));
    expect(empty, isNot(contains('setTextViewText')));
    expect(empty, isNot(contains('setImageViewBitmap')));
    expect(
      empty,
      contains('views.setViewVisibility(R.id.widget_pick,View.GONE)'),
    );
    final initial = _element(layout, 'widget_pick');
    expect(_attribute(initial, 'visibility'), 'gone');
  });

  test('a tap on the poster opens the title and the button opens the tonight '
      'sheet', () {
    expect(
      provider,
      contains(
        'views.setOnClickPendingIntent(R.id.widget_poster,'
        'open(context,route))',
      ),
    );
    expect(
      provider,
      contains(
        'views.setOnClickPendingIntent(R.id.widget_else,'
        'shortcut(context))',
      ),
    );
    expect(
      provider,
      contains(
        '.setAction(ShortcutRules.ACTION).putExtra'
        '(ShortcutRules.EXTRA,"tonight")',
      ),
    );
    expect(
      provider,
      contains(
        '.setAction(WidgetRules.ACTION_OPEN).putExtra'
        '(WidgetRules.EXTRA_ROUTE,route)',
      ),
    );
    expect(
      RegExp('PendingIntent.FLAG_IMMUTABLE').allMatches(provider),
      hasLength(1),
    );
  });

  test('the poster and the button are named for a screen reader, and the '
      'state is a word with an icon', () {
    final strings = _strings();
    expect(
      provider,
      contains(
        'views.setContentDescription(R.id.widget_poster,'
        'context.getString(R.string.widget_open_title,title))',
      ),
    );
    expect(strings['widget_open_title'], contains(r'%1$s'));
    final button = _element(layout, 'widget_else');
    expect(
      _attribute(button, 'contentDescription'),
      '@string/widget_else_description',
    );
    expect(_attribute(button, 'text'), '@string/widget_else');
    expect(_attribute(button, 'minHeight'), '48dp');
    expect(strings['widget_else'], 'Something else');
    expect(strings['widget_empty'], 'Open to see tonight');
    expect(
      _attribute(_element(layout, 'widget_state_icon'), 'src'),
      '@drawable/ic_widget_ready',
    );
    expect(provider, contains('R.drawable.ic_widget_ready'));
    expect(provider, contains('R.drawable.ic_widget_waiting'));
    expect(provider, contains('R.drawable.widget_state_ready'));
    expect(provider, contains('R.drawable.widget_state_waiting'));
    expect(_attribute(_element(layout, 'widget_title'), 'maxLines'), '2');
    for (final id in ['widget_title', 'widget_state']) {
      expect(_attribute(_element(layout, id), 'textSize'), endsWith('sp'));
    }
  });

  test('light and dark each define every colour, readable on what they sit '
      'on', () {
    final light = _colors('res/values/colors.xml');
    final dark = _colors('res/values-night/colors.xml');

    expect(dark.keys.toSet(), light.keys.toSet());
    for (final (name, colors) in [('light', light), ('dark', dark)]) {
      for (final (text, ground) in [
        ('widget_on_state', 'widget_ready'),
        ('widget_on_state', 'widget_waiting'),
        ('widget_on_state', 'widget_button'),
        ('widget_text', 'widget_surface'),
      ]) {
        expect(
          _contrast(colors[text]!, colors[ground]!),
          greaterThanOrEqualTo(4.5),
          reason: '$name $text on $ground',
        );
      }
      final scrim = colors['widget_scrim']!;
      expect(
        int.parse(scrim.substring(0, 2), radix: 16),
        greaterThanOrEqualTo(0xE0),
      );
      expect(
        _contrast(colors['widget_on_scrim']!, 'FF${scrim.substring(2)}'),
        greaterThanOrEqualTo(7),
        reason: '$name text on the scrim',
      );
    }
    expect(light['widget_surface'], isNot(dark['widget_surface']));
    expect(layout, contains('@color/widget_text'));
    expect(layout, isNot(contains('#')));
  });

  test('labels stay short', () {
    final strings = _strings();
    expect(strings['widget_label']!.length, lessThanOrEqualTo(12));
    expect(strings['widget_else']!.length, lessThanOrEqualTo(16));
    expect(strings['widget_empty']!.length, lessThanOrEqualTo(24));
  });
}
