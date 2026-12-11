import 'dart:typed_data';

sealed class ChosenFileResult {
  const ChosenFileResult(this.name);

  final String name;
}

final class ChosenFile extends ChosenFileResult {
  const ChosenFile(super.name, this.bytes);

  final Uint8List bytes;

  @override
  String toString() => 'ChosenFile';
}

final class FileTooLarge extends ChosenFileResult {
  const FileTooLarge(super.name);

  @override
  String toString() => 'FileTooLarge';
}

abstract interface class FileChooser {
  Future<ChosenFileResult?> choose({
    required List<String> extensions,
    required List<String> mimeTypes,
    required int maxBytes,
  });
}
