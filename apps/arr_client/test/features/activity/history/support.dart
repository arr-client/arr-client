library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/support.dart';
import '../queue/support.dart';

class FakeActivity implements HistoryProvider {
  var pages = <List<HistoryEvent>>[[]];

  var blocked = <List<BlocklistEntry>>[[]];

  ServiceFailure? failure;

  var reportTotal = false;

  int? totalOverride;

  Completer<void>? readGate;

  Completer<void>? writeGate;

  Result<void, ServiceFailure> answer = const Ok(null);

  final reads = <int>[];

  final askedWithEpisodes = <bool>[];

  final blocklistReads = <int>[];

  final writes = <String>[];

  @override
  ServiceResult<ResultPage<HistoryEvent>> history({
    MediaTarget? target,
    int page = 1,
    bool withEpisodes = false,
  }) {
    reads.add(page);
    askedWithEpisodes.add(withEpisodes);
    return _page(pages, page);
  }

  @override
  ServiceResult<ResultPage<BlocklistEntry>> blocklist({int page = 1}) {
    blocklistReads.add(page);
    return _page(blocked, page);
  }

  @override
  ServiceResult<void> markFailed(int eventId) => _write('markFailed $eventId');

  @override
  ServiceResult<void> unblock(List<int> entryIds) =>
      _write('unblock $entryIds');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  ServiceResult<ResultPage<T>> _page<T>(List<List<T>> pages, int page) async {
    final failure = this.failure;
    await readGate?.future;
    if (failure != null) return Err(failure);
    return Ok(
      ResultPage(
        items: pages[page - 1],
        page: page,
        hasMore: page < pages.length,
        total: reportTotal
            ? totalOverride ??
                  pages.fold<int>(0, (sum, one) => sum + one.length)
            : null,
      ),
    );
  }

  ServiceResult<void> _write(String what) async {
    writes.add(what);
    await writeGate?.future;
    return answer;
  }
}

class FakeControlledActivity extends FakeActivity implements HistoryControls {
  final filters = <HistoryFilter>[];

  final filteredReads = <int>[];

  final blocklistFilters = <BlocklistFilter>[];

  final blocklistFilteredReads = <int>[];

  var choiceList = const HistoryChoices();

  var choiceFailure = false;

  @override
  var kinds = historyFilterKinds;

  @override
  ServiceResult<ResultPage<HistoryEvent>> historyFiltered(
    HistoryFilter filter, {
    int page = 1,
    bool withEpisodes = false,
  }) {
    filters.add(filter);
    filteredReads.add(page);
    return _page([
      for (final events in pages)
        [
          for (final event in events)
            if ((filter.eventType == null ||
                    event.eventType == filter.eventType) &&
                (filter.qualities.isEmpty ||
                    filter.qualities.contains(event.quality?.id)))
              event,
        ],
    ], page);
  }

  @override
  ServiceResult<ResultPage<BlocklistEntry>> blocklistFiltered(
    BlocklistFilter filter, {
    int page = 1,
  }) {
    blocklistFilters.add(filter);
    blocklistFilteredReads.add(page);
    return _page([
      for (final entries in this.blocked)
        [
          for (final entry in entries)
            if (filter.matches(entry)) entry,
        ],
    ], page);
  }

  @override
  ServiceResult<HistoryChoices> choices() async =>
      choiceFailure ? const Err(Unreachable()) : Ok(choiceList);
}

class ActivityModule extends FakeModule {
  ActivityModule({this.controlled = const {}})
    : super('films', offers: {CapabilityKind.queue, CapabilityKind.history});

  final Set<String> controlled;

  final activities = <String, FakeActivity>{};

  FakeActivity of(String name) => activities.putIfAbsent(
    name,
    () => controlled.contains(name) ? FakeControlledActivity() : FakeActivity(),
  );

  FakeControlledActivity controlledOf(String name) =>
      of(name) as FakeControlledActivity;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (HistoryProvider) => of(context.instance.name),
      const (QueueProvider) => FakeQueue(),
      _ => null,
    };
    return found as T?;
  }
}

HistoryEvent grab(
  int id, {
  String? title,
  int day = 1,
  DateTime? at,
  HistoryEventType type = HistoryEventType.grabbed,
  String? downloadId,
  MediaKind? kind,
  QueueEpisode? episode,
  Quality? quality,
  String? seriesTitle,
  List<String> languages = const [],
  List<String> customFormats = const [],
  int? score,
  Map<String, String> details = const {},
  List<MediaImage> images = const [],
}) => HistoryEvent(
  id: id,
  eventType: type,
  date: at ?? DateTime.utc(2026, 3, day, 12),
  sourceTitle: title ?? 'Release $id',
  downloadId: downloadId,
  episode: episode,
  quality: quality,
  seriesTitle: seriesTitle,
  languages: languages,
  customFormats: customFormats,
  customFormatScore: score,
  details: details,
  images: images,
  itemRef: kind == null
      ? null
      : ItemRef(instanceId: 'any', kind: kind, remoteId: id),
);

BlocklistEntry blocked(
  int id, {
  String? title,
  int day = 1,
  DateTime? at,
  String? reason,
  DownloadProtocol protocol = DownloadProtocol.unknown,
  String? indexer,
  String? series,
  ItemRef? ref,
  MediaKind? subjectKind,
  List<MediaImage> images = const [],
}) => BlocklistEntry(
  id: id,
  sourceTitle: title ?? 'Release $id',
  date: at ?? DateTime.utc(2026, 3, day, 12),
  quality: const Quality(id: 3, name: 'WEBDL-1080p'),
  reason: reason,
  protocol: protocol,
  indexer: indexer,
  seriesTitle: series,
  itemRef: ref,
  subjectKind: subjectKind,
  images: images,
);

Future<(TestApp, List<String>)> startWith(
  WidgetTester tester,
  ActivityModule module,
  List<String> names,
) async {
  final app = await TestApp.start(tester, modules: [module]);
  final ids = [for (final name in names) await app.add(module, name)];
  await app.pump(tester);
  return (app, ids);
}

Future<void> openHistoryTab(WidgetTester tester) async {
  await go(tester, 'Activity');
  await tester.tap(find.widgetWithText(Tab, 'History'));
  await step(tester);
}

Future<void> openBlocklist(WidgetTester tester) async {
  await go(tester, 'More');
  await tester.tap(find.text('Blocklist'));
  await step(tester);
}

Future<void> confirm(WidgetTester tester, String text) async {
  await tester.tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, text),
    ),
  );
  await step(tester);
}

List<bool> enabled(WidgetTester tester, String text) => [
  for (final button in tester.widgetList<TextButton>(
    find.widgetWithText(TextButton, text),
  ))
    button.onPressed != null,
];
