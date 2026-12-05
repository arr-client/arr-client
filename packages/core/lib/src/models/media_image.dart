import 'media_image_type.dart';

/// Artwork, on the instance or on a public host.
final class MediaImage {
  /// Creates a [MediaImage].
  const MediaImage({required this.type, this.instancePath, this.remoteUrl});

  /// What it shows.
  final MediaImageType type;

  /// Relative to the instance's address, possibly with a query.
  final String? instancePath;

  /// Loaded without credentials.
  final Uri? remoteUrl;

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
