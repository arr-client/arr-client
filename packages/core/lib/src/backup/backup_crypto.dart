library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

const exportMemoryKiB = 65536;

const exportIterations = 3;

const maximumMemoryKiB = 131072;

const minimumMemoryKiB = 8;

const maximumIterations = 10;

const saltLength = 16;

const nonceLength = 12;

const _tagLength = 16;

const _associatedData = 'arr-client-setup:1';

Future<Uint8List> seal(
  Uint8List clear, {
  required String passphrase,
  required Uint8List salt,
  required Uint8List nonce,
}) => Isolate.run(() async {
  final box = await DartAesGcm.with256bits().encrypt(
    clear,
    secretKey: await _key(passphrase, salt, exportMemoryKiB, exportIterations),
    nonce: nonce,
    aad: utf8.encode(_associatedData),
  );
  return Uint8List.fromList([...box.cipherText, ...box.mac.bytes]);
});

Future<Uint8List?> open(
  Uint8List sealed, {
  required String passphrase,
  required Uint8List salt,
  required Uint8List nonce,
  required int memoryKiB,
  required int iterations,
}) async {
  if (sealed.length < _tagLength) return null;
  return Isolate.run(() async {
    final end = sealed.length - _tagLength;
    try {
      final clear = await DartAesGcm.with256bits().decrypt(
        SecretBox(
          Uint8List.sublistView(sealed, 0, end),
          nonce: nonce,
          mac: Mac(Uint8List.sublistView(sealed, end)),
        ),
        secretKey: await _key(passphrase, salt, memoryKiB, iterations),
        aad: utf8.encode(_associatedData),
      );
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      return null;
    }
  });
}

Future<SecretKey> _key(
  String passphrase,
  Uint8List salt,
  int memoryKiB,
  int iterations,
) async {
  final state = DartArgon2id(
    memory: memoryKiB,
    iterations: iterations,
    parallelism: 1,
    hashLength: 32,
    maxIsolates: 0,
    blocksPerProcessingChunk: -1,
  ).newState();
  return SecretKey(
    await state.deriveKeyBytes(password: utf8.encode(passphrase), nonce: salt),
  );
}
