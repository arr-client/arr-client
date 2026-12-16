import 'media_image_type.dart';

final class MediaImage {
  const MediaImage({
    required this.type,
    this.instancePath,
    this.remoteUrl,
    this.refusalIsLocal = false,
  });

  final MediaImageType type;

  final String? instancePath;

  final Uri? remoteUrl;

  final bool refusalIsLocal;

  static final _poster = RegExp(r'^(.*/mediacover/\d+/poster)\.jpg(\?.*)?$');

  MediaImage? sizedFor(double pixels) {
    final match = type == MediaImageType.poster
        ? _poster.firstMatch(instancePath ?? '')
        : null;
    if (match == null || pixels > 640) return null;
    final size = pixels <= 320 ? 250 : 500;
    return MediaImage(
      type: type,
      instancePath: '${match[1]}-$size.jpg${match[2] ?? ''}',
    );
  }
}
