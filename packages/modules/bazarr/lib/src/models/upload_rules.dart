library;

import 'package:core/core.dart';

const uploadExtensions = [
  '.srt',
  '.sub',
  '.smi',
  '.txt',
  '.ssa',
  '.ass',
  '.mpl',
  '.vtt',
];

const uploadMimeTypes = [
  'application/x-subrip',
  'text/plain',
  'text/vtt',
  'text/x-ssa',
  'application/octet-stream',
  'text/*',
];

const uploadMaxBytes = 10 * 1024 * 1024;

bool isUploadName(String name) {
  final lower = name.toLowerCase();
  return uploadExtensions.any(lower.endsWith);
}

final class UploadLanguage {
  const UploadLanguage({required this.code, required this.name});

  final String code;

  final String name;
}

final _code = RegExp(r'^[A-Za-z]{2,3}([_-][A-Za-z]{2,4})?$');

List<UploadLanguage> readEnabledLanguages(Object? json) {
  final records = switch (json) {
    final List<Object?> list => list,
    _ => throw const FormatException('Not a list of languages'),
  };
  final languages = <UploadLanguage>[];
  for (final record in records) {
    final JsonObject object = switch (record) {
      final JsonObject object => object,
      _ => throw const FormatException('A language is not an object'),
    };
    if (object['enabled'] != true) continue;
    final code = object['code2'];
    final name = object['name'];
    if (code is! String || !_code.hasMatch(code) || name is! String) {
      throw const FormatException('A language has no code or name');
    }
    languages.add(UploadLanguage(code: code, name: name));
  }
  return languages;
}
