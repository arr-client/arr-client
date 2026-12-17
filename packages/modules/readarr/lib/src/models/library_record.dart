library;

import 'package:core/core.dart';

import 'json_fields.dart';
import 'media_record.dart';

ItemState authorState(JsonObject record, {required QueueEffect queue}) {
  final statistics = objectIn(record, 'statistics');
  final wanted = optionalNumber(statistics, 'bookCount') ?? 0;
  final present = _booksOnDisk(statistics);
  return ItemState.resolve(
    downloading: queue == QueueEffect.downloading,
    needsAttention: queue == QueueEffect.needsAttention,
    allWantedPresent: wanted > 0 && present >= wanted,
    anyPresent: present > 0,
    monitored: record['monitored'] == true,
    released: wanted > 0,
  );
}

ItemState bookState(
  JsonObject record, {
  required QueueEffect queue,
  required DateTime now,
}) {
  final statistics = objectIn(record, 'statistics');
  final hasFile = (optionalNumber(statistics, 'bookFileCount') ?? 0) > 0;
  final released = optionalTime(record, 'releaseDate');
  return ItemState.resolve(
    downloading: queue == QueueEffect.downloading,
    needsAttention: queue == QueueEffect.needsAttention,
    allWantedPresent: hasFile,
    anyPresent: hasFile,
    monitored: record['monitored'] == true,
    released: bookIsReleased(
      released,
      bookCount: optionalNumber(statistics, 'bookCount') ?? 0,
      now: now,
    ),
  );
}

bool bookIsReleased(
  DateTime? released, {
  required num bookCount,
  required DateTime now,
}) => released == null ? bookCount > 0 : !released.isAfter(now);

String? embeddedAuthorName(JsonObject book) =>
    optionalText(objectIn(book, 'author'), 'authorName');

num _booksOnDisk(JsonObject statistics) =>
    optionalNumber(statistics, 'availableBookCount') ??
    optionalNumber(statistics, 'bookFileCount') ??
    0;

int _count(JsonObject statistics, String field) =>
    optionalNumber(statistics, field)?.toInt() ?? 0;

SeriesStatus _status(Object? wire) => switch (wire) {
  'continuing' => SeriesStatus.continuing,
  'ended' => SeriesStatus.ended,
  _ => SeriesStatus.unknown,
};

List<String> _genres(Object? genres) => [
  if (genres case final List<Object?> values)
    for (final value in values.whereType<String>())
      if (value.trim().isNotEmpty && value.trim() != 'none') value.trim(),
];

String? _editionOverview(JsonObject record) {
  if (record['editions'] case final List<Object?> editions) {
    for (final edition in editions.whereType<JsonObject>()) {
      if (edition['monitored'] == true) {
        return optionalText(edition, 'overview');
      }
    }
  }
  return null;
}

List<Rating> _ratings(JsonObject record) {
  final ratings = objectIn(record, 'ratings');
  return [
    if (optionalNumber(ratings, 'value') case final value? when value > 0)
      Rating(
        source: '',
        value: value.toDouble(),
        votes: optionalNumber(ratings, 'votes')?.toInt(),
      ),
  ];
}

Author readAuthor(JsonObject record, ItemRef ref, ItemState state) {
  final title = requireText(record, 'authorName');
  final statistics = objectIn(record, 'statistics');
  return Author(
    ref: ref,
    title: title,
    sortTitle: optionalText(record, 'sortName') ?? title.toLowerCase(),
    monitored: record['monitored'] == true,
    state: state,
    overview: optionalText(record, 'overview'),
    images: readImages(record['images']),
    qualityProfileId: optionalPositive(record, 'qualityProfileId'),
    metadataProfileId: optionalPositive(record, 'metadataProfileId'),
    monitorNewItems: MonitorNewItems.fromWire(record['monitorNewItems']),
    tagIds: {
      if (record['tags'] case final List<Object?> tags)
        ...tags.whereType<int>(),
    },
    path: optionalText(record, 'path'),
    sizeOnDisk: _sizeOnDisk(record),
    addedAt: optionalTime(record, 'added'),
    bookCount: _count(statistics, 'bookCount'),
    availableBookCount: _booksOnDisk(statistics).toInt(),
    totalBookCount: _count(statistics, 'totalBookCount'),
    status: _status(record['status']),
    genres: _genres(record['genres']),
    ratings: _ratings(record),
    bookFileCount: _count(statistics, 'bookFileCount'),
    nextBook: optionalTime(objectIn(record, 'nextBook'), 'releaseDate'),
    lastBook: optionalTime(objectIn(record, 'lastBook'), 'releaseDate'),
    sortNameLastFirst: optionalText(record, 'sortNameLastFirst'),
    links: readLinks(record['links']),
  );
}

Book readBook(
  JsonObject record, {
  required ItemRef ref,
  required ItemRef author,
  required String? authorName,
  required ItemState state,
  String? authorSortName,
  int? qualityProfileId,
}) {
  final title = requireText(record, 'title');
  return Book(
    ref: ref,
    title: title,
    sortTitle: title.toLowerCase(),
    monitored: record['monitored'] == true,
    state: state,
    year: optionalTime(record, 'releaseDate')?.year,
    overview: optionalText(record, 'overview') ?? _editionOverview(record),
    images: readImages(record['images']),
    sizeOnDisk: _sizeOnDisk(record),
    addedAt: optionalTime(record, 'added'),
    parent: author,
    parentTitle: authorName,
    parentSortTitle: authorSortName,
    qualityProfileId: qualityProfileId,
    releaseDate: optionalTime(record, 'releaseDate'),
    genres: _genres(record['genres']),
    ratings: _ratings(record),
    hasFile: _count(objectIn(record, 'statistics'), 'bookFileCount') > 0,
    bookCount: _count(objectIn(record, 'statistics'), 'bookCount'),
    seriesTitle: optionalText(record, 'seriesTitle'),
    lastSearchTime: optionalTime(record, 'lastSearchTime'),
    pageCount: optionalPositive(record, 'pageCount'),
    disambiguation: optionalText(record, 'disambiguation'),
    links: readLinks(record['links']),
    editions: [
      if (record['editions'] case final List<Object?> editions)
        for (final edition in editions.whereType<JsonObject>())
          readEdition(edition),
    ],
    switchesEditions: record['anyEditionOk'] == true,
  );
}

Edition readEdition(JsonObject record) => Edition(
  id: optionalPositive(record, 'id'),
  foreignId: optionalText(record, 'foreignEditionId'),
  title: optionalText(record, 'title') ?? '',
  monitored: record['monitored'] == true,
  format: optionalText(record, 'format'),
  language: optionalText(record, 'language'),
  publisher: optionalText(record, 'publisher'),
  isbn: optionalText(record, 'isbn13'),
  asin: optionalText(record, 'asin'),
  disambiguation: optionalText(record, 'disambiguation'),
  pageCount: optionalPositive(record, 'pageCount'),
  releaseDate: optionalTime(record, 'releaseDate'),
);

int _sizeOnDisk(JsonObject record) =>
    optionalNumber(objectIn(record, 'statistics'), 'sizeOnDisk')?.toInt() ?? 0;
