import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

class ThirdPartyArtworkScope extends InheritedWidget {
  const ThirdPartyArtworkScope({
    required this.allowed,
    required super.child,
    super.key,
  });

  final bool allowed;

  @override
  bool updateShouldNotify(ThirdPartyArtworkScope oldWidget) =>
      allowed != oldWidget.allowed;
}

ImageProvider<Object>? artworkImageOf(
  BuildContext context,
  ArtworkLoader loader,
  MediaImage image,
) {
  context.dependOnInheritedWidgetOfExactType<ThirdPartyArtworkScope>();
  return loader.image(image);
}
