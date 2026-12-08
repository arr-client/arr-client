import '../../models/library_item.dart';
import '../../models/movie_status.dart';
import '../../preferences/instance_option_id.dart';
import 'library_provider.dart';

sealed class LibraryFact {
  const LibraryFact();

  Comparable<Object> get key;
}

final class TextFact extends LibraryFact {
  const TextFact(this.text);

  final String text;

  @override
  Comparable<Object> get key => text.toLowerCase();
}

final class CountFact extends LibraryFact {
  const CountFact(this.count);

  final int count;

  @override
  Comparable<Object> get key => count;
}

final class DateFact extends LibraryFact {
  const DateFact(this.date);

  final DateTime date;

  @override
  Comparable<Object> get key => date.microsecondsSinceEpoch;
}

final class BytesFact extends LibraryFact {
  const BytesFact(this.bytes);

  final int bytes;

  @override
  Comparable<Object> get key => bytes;
}

final class RatingFact extends LibraryFact {
  const RatingFact(this.value);

  final double value;

  @override
  Comparable<Object> get key => value;
}

final class ProgressFact extends LibraryFact {
  const ProgressFact({required this.files, required this.episodes});

  final int files;

  final int episodes;

  int get percent => episodes <= 0 ? 100 : (files * 100) ~/ episodes;

  @override
  Comparable<Object> get key =>
      (episodes <= 0 ? 100.0 : files * 100 / episodes) + episodes / 1000000;
}

final class StatusFact extends LibraryFact {
  const StatusFact({required this.monitored, required this.continuing});

  final bool monitored;

  final bool continuing;

  @override
  Comparable<Object> get key => (monitored ? 2 : 0) + (continuing ? 1 : 0);
}

final class MovieStatusFact extends LibraryFact {
  const MovieStatusFact({required this.monitored, required this.status});

  final bool monitored;

  final MovieStatus status;

  @override
  Comparable<Object> get key => (monitored ? 10 : 0) + rank;

  int get rank => switch (status) {
    MovieStatus.unknown => 0,
    MovieStatus.deleted => 1,
    MovieStatus.tba => 2,
    MovieStatus.announced => 3,
    MovieStatus.inCinemas => 4,
    MovieStatus.released => 5,
  };
}

final class LibraryNames {
  const LibraryNames({
    this.profiles = const {},
    this.tags = const {},
    this.metadataProfiles = const {},
  });

  final Map<int, String> profiles;

  final Map<int, String> metadataProfiles;

  final Map<int, String> tags;
}

const facetNetwork = 'network';
const facetReleaseGroup = 'releaseGroup';
const facetGenre = 'genre';
const facetSeriesType = 'seriesType';
const facetLanguage = 'language';
const facetStatus = 'status';
const facetMovieStatus = 'movieStatus';
const facetStudio = 'studio';
const facetCertification = 'certification';
const facetCollection = 'collection';
const facetYear = 'year';
const facetRootFolder = 'rootFolder';
const facetSeasonCount = 'seasonCount';
const facetAdded = 'added';
const facetNextAiring = 'nextAiring';
const facetArtistType = 'artistType';
const facetMetadataProfile = 'metadataProfile';

const instanceFacets = {facetMetadataProfile};

String? facetInstance(String field, String value) =>
    instanceFacets.contains(field)
    ? InstanceOptionId.ofFacetValue(value)?.instanceId
    : null;

bool facetValueCovers(String field, String wanted, String value) {
  if (wanted == value) return true;
  if (!instanceFacets.contains(field)) return false;
  final bare = int.tryParse(wanted);
  return bare != null && InstanceOptionId.ofFacetValue(value)?.optionId == bare;
}

const addedBuckets = ['last7', 'last30', 'last365', 'older'];
const nextAiringBuckets = ['next7', 'next30', 'later'];

String? addedBucket(DateTime? when, DateTime now) {
  if (when == null) return null;
  final days = now.difference(when).inDays;
  if (days < 7) return 'last7';
  if (days < 30) return 'last30';
  if (days < 365) return 'last365';
  return 'older';
}

String? nextAiringBucket(DateTime? when, DateTime now) {
  if (when == null) return null;
  final days = when.difference(now).inHours / 24;
  if (days <= 7) return 'next7';
  if (days <= 30) return 'next30';
  return 'later';
}

abstract interface class LibraryOrdering implements LibraryProvider {
  List<String> get sortFields;

  List<String> get quickFilters;

  LibraryFact? fact(String field, LibraryItem item, LibraryNames names);

  bool matches(String filter, LibraryItem item);

  List<String> get facetFields;

  Set<String> facet(String field, LibraryItem item);
}
