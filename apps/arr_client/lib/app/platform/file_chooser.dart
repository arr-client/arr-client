library;

import 'dart:io';

import 'package:core/core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';

typedef OpenFile = Future<XFile?> Function(List<XTypeGroup> types);

final class AppFileChooser implements FileChooser {
  const AppFileChooser({this.open = _open, this.discard = removeCopy});

  final OpenFile open;

  final Future<void> Function(String path) discard;

  @override
  Future<ChosenFileResult?> choose({
    required List<String> extensions,
    required List<String> mimeTypes,
    required int maxBytes,
  }) async {
    final file = await open([
      XTypeGroup(
        extensions: [for (final ending in extensions) ending.substring(1)],
        mimeTypes: mimeTypes,
      ),
    ]);
    if (file == null) return null;
    try {
      if (await file.length() > maxBytes) return FileTooLarge(file.name);
      return ChosenFile(file.name, await file.readAsBytes());
    } finally {
      await discard(file.path);
    }
  }
}

Future<XFile?> _open(List<XTypeGroup> types) =>
    openFile(acceptedTypeGroups: types);

Future<void> removeCopy(String path) async {
  if (!Platform.isAndroid) return;
  try {
    final cache = (await getTemporaryDirectory()).path;
    if (path.startsWith('$cache/')) await File(path).delete();
  } on FileSystemException catch (_) {}
}
