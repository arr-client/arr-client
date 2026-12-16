library;

import 'package:core/core.dart';

final _recorded = RegExp(
  r'^(?:/[A-Za-z0-9_-]+)*/images/(series|movies)/MediaCover/(\d{1,9})'
  r'/(poster(?:-250|-500)?\.jpg)(?:\?lastWrite=\d{1,20})?$',
);

MediaImage _poster(String kind, int id, String file) => MediaImage(
  type: MediaImageType.poster,
  instancePath: 'images/$kind/MediaCover/$id/$file',
  refusalIsLocal: true,
);

MediaImage? recordedPoster(
  Object? field, {
  required SubtitleKind kind,
  required int id,
}) {
  final match = field is String ? _recorded.firstMatch(field) : null;
  if (match == null) return null;
  final named = match[1] == 'series' ? SubtitleKind.series : SubtitleKind.movie;
  if (named != kind || int.tryParse(match[2]!) != id) return null;
  return _poster(match[1]!, id, match[3]!);
}

MediaImage? wantedPoster(SubtitleMedia media) => switch (media.kind) {
  SubtitleKind.movie when media.radarrId != null => _poster(
    'movies',
    media.radarrId!,
    'poster-500.jpg',
  ),
  SubtitleKind.episode || SubtitleKind.series when media.seriesId != null =>
    _poster('series', media.seriesId!, 'poster-250.jpg'),
  _ => null,
};
