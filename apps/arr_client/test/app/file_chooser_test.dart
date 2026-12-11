import 'dart:typed_data';

import 'package:arr_client/app/platform/file_chooser.dart';
import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';

const _endings = ['.srt', '.sub', '.vtt'];

Uint8List _bytes(int length) => Uint8List.fromList(List.filled(length, 65));

const _types = ['application/x-subrip', 'application/octet-stream', 'text/*'];

Future<ChosenFileResult?> _choose({
  required List<String> extensions,
  required int maxBytes,
  required Future<XFile?> Function(List<XTypeGroup>) open,
  Future<void> Function(String path)? discard,
}) => AppFileChooser(
  open: open,
  discard: discard ?? (_) async {},
).choose(extensions: extensions, mimeTypes: _types, maxBytes: maxBytes);

void main() {
  test('asks for the endings without their dot and for text', () async {
    List<XTypeGroup>? asked;

    final chosen = await _choose(
      extensions: _endings,
      maxBytes: 100,
      open: (types) async {
        asked = types;
        return null;
      },
    );

    expect(chosen, isNull);
    final group = asked!.single;
    expect(group.extensions, ['srt', 'sub', 'vtt']);
    expect(group.mimeTypes, _types);
  });

  test('returns the name and the bytes of the chosen file', () async {
    final chosen = await _choose(
      extensions: _endings,
      maxBytes: 100,
      open: (_) async => XFile.fromData(
        _bytes(10),
        name: 'film.nl.srt',
        path: '/cache/film.nl.srt',
      ),
    );

    expect(chosen, isA<ChosenFile>());
    expect(chosen!.name, 'film.nl.srt');
    expect((chosen as ChosenFile).bytes, _bytes(10));
  });

  test('takes a file of exactly the largest size', () async {
    final chosen = await _choose(
      extensions: _endings,
      maxBytes: 10,
      open: (_) async => XFile.fromData(_bytes(10), name: 'a.srt'),
    );

    expect(chosen, isA<ChosenFile>());
  });

  test('does not read a file above the largest size', () async {
    final chosen = await _choose(
      extensions: _endings,
      maxBytes: 10,
      open: (_) async =>
          XFile.fromData(_bytes(11), name: 'a.srt', path: '/cache/a.srt'),
    );

    expect(chosen, isA<FileTooLarge>());
    expect(chosen!.name, 'a.srt');
  });

  test('removes the copy of the file, whatever the answer', () async {
    final removed = <String>[];

    for (final length in [5, 50]) {
      await _choose(
        extensions: _endings,
        maxBytes: 10,
        open: (_) async =>
            XFile.fromData(_bytes(length), name: 'a.srt', path: '/cache/a.srt'),
        discard: (path) async => removed.add(path),
      );
    }

    expect(removed, ['/cache/a.srt', '/cache/a.srt']);
  });

  test('has nothing to remove when nothing was chosen', () async {
    final removed = <String>[];

    await _choose(
      extensions: _endings,
      maxBytes: 10,
      open: (_) async => null,
      discard: (path) async => removed.add(path),
    );

    expect(removed, isEmpty);
  });

  test('says nothing of the file when printed', () {
    expect(
      '${ChosenFile('private.srt', _bytes(3))}',
      isNot(contains('private')),
    );
    expect('${const FileTooLarge('private.srt')}', isNot(contains('private')));
  });
}
