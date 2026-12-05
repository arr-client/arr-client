import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'artwork_file_service.dart';
import 'artwork_store.dart';

final class ArtworkImage extends ImageProvider<ArtworkImage> {
  const ArtworkImage({
    required this._owner,
    required this.instanceId,
    required this.key,
    required this._store,
    required this._source,
  });

  final Object _owner;

  final String instanceId;

  final String key;

  final Future<ArtworkStore> Function() _store;
  final ArtworkSource _source;

  @override
  Future<ArtworkImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    ArtworkImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: key._load(decode),
    scale: 1,
    debugLabel: 'artwork',
  );

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      final store = await _store();
      final file = await store.file(key, _source);
      final bytes = await file.readAsBytes();
      try {
        return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
      } catch (_) {
        await store.remove(key);
        rethrow;
      }
    } catch (_) {
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ArtworkImage &&
      identical(other._owner, _owner) &&
      other.instanceId == instanceId &&
      other.key == key;

  @override
  int get hashCode => Object.hash(_owner, instanceId, key);

  @override
  String toString() => 'ArtworkImage($instanceId, $key)';
}
