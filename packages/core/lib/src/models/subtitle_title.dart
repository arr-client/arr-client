import 'media_image.dart';
import 'subtitle_file.dart';
import 'subtitle_language.dart';
import 'subtitle_media.dart';

final class SubtitleTitle {
  const SubtitleTitle({
    required this.media,
    required this.title,
    this.year,
    this.missingCount = 0,
    this.missing = const [],
    this.files = const [],
    this.episodeFileCount,
    this.hasProfile,
    this.profileId,
    this.monitored,
    this.season,
    this.hasVideoFile,
    this.lastAired,
    this.poster,
    this.videoPath,
  });

  final String? videoPath;

  final SubtitleMedia media;

  final String title;

  final int? year;

  final int missingCount;

  final List<SubtitleLanguage> missing;

  final List<SubtitleFile> files;

  final int? episodeFileCount;

  final bool? hasProfile;

  final int? profileId;

  final bool? monitored;

  final int? season;

  final bool? hasVideoFile;

  final String? lastAired;

  final MediaImage? poster;
}
