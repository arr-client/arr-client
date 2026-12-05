final class QueueDetails {
  const QueueDetails({
    this.seriesTitle,
    this.indexer,
    this.added,
    this.estimatedCompletion,
    this.languages = const [],
    this.customFormatScore,
    this.outputPath,
  });

  final String? seriesTitle;

  final String? indexer;

  final DateTime? added;

  final DateTime? estimatedCompletion;

  final List<String> languages;

  final int? customFormatScore;

  final String? outputPath;
}
