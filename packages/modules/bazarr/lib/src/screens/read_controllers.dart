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

final readClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

abstract class ReadController<T> extends Notifier<ViewState<T>> {
  late DateTime _fetchedAt = ref.read(readClockProvider)();
  var _reads = 0;

  ServiceResult<T> read();

  DateTime get fetchedAt => _fetchedAt;

  Future<bool> poll() => _fetch();

  @override
  ViewState<T> build() {
    unawaited(Future.microtask(_begin));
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
    return _begin();
  }

  Future<void> _begin() => _fetch();

  Future<bool> _fetch() async {
    if (!ref.mounted) return false;
    final number = ++_reads;
    final answer = await read();
    if (!ref.mounted || number != _reads) return false;
    switch (answer) {
      case Ok(:final value):
        _fetchedAt = ref.read(readClockProvider)();
        state = ViewData(value);
        return true;
      case Err(:final error):
        state = switch (state) {
          ViewData(:final value) => ViewData(
            value,
            staleness: Staleness(fetchedAt: _fetchedAt, failure: error),
          ),
          ViewLoading() || ViewError() => ViewError(error),
        };
        return false;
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

  Future<bool>? _running;

  @override
  ServiceResult<List<ProviderStatus>> read() => source.providerStatuses();

  @override
  Future<bool> poll() =>
      _running ??= _fetch().whenComplete(() => _running = null);

  @override
  Future<void> _begin() => poll();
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
