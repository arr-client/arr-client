import 'dart:typed_data';

import 'subtitle_language.dart';

final class SubtitleUpload {
  const SubtitleUpload({
    required this.filename,
    required this.bytes,
    required this.language,
  });

  final String filename;

  final Uint8List bytes;

  final SubtitleLanguage language;

  @override
  String toString() => 'SubtitleUpload';
}
