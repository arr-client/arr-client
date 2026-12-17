library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/calendar_data.dart';
import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';
import '../calendar/today.dart';
import 'statistics_logic.dart';

typedef StatisticsKey = ({String instanceId, DateTime today});

StatisticsKey statisticsKeyOf(DateTime today, String instanceId) =>
    (instanceId: instanceId, today: today);

final statisticsSeriesProvider = NotifierProvider.autoDispose
    .family<_SeriesRead, ServiceAnswers<LibraryItem>?, String>(_SeriesRead.new);

final statisticsAlbumTypesProvider = NotifierProvider.autoDispose
    .family<_AlbumTypesRead, ServiceAnswers<AlbumTypeCount>?, String>(
      _AlbumTypesRead.new,
    );

final statisticsOptionsProvider = NotifierProvider.autoDispose
    .family<_OptionsRead, ServiceAnswers<ServerOption>?, String>(
      _OptionsRead.new,
    );

final statisticsAiredProvider = NotifierProvider.autoDispose
    .family<_AiredRead, ServiceAnswers<CalendarEvent>?, StatisticsKey>(
      _AiredRead.new,
    );

final statisticsHistoryProvider = NotifierProvider.autoDispose
    .family<_HistoryRead, ServiceAnswers<HistoryEvent>?, StatisticsKey>(
      _HistoryRead.new,
    );

typedef IndexerStatisticsKey = ({String instanceId, DateTime today, int days});

final statisticsIndexersProvider = NotifierProvider.autoDispose
    .family<
      _IndexersRead,
      ServiceAnswers<IndexerReport>?,
      IndexerStatisticsKey
    >(_IndexersRead.new);

class _IndexersRead
    extends ServiceReadNotifier<IndexerSearchProvider, IndexerReport> {
  _IndexersRead(this.key);

  final IndexerStatisticsKey key;

  @override
  CapabilityKind<IndexerSearchProvider> get kind =>
      CapabilityKind.indexerSearch;

  @override
  bool asks(ActiveInstance active) => active.instance.id == key.instanceId;

  @override
  bool offers(IndexerSearchProvider provider) => provider is IndexerStatistics;

  @override
  ServiceResult<List<IndexerReport>> read(
    IndexerSearchProvider provider,
  ) async {
    final window = indexerStatisticsWindow(key.today, key.days);
    return switch (await (provider as IndexerStatistics).indexerReport(
      from: window.from,
      to: window.to,
    )) {
      Ok(:final value) => Ok([value]),
      Err(:final error) => Err(error),
    };
  }
}

class _SeriesRead extends ServiceReadNotifier<LibraryProvider, LibraryItem> {
  _SeriesRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<LibraryProvider> get kind => CapabilityKind.library;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  ServiceResult<List<LibraryItem>> read(LibraryProvider provider) =>
      provider.list();
}

class _AlbumTypesRead
    extends ServiceReadNotifier<LibraryProvider, AlbumTypeCount> {
  _AlbumTypesRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<LibraryProvider> get kind => CapabilityKind.library;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(LibraryProvider provider) => provider is AlbumTypeStatistics;

  @override
  Future<void> reload({String? instanceId, bool retry = false}) =>
      retry ? super.reload(instanceId: instanceId) : Future.value();

  @override
  ServiceResult<List<AlbumTypeCount>> read(LibraryProvider provider) =>
      (provider as AlbumTypeStatistics).albumTypeCounts();
}

class _OptionsRead extends ServiceReadNotifier<LibraryProvider, ServerOption> {
  _OptionsRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<LibraryProvider> get kind => CapabilityKind.library;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  ServiceResult<List<ServerOption>> read(LibraryProvider provider) =>
      provider.options();
}

class _AiredRead extends CalendarReadNotifier<CalendarEvent> {
  _AiredRead(this.key);

  final StatisticsKey key;

  @override
  bool asks(ActiveInstance active) => active.instance.id == key.instanceId;

  @override
  ServiceResult<List<CalendarEvent>> read(CalendarProvider provider) =>
      provider.events(activityWindowStart(key.today), addDays(key.today, 1));
}

class _HistoryRead extends ServiceReadNotifier<HistoryProvider, HistoryEvent> {
  _HistoryRead(this.key);

  final StatisticsKey key;

  @override
  CapabilityKind<HistoryProvider> get kind => CapabilityKind.history;

  @override
  bool asks(ActiveInstance active) => active.instance.id == key.instanceId;

  @override
  ServiceResult<List<HistoryEvent>> read(HistoryProvider provider) =>
      provider.importsSince(activityWindowStart(key.today));
}
