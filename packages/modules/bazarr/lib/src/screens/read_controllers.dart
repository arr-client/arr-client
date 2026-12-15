library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui/ui.dart';

import '../models/history_stats.dart';
import '../models/language_profile.dart';
import '../models/provider_status.dart';
import 'bazarr_source.dart';

typedef MediaKey = ({BazarrSource source, SubtitleMedia media});

abstract class ReadController<T> extends Notifier<ViewState<T>> {
  DateTime _fetchedAt = DateTime.now();
  var _reads = 0;

  ServiceResult<T> read();

  @override
  ViewState<T> build() {
    unawaited(Future.microtask(_fetch));
    return const ViewLoading();
  }

  Future<void> reload() {
    switch (state) {
      case ViewData(:final value):
        state = ViewData(value, staleness: Staleness(fetchedAt: _fetchedAt));
      case ViewError():
        state = const ViewLoading();
      case ViewLoading():
        break;
    }
    return _fetch();
  }

  Future<void> _fetch() async {
    if (!ref.mounted) return;
    final number = ++_reads;
    final answer = await read();
    if (!ref.mounted || number != _reads) return;
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = DateTime.now();
        state = ViewData(value);
      case Err(:final error):
        state = switch (state) {
          ViewData(:final value) => ViewData(
            value,
            staleness: Staleness(fetchedAt: _fetchedAt, failure: error),
          ),
          ViewLoading() || ViewError() => ViewError(error),
        };
    }
  }
}

final titleProvider = NotifierProvider.autoDispose
    .family<TitleController, ViewState<SubtitleTitle>, MediaKey>(
      TitleController.new,
    );

final class TitleController extends ReadController<SubtitleTitle> {
  TitleController(this.key);

  final MediaKey key;

  @override
  ServiceResult<SubtitleTitle> read() =>
      key.source.guard(() => key.source.provider.forMedia(key.media));
}

final titleHistoryProvider = NotifierProvider.autoDispose
    .family<
      TitleHistoryController,
      ViewState<List<SubtitleHistoryEvent>>,
      MediaKey
    >(TitleHistoryController.new);

final class TitleHistoryController
    extends ReadController<List<SubtitleHistoryEvent>> {
  TitleHistoryController(this.key);

  final MediaKey key;

  @override
  ServiceResult<List<SubtitleHistoryEvent>> read() =>
      key.source.guard(() => key.source.provider.titleHistory(key.media));
}

final seriesTitleProvider = FutureProvider.autoDispose
    .family<SubtitleTitle?, MediaKey>(_seriesTitle);

Future<SubtitleTitle?> _seriesTitle(Ref ref, MediaKey key) async {
  final answer = await key.source.guard(
    () => key.source.provider.forMedia(key.media),
  );
  return switch (answer) {
    Ok(:final value) => value,
    Err() => null,
  };
}

final seriesNameProvider = FutureProvider.autoDispose.family<String?, MediaKey>(
  (ref, key) async => (await ref.watch(seriesTitleProvider(key).future))?.title,
);

final episodesProvider = NotifierProvider.autoDispose
    .family<EpisodesController, ViewState<List<SubtitleTitle>>, MediaKey>(
      EpisodesController.new,
    );

final class EpisodesController extends ReadController<List<SubtitleTitle>> {
  EpisodesController(this.key);

  final MediaKey key;

  @override
  ServiceResult<List<SubtitleTitle>> read() => key.source.guard(
    () => key.source.provider.browseEpisodes(key.media.seriesId ?? 0),
  );
}

final providerStatusesProvider = NotifierProvider.autoDispose
    .family<
      ProviderStatusesController,
      ViewState<List<ProviderStatus>>,
      BazarrSource
    >(ProviderStatusesController.new);

final class ProviderStatusesController
    extends ReadController<List<ProviderStatus>> {
  ProviderStatusesController(this.source);

  final BazarrSource source;

  @override
  ServiceResult<List<ProviderStatus>> read() => source.providerStatuses();
}

final historyStatsProvider = NotifierProvider.autoDispose
    .family<HistoryStatsController, ViewState<HistoryStats>, BazarrSource>(
      HistoryStatsController.new,
    );

final class HistoryStatsController extends ReadController<HistoryStats> {
  HistoryStatsController(this.source);

  final BazarrSource source;

  @override
  ServiceResult<HistoryStats> read() => source.historyStats();
}

final languageProfilesProvider = NotifierProvider.autoDispose
    .family<
      LanguageProfilesController,
      ViewState<List<LanguageProfile>>,
      BazarrSource
    >(LanguageProfilesController.new);

final class LanguageProfilesController
    extends ReadController<List<LanguageProfile>> {
  LanguageProfilesController(this.source);

  final BazarrSource source;

  @override
  ServiceResult<List<LanguageProfile>> read() => source.languageProfiles();
}

final candidatesProvider = NotifierProvider.autoDispose
    .family<CandidatesController, ViewState<List<SubtitleCandidate>>, MediaKey>(
      CandidatesController.new,
    );

final class CandidatesController
    extends ReadController<List<SubtitleCandidate>> {
  CandidatesController(this.key);

  final MediaKey key;

  @override
  ServiceResult<List<SubtitleCandidate>> read() =>
      key.source.guard(() => key.source.provider.manualSearch(key.media));

  Future<void> searchAgain() {
    state = const ViewLoading();
    return reload();
  }
}
