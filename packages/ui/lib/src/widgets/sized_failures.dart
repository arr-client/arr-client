import 'package:core/core.dart';

final _failed = Expando<Set<String>>();

MediaImage? sizedFileOf(ArtworkLoader loader, MediaImage image, double pixels) {
  final sized = image.sizedFor(pixels);
  final path = sized?.instancePath;
  if (path == null || (_failed[loader]?.contains(path) ?? false)) return null;
  return sized;
}

void rememberSizedFailure(ArtworkLoader loader, MediaImage sized) {
  final path = sized.instancePath;
  if (path != null) (_failed[loader] ??= {}).add(path);
}
