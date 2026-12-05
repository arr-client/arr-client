import 'package:flutter/widgets.dart';

import '../models/media_image.dart';

abstract interface class ArtworkLoader {
  ImageProvider<Object>? image(MediaImage image);
}
