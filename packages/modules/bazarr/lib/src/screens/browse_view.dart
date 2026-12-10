library;

import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart' show ViewState, foldName;

import 'list_controllers.dart';

enum Coverage { complete, missing, noProfile, noFiles }

enum BrowseSort { name, missing, aired }

const browseViewDocument = 'bazarr.browse.view';

const browseTitlesDocument = 'bazarr.browse.titles';

Coverage coverageOf(SubtitleTitle title) {
  if (title.hasProfile == false) return Coverage.noProfile;
  if (title.missingCount > 0) return Coverage.missing;
  return title.episodeFileCount == 0 ? Coverage.noFiles : Coverage.complete;
}

int _idOf(SubtitleTitle title) =>
    title.media.radarrId ?? title.media.seriesId ?? 0;

List<SubtitleTitle> arrangeTitles(
  List<SubtitleTitle> titles, {
  required BrowseSort sort,
  required Coverage? coverage,
  required String name,
}) {
  final wanted = foldName(name);
  final kept = [
    for (final title in titles)
      if ((coverage == null || coverageOf(title) == coverage) &&
          (wanted.isEmpty || foldName(title.title).contains(wanted)))
        title,
  ];
  int byName(SubtitleTitle a, SubtitleTitle b) {
    final order = a.title.toLowerCase().compareTo(b.title.toLowerCase());
    return order != 0 ? order : _idOf(a).compareTo(_idOf(b));
  }

  int byMissing(SubtitleTitle a, SubtitleTitle b) {
    final order = b.missingCount.compareTo(a.missingCount);
    return order != 0 ? order : byName(a, b);
  }

  int byAired(SubtitleTitle a, SubtitleTitle b) {
    final left = a.lastAired;
    final right = b.lastAired;
    if (left == right) return byName(a, b);
    if (left == null) return 1;
    if (right == null) return -1;
    return right.compareTo(left);
  }

  return kept..sort(switch (sort) {
    BrowseSort.name => byName,
    BrowseSort.missing => byMissing,
    BrowseSort.aired => byAired,
  });
}

@immutable
final class BrowseView {
  const BrowseView({this.sort = BrowseSort.name, this.coverage});

  final BrowseSort sort;

  final Coverage? coverage;

  @override
  bool operator ==(Object other) =>
      other is BrowseView && other.sort == sort && other.coverage == coverage;

  @override
  int get hashCode => Object.hash(sort, coverage);
}

final browseViewProvider = NotifierProvider.autoDispose
    .family<BrowseViewController, BrowseView, ListKey>(
      BrowseViewController.new,
    );

final class BrowseViewController extends Notifier<BrowseView> {
  BrowseViewController(this.key);

  final ListKey key;

  var _changed = false;

  String get _document => '$browseViewDocument.${key.type.name}';

  @override
  BrowseView build() {
    unawaited(_load());
    return const BrowseView();
  }

  Future<void> _load() async {
    final Cached<String>? saved;
    try {
      saved = await key.source.cache.readDocument(_document);
    } on Object {
      return;
    }
    if (!ref.mounted || _changed || saved == null) return;
    try {
      final decoded = jsonDecode(saved.value);
      if (decoded is! Map<String, Object?>) return;
      state = BrowseView(
        sort: BrowseSort.values.asNameMap()[decoded['sort']] ?? BrowseSort.name,
        coverage: Coverage.values.asNameMap()[decoded['coverage']],
      );
    } on FormatException {
      return;
    }
  }

  void sortBy(BrowseSort sort) =>
      _set(BrowseView(sort: sort, coverage: state.coverage));

  void show(Coverage? only) =>
      _set(BrowseView(sort: state.sort, coverage: only));

  void _set(BrowseView next) {
    _changed = true;
    state = next;
    unawaited(
      key.source.cache
          .writeDocument(
            _document,
            jsonEncode({
              'sort': next.sort.name,
              'coverage': next.coverage?.name,
            }),
          )
          .onError<Object>((error, stackTrace) {}),
    );
  }
}

String encodeTitles(Pages<SubtitleTitle> pages) => jsonEncode({
  'pages': pages.pages,
  'total': pages.total,
  'titles': [
    for (final title in pages.items)
      {
        'id': _idOf(title),
        'title': title.title,
        'year': title.year,
        'count': title.missingCount,
        'missing': [
          for (final language in title.missing)
            {
              'code': language.code,
              'forced': language.forced,
              'hi': language.hi,
            },
        ],
        'files': title.episodeFileCount,
        'profile': title.hasProfile,
        'profileId': title.profileId,
        'monitored': title.monitored,
        'aired': title.lastAired,
      },
  ],
});

Pages<SubtitleTitle>? decodeTitles(String body, SubtitleMediaType type) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, Object?>) return null;
    final titles = decoded['titles']! as List<Object?>;
    final items = [
      for (final entry in titles) _title(entry! as Map<String, Object?>, type),
    ];
    return Pages(
      items: List.unmodifiable(items),
      pages: decoded['pages']! as int,
      hasMore: false,
      total: decoded['total'] as int?,
    );
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}

SubtitleTitle _title(Map<String, Object?> record, SubtitleMediaType type) {
  final id = record['id']! as int;
  return SubtitleTitle(
    media: switch (type) {
      SubtitleMediaType.movie => SubtitleMedia.movie(id),
      SubtitleMediaType.episode => SubtitleMedia.series(id),
    },
    title: record['title']! as String,
    year: record['year'] as int?,
    missingCount: record['count']! as int,
    missing: [
      for (final language
          in (record['missing']! as List<Object?>).cast<Map<String, Object?>>())
        SubtitleLanguage(
          code: language['code']! as String,
          forced: language['forced'] == true,
          hi: language['hi'] == true,
        ),
    ],
    episodeFileCount: record['files'] as int?,
    hasProfile: record['profile'] as bool?,
    profileId: record['profileId'] as int?,
    monitored: record['monitored'] as bool?,
    lastAired: record['aired'] as String?,
  );
}

final titlesProvider = NotifierProvider.autoDispose
    .family<TitlesController, ViewState<Pages<SubtitleTitle>>, ListKey>(
      TitlesController.new,
    );

final class TitlesController extends PagedController<SubtitleTitle> {
  TitlesController(this.key);

  final ListKey key;

  String get _document => '$browseTitlesDocument.${key.type.name}';

  @override
  ServiceResult<ResultPage<SubtitleTitle>> fetch(int number) =>
      key.source.guard(
        () => switch (key.type) {
          SubtitleMediaType.movie => key.source.provider.browseMovies(
            page: number,
          ),
          SubtitleMediaType.episode => key.source.provider.browseSeries(
            page: number,
          ),
        },
      );

  @override
  Object identify(SubtitleTitle item) => item.media;

  @override
  Future<void> keep(Pages<SubtitleTitle> pages) async {
    try {
      await key.source.cache.writeDocument(_document, encodeTitles(pages));
    } on Object {
      key.source.logger.log(LogLevel.error, 'The titles could not be kept');
    }
  }

  @override
  Future<Cached<Pages<SubtitleTitle>>?> kept() async {
    try {
      final saved = await key.source.cache.readDocument(_document);
      final pages = saved == null ? null : decodeTitles(saved.value, key.type);
      return pages == null ? null : Cached(pages, fetchedAt: saved!.fetchedAt);
    } on Object {
      return null;
    }
  }
}
