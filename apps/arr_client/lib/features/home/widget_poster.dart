library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

const widgetPosterWidth = 300;

const _patience = Duration(seconds: 8);

Future<Uint8List?> widgetPosterBytes(ImageProvider<Object>? source) async {
  if (source == null) return null;
  final stream = ResizeImage(
    source,
    width: widgetPosterWidth,
    policy: ResizeImagePolicy.fit,
  ).resolve(ImageConfiguration.empty);
  final done = Completer<ui.Image?>();
  final listener = ImageStreamListener(
    (info, _) {
      if (!done.isCompleted) done.complete(info.image.clone());
    },
    onError: (_, _) {
      if (!done.isCompleted) done.complete(null);
    },
  );
  stream.addListener(listener);
  try {
    final image = await done.future.timeout(_patience, onTimeout: () => null);
    if (image == null) return null;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    stream.removeListener(listener);
  }
}
