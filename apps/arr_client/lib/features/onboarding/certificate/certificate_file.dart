library;

import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

typedef ChooseCertificateFile = Future<Uint8List?> Function();

final certificateFileProvider = Provider<ChooseCertificateFile>(
  (ref) => _chooseFile,
);

Future<Uint8List?> _chooseFile() async {
  final file = await openFile();
  if (file == null) return null;
  try {
    return await file.readAsBytes();
  } finally {
    await _removeCopy(file.path);
  }
}

Future<void> _removeCopy(String path) async {
  if (!Platform.isAndroid) return;
  try {
    final cache = (await getTemporaryDirectory()).path;
    if (path.startsWith('$cache/')) await File(path).delete();
  } on FileSystemException catch (_) {}
}
