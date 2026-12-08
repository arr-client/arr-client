import 'album_edition.dart';
import 'alternate_title.dart';
import 'artist_link.dart';
import 'calendar_marker.dart';
import 'edition.dart';
import 'item_ref.dart';
import 'item_state.dart';
import 'media_file.dart';
import 'media_image.dart';
import 'minimum_availability.dart';
import 'monitor_new_items.dart';
import 'movie_ids.dart';
import 'movie_status.dart';
import 'rating.dart';
import 'season.dart';
import 'series_ids.dart';
import 'series_status.dart';
import 'series_type.dart';

part 'album.dart';
part 'artist.dart';
part 'author.dart';
part 'book.dart';
part 'episode.dart';
part 'movie.dart';
part 'series.dart';
part 'track.dart';

sealed class LibraryItem {
  const LibraryItem({
    required this.ref,
    required this.title,
    required this.sortTitle,
    required this.monitored,
    required this.state,
    this.year,
    this.overview,
    this.images = const [],
    this.qualityProfileId,
    this.tagIds = const {},
    this.path,
    this.sizeOnDisk = 0,
    this.addedAt,
    this.parent,
    this.parentTitle,
  });

  final ItemRef ref;

  final String title;

  final String sortTitle;

  final int? year;

  final String? overview;

  final List<MediaImage> images;

  final bool monitored;

  final ItemState state;

  final int? qualityProfileId;

  final Set<int> tagIds;

  final String? path;

  final int sizeOnDisk;

  final DateTime? addedAt;

  final ItemRef? parent;

  final String? parentTitle;

  List<String> get searchTitles => [title];

  List<String> get searchIds => const [];

  String? get rootFolder {
    final value = path;
    if (value == null) return null;
    final trimmed = value.endsWith('/') || value.endsWith(r'\')
        ? value.substring(0, value.length - 1)
        : value;
    final cut = trimmed.lastIndexOf(RegExp(r'[/\\]'));
    if (cut < 0) return null;
    return cut == 0 ? trimmed.substring(0, 1) : trimmed.substring(0, cut);
  }
}
