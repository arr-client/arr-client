library;

import 'dart:convert';
import 'dart:io';

import 'package:arr_client/app/platform/home_widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../android/kotlin_text.dart';

bool kotlinSafe(String route) {
  if (route.length > 512 || !route.startsWith('/instances/')) return false;
  final end = route.split('').indexWhere((c) => c == '?' || c == '#');
  final path = end < 0 ? route : route.substring(0, end);
  for (final segment in path.split('/')) {
    final decoded = _kotlinDecode(segment);
    if (decoded == null || decoded == '.' || decoded == '..') return false;
  }
  return true;
}

String? _kotlinDecode(String segment) {
  final text = StringBuffer();
  final bytes = <int>[];
  bool flush() {
    if (bytes.isEmpty) return true;
    try {
      text.write(utf8.decode(bytes));
    } on FormatException {
      return false;
    }
    bytes.clear();
    return true;
  }

  int? digit(int at) {
    if (at >= segment.length) return null;
    final code = segment.codeUnitAt(at);
    if (code >= 0x30 && code <= 0x39) return code - 0x30;
    if (code >= 0x61 && code <= 0x66) return code - 0x61 + 10;
    if (code >= 0x41 && code <= 0x46) return code - 0x41 + 10;
    return null;
  }

  var at = 0;
  while (at < segment.length) {
    if (segment.codeUnitAt(at) > 127) return null;
    if (segment[at] == '%') {
      final high = digit(at + 1);
      final low = digit(at + 2);
      if (high == null || low == null) return null;
      bytes.add(high * 16 + low);
      at += 3;
    } else {
      if (!flush()) return null;
      text.write(segment[at]);
      at += 1;
    }
  }
  return flush() ? text.toString() : null;
}

const kotlinDecoding =
    'constvalROUTE_PREFIX="/instances/"constvalLONGEST_ROUTE=512c'
    'onstvalMAX_ASCII=127constvalLONGEST_TITLE=200constvalLONGEST'
    '_STATE=60constvalLONGEST_POSTER=2*1024*1024constvalKEY_TITLE'
    '="title"constvalKEY_STATE="state"constvalKEY_READY="ready"co'
    'nstvalKEY_ROUTE="route"constvalKEY_POSTER="poster"constvalPO'
    'STER_FILE="poster.png"constvalPOSTER_DIRECTORY="widget"const'
    'valPREFERENCES="tonight_widget"funrouteOf(action:String?,ext'
    'ra:String?,flags:Int):String?=if(action==ACTION_OPEN&&(flags'
    'andShortcutRules.LAUNCHED_FROM_HISTORY)==0&&safe(extra))extr'
    'aelsenullfunfirstOf(restored:Boolean,action:String?,extra:St'
    'ring?,flags:Int):FirstShortcut=FirstShortcut(if(restored)nul'
    'lelserouteOf(action,extra,flags))funsafe(route:String?):Bool'
    'ean=route!=null&&route.length<=LONGEST_ROUTE&&route.startsWi'
    'th(ROUTE_PREFIX)&&pathIsPlain(route)funpathIsPlain(route:Str'
    'ing):Boolean{valend=route.indexOfFirst{it==\'?\'||it==\'#\'}'
    'valpath=if(end<0)routeelseroute.substring(0,end)for(segmenti'
    'npath.split(\'/\')){valdecoded=decode(segment)?:returnfalsei'
    'f(decoded=="."||decoded=="..")returnfalse}returntrue}fundeco'
    'de(segment:String):String?{valtext=StringBuilder()valbytes=B'
    'yteArrayOutputStream()varat=0while(at<segment.length){valcha'
    'r=segment[at]if(char.code>MAX_ASCII)returnnullif(char==\'%\''
    '){valhigh=digit(segment.getOrNull(at+1))vallow=digit(segment'
    '.getOrNull(at+2))if(high<0||low<0)returnnullbytes.write(high'
    '*16+low)at+=3}else{if(!flush(bytes,text))returnnulltext.appe'
    'nd(char)at+=1}}returnif(flush(bytes,text))text.toString()els'
    'enull}privatefundigit(char:Char?):Int{if(char==null)return-1'
    'returnwhen(char){in\'0\'..\'9\'->char-\'0\'in\'a\'..\'f\'->c'
    'har-\'a\'+10in\'A\'..\'F\'->char-\'A\'+10else->-1}}privatefu'
    'nflush(bytes:ByteArrayOutputStream,text:StringBuilder):Boole'
    'an{if(bytes.size()==0)returntruevaldecoder=Charsets.UTF_8.ne'
    'wDecoder().onMalformedInput(CodingErrorAction.REPORT).onUnma'
    'ppableCharacter(CodingErrorAction.REPORT)try{text.append(dec'
    'oder.decode(ByteBuffer.wrap(bytes.toByteArray())))}catch(err'
    'or:CharacterCodingException){returnfalse}bytes.reset()return'
    'true}';

void main() {
  test('the Kotlin route check is the one the Dart transcription follows', () {
    final source = File(
      'android/app/src/main/kotlin/io/github/arrclient/app/WidgetRules.kt',
    ).readAsStringSync();
    final code = kotlinCode(source);
    final start = code.indexOf('constvalROUTE_PREFIX');
    final end = code.indexOf('funtext(');

    expect(code.substring(start, end), kotlinDecoding);
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  group('route', () {
    test('an item location inside the app is kept', () {
      expect(
        widgetRouteOf('/instances/abc/item?title=Film'),
        '/instances/abc/item?title=Film',
      );
    });

    test('the shared vectors give the same answer in Dart and in the Kotlin '
        'model', () {
      final lines = File('test/android/widget_route_vectors.txt')
          .readAsLinesSync()
          .where((line) => line.isNotEmpty);
      expect(lines, isNotEmpty);
      for (final line in lines) {
        final [verdict, route] = line.split('\t');
        final accepted = verdict == 'accept';
        expect(widgetRouteOf(route) != null, accepted, reason: line);
        expect(kotlinSafe(route), accepted, reason: line);
      }
    });

    test('a route of 512 characters is kept and one of 513 is dropped', () {
      final prefix = homeWidgetRoutePrefix;
      final kept = prefix + 'a' * (512 - prefix.length);
      final dropped = '${kept}a';
      expect(kept.length, 512);
      expect(widgetRouteOf(kept), kept);
      expect(widgetRouteOf(dropped), isNull);
      expect(kotlinSafe(kept), isTrue);
      expect(kotlinSafe(dropped), isFalse);
    });

    test('anything else is dropped', () {
      for (final route in <Object?>[
        null,
        3,
        '',
        '/home',
        'instances/abc',
        'https://evil.example/instances/a',
        '//evil.example/instances/a',
        '/instances/../settings',
        '/instances/a/./b',
        '/instances/%2e%2e/settings',
        '/instances/a/%zz',
        '/instances/${'a' * 600}',
      ]) {
        expect(widgetRouteOf(route), isNull, reason: '$route');
      }
    });
  });

  group('channel', () {
    final calls = <MethodCall>[];
    late SystemHomeWidget widget;

    setUp(() {
      calls.clear();
      widget = SystemHomeWidget();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, (call) async {
            calls.add(call);
            return call.method == 'initial' ? '/instances/a/item' : null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, null);
      widget.close();
    });

    test('show sends the payload and clear sends nothing with it', () async {
      await widget.show(
        WidgetPick(
          title: 'Film',
          state: 'Downloaded',
          ready: true,
          route: '/instances/a/item',
          poster: Uint8List.fromList([1]),
        ),
      );
      await widget.clear();

      expect(calls.map((call) => call.method), ['update', 'clear']);
      expect((calls.first.arguments as Map).keys.toSet(), homeWidgetKeys);
      expect(calls.last.arguments, isNull);
    });

    test('the first route comes from the platform, once checked', () async {
      expect(await widget.initialRoute(), '/instances/a/item');
    });

    test('a route that is not safe never reaches the app', () async {
      final opened = <String>[];
      final listening = widget.opened.listen(opened.add);
      for (final route in ['/instances/a/item', 'https://x.example/', null]) {
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              SystemHomeWidget.channel.name,
              SystemHomeWidget.channel.codec.encodeMethodCall(
                MethodCall('opened', route),
              ),
              (_) {},
            );
      }
      await Future<void>.delayed(Duration.zero);

      expect(opened, ['/instances/a/item']);
      await listening.cancel();
    });

    test('the channel is the one the Kotlin side listens on', () {
      final rules = File(
        'android/app/src/main/kotlin/io/github/arrclient/app/WidgetRules.kt',
      ).readAsStringSync();
      final name = RegExp('const val CHANNEL = "([^"]*)"')
          .firstMatch(rules)!
          .group(1);

      expect(SystemHomeWidget.channel.name, name);
    });

    test('only the opened call is taken, and a safe route only', () async {
      final opened = <String>[];
      final listening = widget.opened.listen(opened.add);
      for (final method in ['other', 'update', 'opened']) {
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
              SystemHomeWidget.channel.name,
              SystemHomeWidget.channel.codec.encodeMethodCall(
                MethodCall(method, '/instances/a/item'),
              ),
              (_) {},
            );
      }
      await Future<void>.delayed(Duration.zero);

      expect(opened, ['/instances/a/item']);
      await listening.cancel();
    });

    test('a first route that is not safe is dropped', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            SystemHomeWidget.channel,
            (call) async => 'https://evil.example/instances/a',
          );

      expect(await widget.initialRoute(), isNull);
    });

    test('a platform that fails is not an error', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            SystemHomeWidget.channel,
            (call) async => throw PlatformException(code: 'broken'),
          );

      expect(await widget.initialRoute(), isNull);
      await widget.clear();
      await widget.show(
        const WidgetPick(
          title: 'Film',
          state: 'Downloaded',
          ready: true,
          route: '/instances/a/item',
        ),
      );
    });

    test('the system widget is offered and the plain one is not', () {
      expect(widget.offered, isTrue);
      expect(const NoHomeWidget().offered, isFalse);
    });

    test('closing takes the handler away and ends the stream', () async {
      final ended = widget.opened.isEmpty;
      widget.close();
      Uint8List? reply = Uint8List(0);
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            SystemHomeWidget.channel.name,
            SystemHomeWidget.channel.codec.encodeMethodCall(
              const MethodCall('opened', '/instances/a/item'),
            ),
            (data) => reply = data?.buffer.asUint8List(),
          );

      expect(await ended, isTrue);
      expect(reply, isNull);
    });

    test('a platform that is missing is not an error', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemHomeWidget.channel, null);

      await widget.clear();
      expect(await widget.initialRoute(), isNull);
    });
  });
}
