import 'language.dart';
import 'quality.dart';
import 'release_flag.dart';

final class MediaFile {
  const MediaFile({
    required this.id,
    required this.path,
    required this.size,
    this.quality,
    this.video,
    this.audio,
    this.languages = const [],
    this.addedAt,
    this.qualityCutoffNotMet = false,
    this.releaseGroup,
    this.relativePath,
    this.customFormats = const [],
    this.customFormatScore,
    this.sceneName,
    this.flags = const {},
    this.videoBitDepth,
    this.dynamicRange,
    this.audioLanguages,
    this.subtitles,
    this.mediaRunTime,
    this.qualityRevision,
    this.audioCodec,
    this.audioChannels,
    this.audioBitRate,
    this.audioSampleRate,
    this.audioBitDepth,
  });

  final int id;

  final String path;

  final int size;

  final Quality? quality;

  final List<Language> languages;

  final String? video;

  final String? audio;

  final DateTime? addedAt;

  final bool qualityCutoffNotMet;

  final String? releaseGroup;

  final String? relativePath;

  final List<String> customFormats;

  final int? customFormatScore;

  final String? sceneName;

  final Set<ReleaseFlag> flags;

  final int? videoBitDepth;

  final String? dynamicRange;

  final String? audioLanguages;

  final String? subtitles;

  final String? mediaRunTime;

  final Map<String, Object?>? qualityRevision;

  final String? audioCodec;

  final double? audioChannels;

  final String? audioBitRate;

  final String? audioSampleRate;

  final String? audioBitDepth;
}

extension BelowCutoff on Iterable<MediaFile> {
  int get belowCutoff => where((file) => file.qualityCutoffNotMet).length;
}
