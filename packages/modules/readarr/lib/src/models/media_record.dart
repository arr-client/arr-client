library;

import 'package:core/core.dart';

import 'json_fields.dart';

final _coverPath = RegExp(
  r'^(?:/[^?#]*)?/MediaCover/(Books/)?(\d+)/([\w-]+\.\w+)(\?[^#]*)?$',
);

List<MediaImage> readImages(Object? json) => [
  if (json is List<Object?>)
    for (final image in json.whereType<JsonObject>()) ?_image(image),
];

MediaImage? _image(JsonObject record) {
  final address = optionalText(record, 'url') ?? '';
  final cover = _coverPath.firstMatch(address);
  final instancePath = cover == null
      ? null
      : 'api/v1/mediacover/${cover[1] == null ? 'author' : 'book'}'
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

List<MediaImage> embeddedBookImages(JsonObject record) =>
    readImages(objectIn(record, 'book')['images']);

List<ArtistLink> readLinks(Object? json) => [
  if (json is List<Object?>)
    for (final link in json.whereType<JsonObject>())
      if (optionalText(link, 'name') case final name?)
        if (_webAddress(optionalText(link, 'url') ?? '') case final url?)
          ArtistLink(name: name, url: url),
];

MediaFile readFile(JsonObject record) {
  final media = objectIn(record, 'mediaInfo');
  final audio = [
    ?optionalText(media, 'audioCodec'),
    if (optionalNumber(media, 'audioChannels') case final channels?
        when channels > 0)
      '${channels.toDouble()}',
  ].join(' ');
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
    audio: audio.isEmpty ? null : audio,
    audioCodec: optionalText(media, 'audioCodec'),
    audioChannels: switch (optionalNumber(media, 'audioChannels')) {
      final channels? when channels > 0 => channels.toDouble(),
      _ => null,
    },
    audioBitRate: optionalText(media, 'audioBitRate'),
    audioSampleRate: optionalText(media, 'audioSampleRate'),
    audioBitDepth: optionalText(media, 'audioBits'),
    addedAt: optionalTime(record, 'dateAdded'),
    qualityCutoffNotMet: record['qualityCutoffNotMet'] == true,
  );
}
