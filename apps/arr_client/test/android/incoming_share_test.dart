import 'dart:io';

import 'package:arr_client/app/platform/incoming_share.dart';
import 'package:flutter_test/flutter_test.dart';

const _main = 'android/app/src/main';

String _code(String source) => source
    .replaceAll(RegExp(r'/\*.*?\*/', dotAll: true), '')
    .replaceAll(RegExp('//.*'), '')
    .replaceAll(RegExp(r'\s+'), '');

List<String> _filters(String manifest) => [
  for (final match in RegExp(
    r'<intent-filter>(.*?)</intent-filter>',
    dotAll: true,
  ).allMatches(manifest.replaceAll(RegExp('<!--.*?-->', dotAll: true), '')))
    match[1]!,
];

Set<String> _values(String filter, String tag, String attribute) => {
  for (final match in RegExp(
    '<$tag\\s+android:$attribute="([^"]*)"\\s*/>',
  ).allMatches(filter))
    match[1]!,
};

Set<String> _data(String filter, String attribute) =>
    _values(filter, 'data', attribute);

void main() {
  final manifest = File('$_main/AndroidManifest.xml').readAsStringSync();
  final filters = _filters(manifest);
  final views = [
    for (final filter in filters)
      if (filter.contains('android.intent.action.VIEW')) filter,
  ];
  final sends = [
    for (final filter in filters)
      if (filter.contains('android.intent.action.SEND')) filter,
  ];

  test('the app is a place to send plain text to, and only plain text', () {
    expect(sends, hasLength(1));
    final send = sends.single;
    expect(_values(send, 'action', 'name'), {'android.intent.action.SEND'});
    expect(_values(send, 'category', 'name'), {
      'android.intent.category.DEFAULT',
    });
    expect(_data(send, 'mimeType'), {'text/plain'});
    expect(_data(send, 'scheme'), isEmpty);
    expect(_data(send, 'host'), isEmpty);
  });

  test('the app opens links of three sites, over https, as a choice', () {
    expect(views, hasLength(3));
    for (final view in views) {
      expect(_values(view, 'action', 'name'), {'android.intent.action.VIEW'});
      expect(_values(view, 'category', 'name'), {
        'android.intent.category.DEFAULT',
        'android.intent.category.BROWSABLE',
      });
      expect(_data(view, 'scheme'), {'https'});
      expect(_data(view, 'mimeType'), isEmpty);
      expect(_data(view, 'port'), isEmpty);
      expect(view, isNot(contains('autoVerify')));
      expect(view, isNot(contains('pathPattern')));
      expect(view, isNot(contains('pathAdvancedPattern')));
      expect(view, isNot(contains('pathSuffix')));
      expect(view, isNot(contains('android:path=')));
    }
    expect(manifest, isNot(contains('autoVerify')));
  });

  test('the hosts and the paths are those of the title pages', () {
    final hosts = [for (final view in views) _data(view, 'host')];
    expect(hosts, [
      {'imdb.com', 'www.imdb.com', 'm.imdb.com'},
      {'themoviedb.org', 'www.themoviedb.org'},
      {'thetvdb.com', 'www.thetvdb.com'},
    ]);
    final paths = [for (final view in views) _data(view, 'pathPrefix')];
    expect(paths, [
      {'/title/tt'},
      {
        for (final root in ['/movie/', '/tv/'])
          for (var digit = 1; digit <= 9; digit++) '$root$digit',
      },
      {'/series/', '/movies/', '/dataset/series/'},
    ]);
  });

  test('no other filter takes a link, a file or a scheme', () {
    for (final filter in filters) {
      if (views.contains(filter) || sends.contains(filter)) continue;
      if (_values(
        filter,
        'action',
        'name',
      ).contains('android.appwidget.action.APPWIDGET_UPDATE')) {
        continue;
      }
      expect(_values(filter, 'action', 'name'), {'android.intent.action.MAIN'});
      expect(filter, isNot(contains('<data')));
    }
    expect(filters, hasLength(6));
    expect(manifest, isNot(contains('android:scheme="http"')));
    expect(manifest, isNot(contains('android.intent.action.SEND_MULTIPLE')));
    expect(manifest, isNot(contains('android.intent.action.SENDTO')));
  });

  test('the filter reader sees a commented filter as nothing', () {
    expect(
      _filters(
        '<!-- <intent-filter><action android:name="a"/></intent-filter> -->',
      ),
      isEmpty,
    );
    expect(_filters('<intent-filter> x </intent-filter>'), [' x ']);
  });

  group('the code that reads the intent', () {
    final share = File('$_main/kotlin/io/github/arrclient/app/IncomingShare.kt')
        .readAsStringSync();
    final code = _code(share);
    final activity = _code(
      File('$_main/kotlin/io/github/arrclient/app/MainActivity.kt')
          .readAsStringSync(),
    );

    test('takes plain text of a send and an https link of a view only', () {
      expect(
        code,
        contains(
          'Intent.ACTION_SEND->if(intent.type=="text/plain"){'
          'intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()}'
          'else{null}',
        ),
      );
      expect(
        code,
        contains(
          'Intent.ACTION_VIEW->if(intent.scheme=="https")intent.dataStringelsenull',
        ),
      );
      expect(code, contains('else->null'));
    });

    test('does not read an intent the app was brought back from', () {
      expect(
        code,
        contains(
          'valfromHistory=intent.flagsandShortcutRules.LAUNCHED_FROM_HISTORY'
          'if(fromHistory!=0)returnnull',
        ),
      );
    });

    test('hands over nothing blank and nothing past the limit of Dart', () {
      expect(code, contains('if(text.isNullOrBlank())returnnull'));
      expect(code, contains('if(text.length>LIMIT)text.substring(0,LIMIT)'));
      expect(code, contains('constvalLIMIT=4096'));
    });

    test('hands over the launch intent once, and not when restored', () {
      expect(
        code,
        contains(
          'classIncomingShare(messenger:BinaryMessenger,launch:Intent?,restored:Boolean)',
        ),
      );
      expect(
        code,
        contains(
          'privatevarwaiting:String?=if(restored)nullelsetextOf(launch)',
        ),
      );
      expect(code, contains('valtext=waitingwaiting=nullresult.success(text)'));
      expect(code, contains('call.method=="launchedWith"'));
      expect(
        activity,
        contains(
          'incoming=IncomingShare(flutterEngine.dartExecutor.binaryMessenger,intent,restored)',
        ),
      );
      expect(activity, contains('restored=savedInstanceState!=null'));
      expect(activity, isNot(contains('freshStart')));
    });

    test('hands over a link that arrives to the running app', () {
      expect(
        activity,
        contains(
          'overridefunonNewIntent(intent:Intent){super.onNewIntent(intent)'
          'setIntent(intent)shortcuts?.onNewIntent(intent)'
          'widget?.onNewIntent(intent)incoming?.arrived(intent)}',
        ),
      );
      expect(RegExp('funonNewIntent').allMatches(activity), hasLength(1));
      expect(
        code,
        contains('textOf(intent)?.let{channel.invokeMethod("arrived",it)}'),
      );
    });

    test('speaks on the channel Dart listens on', () {
      expect(
        share,
        contains('CHANNEL = "${SystemIncomingShares.channel.name}"'),
      );
    });
  });
}
