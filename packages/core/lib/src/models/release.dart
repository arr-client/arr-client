import 'download_protocol.dart';
import 'json_object.dart';
import 'language.dart';
import 'quality.dart';
import 'release_flag.dart';
import 'release_numbering.dart';

typedef ReleaseKey = ({int indexerId, String guid});

final class Release {
  const Release({
    required this.guid,
    required this.indexerId,
    required this.indexer,
    required this.title,
    required this.protocol,
    required this.size,
    required this.ageHours,
    required this.rawJson,
    this.searchTarget = const {},
    this.downloadAllowed = true,
    this.quality,
    this.seeders,
    this.leechers,
    this.languages = const [],
    this.score = 0,
    this.rejections = const [],
    this.numbering,
    this.flags = const {},
    this.fullSeason = false,
    this.qualityWeight,
  });

  final String guid;

  final int indexerId;

  final String indexer;

  final String title;

  final DownloadProtocol protocol;

  final int size;

  final double ageHours;

  final Quality? quality;

  final List<Language> languages;

  final int score;

  final int? seeders;

  final int? leechers;

  final List<String> rejections;

  final JsonObject rawJson;

  final Map<String, int> searchTarget;

  final bool downloadAllowed;

  final ReleaseNumbering? numbering;

  final Set<ReleaseFlag> flags;

  final bool fullSeason;

  final int? qualityWeight;

  ReleaseKey get key => (indexerId: indexerId, guid: guid);
}
