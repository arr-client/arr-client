/// The channel that `SetupDocuments.kt` answers: its method names, arguments
/// and answers.
library;

import 'package:arr_client/features/settings/backup/setup_documents.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const documents = SystemSetupDocuments();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  Object? Function(MethodCall call) answer = (_) => null;

  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(
      // By name, as Kotlin does.
      const MethodChannel('io.github.arrclient.app/documents'),
      (call) async {
        calls.add(call);
        return answer(call);
      },
    );
  });

  tearDown(
    () =>
        messenger.setMockMethodCallHandler(SystemSetupDocuments.channel, null),
  );

  test('saving sends the name and the bytes', () async {
    answer = (_) => true;
    final bytes = Uint8List.fromList([1, 2, 3]);

    expect(await documents.save('setup.arrclient.json', bytes), isTrue);

    expect(calls.single.method, 'createDocument');
    expect(calls.single.arguments, {
      'name': 'setup.arrclient.json',
      'bytes': bytes,
    });
  });

  test('saving to no place is not saving', () async {
    answer = (_) => false;

    expect(await documents.save('a', Uint8List(0)), isFalse);
  });

  test('opening asks for one byte more than a file may have', () async {
    answer = (_) => Uint8List.fromList([4, 5]);

    expect(await documents.open(), [4, 5]);

    expect(calls.single.method, 'openDocument');
    expect(calls.single.arguments, {'limit': 1024 * 1024 + 1});
  });

  test('no file chosen is null', () async {
    answer = (_) => null;

    expect(await documents.open(), isNull);
  });

  test('what Android reports as failed is thrown', () async {
    answer = (_) => throw PlatformException(code: 'failed');

    await expectLater(
      documents.save('a', Uint8List(0)),
      throwsA(isA<PlatformException>()),
    );
    await expectLater(documents.open(), throwsA(isA<PlatformException>()));
  });
}
