library;

import 'dart:io';

import 'package:arr_client/app/platform/incoming_share.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  Object? Function(MethodCall call) answer = (_) => null;

  setUp(() {
    calls = [];
    answer = (_) => null;
    messenger.setMockMethodCallHandler(SystemIncomingShares.channel, (
      call,
    ) async {
      calls.add(call);
      return answer(call);
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemIncomingShares.channel, null);
  });

  Future<void> arrive(String method, Object? arguments) async {
    await messenger.handlePlatformMessage(
      SystemIncomingShares.channel.name,
      SystemIncomingShares.channel.codec.encodeMethodCall(
        MethodCall(method, arguments),
      ),
      (_) {},
    );
  }

  test('the channel is the one the activity speaks on', () {
    expect(
      SystemIncomingShares.channel.name,
      'io.github.arrclient.app/incoming',
    );
  });

  test('what started the app is asked for by name', () async {
    answer = (_) => 'https://www.imdb.com/title/tt0133093/';

    expect(
      await SystemIncomingShares().launchedWith(),
      'https://www.imdb.com/title/tt0133093/',
    );
    expect(calls.single.method, 'launchedWith');
  });

  test('nothing that started the app is null', () async {
    expect(await SystemIncomingShares().launchedWith(), isNull);
  });

  test(
    'a platform that fails to answer is nothing that started the app',
    () async {
      answer = (_) => throw PlatformException(code: 'x');
      expect(await SystemIncomingShares().launchedWith(), isNull);
    },
  );

  test(
    'a platform without the channel is nothing that started the app',
    () async {
      messenger.setMockMethodCallHandler(SystemIncomingShares.channel, null);
      expect(await SystemIncomingShares().launchedWith(), isNull);
    },
  );

  test('a link that arrives is handed on, and only as text', () async {
    final arrived = <String>[];
    SystemIncomingShares().listen(arrived.add);

    await arrive('arrived', 'https://www.imdb.com/title/tt0133093/');
    await arrive('arrived', 7);
    await arrive('arrived', null);
    await arrive('arrived', ['a']);
    await arrive('other', 'Dune');
    await arrive('arrived', 'Dune');

    expect(arrived, ['https://www.imdb.com/title/tt0133093/', 'Dune']);
  });

  test('after closing, a link that arrives is not handed on', () async {
    final arrived = <String>[];
    final shares = SystemIncomingShares()..listen(arrived.add);

    shares.close();
    await arrive('arrived', 'Dune');

    expect(arrived, isEmpty);
  });

  test('the app reads the system only when it is not in the background', () {
    final source = File('lib/app/composition.dart')
        .readAsStringSync()
        .replaceAll(RegExp(r'\s+'), '');
    expect(
      source,
      contains(
        'incoming:inBackground?constNoIncomingShares():SystemIncomingShares(),',
      ),
    );
  });

  test('nothing comes in from the stand-in', () async {
    const shares = NoIncomingShares();
    final arrived = <String>[];

    shares.listen(arrived.add);
    shares.close();

    expect(await shares.launchedWith(), isNull);
    expect(arrived, isEmpty);
  });
}
