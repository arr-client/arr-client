library;

import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/platform/file_chooser.dart' show removeCopy;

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
    await removeCopy(file.path);
  }
}
