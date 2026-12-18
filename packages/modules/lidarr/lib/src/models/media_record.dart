library;

import 'package:core/core.dart';

import 'json_fields.dart';

final _coverPath = RegExp(
  r'^(?:/[^?#]*)?/MediaCover/(Albums/)?(\d+)/([\w-]+\.\w+)(\?[^#]*)?$',
);

List<MediaImage> readImages(Object? json) => [
  if (json is List<Object?>)
    for (final image in json.whereType<JsonObject>()) ?_image(image),
];

List<MediaImage> embeddedAlbumImages(JsonObject record) =>
    readImages(objectIn(record, 'album')['images']);

List<MediaImage> readArtistImages(Object? json, int artistId) => switch (json) {
  [] => [
    MediaImage(
      type: MediaImageType.poster,
      instancePath: 'api/v1/mediacover/artist/$artistId/poster.jpg',
    ),
  ],
  _ => readImages(json),
};

MediaImage? _image(JsonObject record) {
  final address = optionalText(record, 'url') ?? '';
  final cover = _coverPath.firstMatch(address);
  final instancePath = cover == null
      ? null
      : 'api/v1/mediacover/${cover[1] == null ? 'artist' : 'album'}'
            '/${cover[2]}/${cover[3]}${cover[4] ?? ''}';
  final remoteUrl =
      _webAddress(optionalText(record, 'remoteUrl') ?? '') ??
      _webAddress(address);
  if (instancePath == null && remoteUrl == null) return null;
  return MediaImage(
    type:
        MediaImageType.values.asNameMap()[record['coverType']] ??
        MediaImageType.other,
    instancePath: instancePath,
    remoteUrl: remoteUrl,
  );
}

Uri? _webAddress(String address) {
  final uri = tryReadUri(address);
  return uri != null && (uri.isScheme('http') || uri.isScheme('https'))
      ? uri
      : null;
}

MediaFile readFile(JsonObject record) {
  final media = objectIn(record, 'mediaInfo');
  final codec = optionalText(media, 'audioCodec');
  final channels = switch (optionalNumber(media, 'audioChannels')) {
    final channels? when channels > 0 => channels.toDouble(),
    _ => null,
  };
  final audio = [?codec, if (channels != null) '$channels'].join(' ');
  return MediaFile(
    id: requireInt(record, 'id'),
    path: requireText(record, 'path'),
    size: optionalNumber(record, 'size')?.toInt() ?? 0,
    quality: switch (record['quality']) {
      {'quality': {'id': final int id, 'name': final String name}} => Quality(
        id: id,
        name: name,
      ),
      _ => null,
    },
    qualityRevision: switch (record['quality']) {
      {'revision': final JsonObject revision} => revision,
      _ => null,
    },
    qualityCutoffNotMet: record['qualityCutoffNotMet'] == true,
    addedAt: optionalTime(record, 'dateAdded'),
    releaseGroup: optionalText(record, 'releaseGroup'),
    sceneName: optionalText(record, 'sceneName'),
    audio: audio.isEmpty ? null : audio,
    audioCodec: codec,
    audioChannels: channels,
    audioBitRate: optionalText(media, 'audioBitRate'),
    audioSampleRate: optionalText(media, 'audioSampleRate'),
    audioBitDepth: optionalText(media, 'audioBits'),
  );
}
