import '../models/discovery_media_type.dart';
import '../models/media_image.dart';
import '../models/media_image_type.dart';

const savedTitleLimit = 20;

final class SavedTitle {
  const SavedTitle({
    required this.serviceId,
    required this.mediaType,
    required this.tmdbId,
    required this.title,
    this.year,
    this.poster,
  });

  final String serviceId;

  final DiscoveryMediaType mediaType;

  final int tmdbId;

  final String title;

  final int? year;

  final String? poster;

  bool sameTitleAs(DiscoveryMediaType type, int id) =>
      mediaType == type && tmdbId == id;

  MediaImage? get image {
    final path = poster;
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('https://')) {
      return MediaImage(
        type: MediaImageType.poster,
        remoteUrl: Uri.tryParse(path),
      );
    }
    return MediaImage(type: MediaImageType.poster, instancePath: path);
  }

  static String? posterOf(MediaImage? image) =>
      image?.instancePath ?? image?.remoteUrl?.toString();

  Map<String, Object?> toJson() => {
    'service': serviceId,
    'type': mediaType.name,
    'tmdb': tmdbId,
    'title': title,
    'year': ?year,
    'poster': ?poster,
  };

  static SavedTitle? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final service = json['service'];
    final type = DiscoveryMediaType.values.asNameMap()[json['type']];
    final id = json['tmdb'];
    final title = json['title'];
    if (service is! String ||
        service.isEmpty ||
        type == null ||
        id is! int ||
        id <= 0 ||
        title is! String ||
        title.trim().isEmpty) {
      return null;
    }
    final year = json['year'];
    final poster = json['poster'];
    return SavedTitle(
      serviceId: service,
      mediaType: type,
      tmdbId: id,
      title: title,
      year: year is int ? year : null,
      poster: poster is String && poster.isNotEmpty ? poster : null,
    );
  }
}

List<SavedTitle> savedWith(List<SavedTitle> saved, SavedTitle title) => [
  title,
  for (final other in saved)
    if (!other.sameTitleAs(title.mediaType, title.tmdbId)) other,
].take(savedTitleLimit).toList();

List<SavedTitle> savedWithout(
  List<SavedTitle> saved,
  DiscoveryMediaType type,
  int tmdbId,
) => [
  for (final other in saved)
    if (!other.sameTitleAs(type, tmdbId)) other,
];

bool isSaved(List<SavedTitle> saved, DiscoveryMediaType type, int tmdbId) =>
    saved.any((other) => other.sameTitleAs(type, tmdbId));

abstract interface class SavedTitlesScope {
  Future<List<SavedTitle>> read();

  Future<List<SavedTitle>> add(SavedTitle title);

  Future<List<SavedTitle>> remove(DiscoveryMediaType type, int tmdbId);

  Stream<List<SavedTitle>> changes();
}
