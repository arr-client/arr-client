library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/fake_library.dart';
import '../../../app/support.dart';

class FakeQueue implements QueueProvider {
  var items = <QueueItem>[];

  ServiceFailure? failure;

  Completer<void>? readGate;

  Completer<void>? writeGate;

  Result<void, ServiceFailure> answer = const Ok(null);

  var reads = 0;

  final askedWithEpisodes = <bool>[];

  final writes = <String>[];

  @override
  ServiceResult<List<QueueItem>> queue({bool withEpisodes = false}) async {
    reads++;
    askedWithEpisodes.add(withEpisodes);
    await readGate?.future;
    return switch (failure) {
      final failure? => Err(failure),
      null => Ok(List.of(items)),
    };
  }

  @override
  ServiceResult<void> remove(int queueId, RemoveOptions options) =>
      _write('remove $queueId ${_text(options)}');

  @override
  ServiceResult<void> removeMany(List<int> queueIds, RemoveOptions options) =>
      _write('removeMany $queueIds ${_text(options)}');

  @override
  ServiceResult<void> grabNow(int queueId) => _write('grab $queueId');

  ServiceResult<void> _write(String what) async {
    writes.add(what);
    await writeGate?.future;
    return answer;
  }

  static String _text(RemoveOptions options) =>
      'client=${options.removeFromClient} blocklist=${options.blocklist} '
      'search=${options.searchReplacement}';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ControlledQueue extends FakeQueue implements QueueControls {}

class QueueModule extends FakeModule {
  QueueModule({FakeLibrary? library, this.controlled = false})
    : _library = library,
      super(
        'films',
        offers: {
          CapabilityKind.queue,
          CapabilityKind.history,
          if (library != null) CapabilityKind.library,
        },
      );

  final FakeLibrary? _library;

  final bool controlled;

  final queues = <String, FakeQueue>{};

  FakeQueue of(String name) => queues.putIfAbsent(
    name,
    () => controlled ? ControlledQueue() : FakeQueue(),
  );

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (QueueProvider) => of(context.instance.name),
      const (LibraryProvider) => _library,
      _ => null,
    };
    return found as T?;
  }
}

class FakeProgress implements DownloadProgressProvider {
  var instanceId = '';
  var torrents = <DownloadProgress>[];
  ServiceFailure? failure;
  Completer<void>? readGate;
  var reads = 0;

  @override
  ServiceResult<List<DownloadProgress>> progress() async {
    reads++;
    await readGate?.future;
    return switch (failure) {
      final failure? => Err(failure),
      null => Ok([
        for (final one in torrents)
          DownloadProgress(
            instanceId: instanceId,
            hash: one.hash,
            infohashV1: one.infohashV1,
            progress: one.progress,
            downSpeed: one.downSpeed,
            eta: one.eta,
            state: one.state,
          ),
      ]),
    };
  }
}

class ProgressModule extends FakeModule {
  ProgressModule()
    : super('qBittorrent', offers: {CapabilityKind.downloadProgress});

  final clients = <String, FakeProgress>{};

  FakeProgress of(String name) => clients.putIfAbsent(name, FakeProgress.new);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DownloadProgressProvider) => of(
        context.instance.name,
      )..instanceId = context.instance.id,
      _ => null,
    };
    return found as T?;
  }
}

DownloadProgress torrent(
  String hash, {
  String? infohashV1,
  double progress = 0.5,
  int speed = 0,
  Duration? eta,
  DownloadState state = DownloadState.downloading,
}) => DownloadProgress(
  instanceId: '',
  hash: hash,
  infohashV1: infohashV1,
  progress: progress,
  downSpeed: speed,
  eta: eta,
  state: state,
);

QueueItem entry(
  int id,
  String title, {
  QueueStatus status = QueueStatus.downloading,
  TrackedState trackedState = TrackedState.downloading,
  QueueSeverity severity = QueueSeverity.ok,
  List<String> messages = const [],
  String? downloadId = 'own',
  Duration? eta = const Duration(minutes: 5),
  bool needsManualImport = false,
  ItemRef? parent,
  ItemRef? itemRef,
  QueueEpisode? episode,
  DownloadProtocol protocol = DownloadProtocol.torrent,
  String quality = 'WEBDL-1080p',
  double? progress,
  int size = 0,
  QueueDetails? details,
  QueueMovie? movie,
  QueueAlbum? album,
  QueueBook? book,
}) {
  final delayed = status == QueueStatus.delayed;
  return QueueItem(
    id: id,
    title: title,
    status: status,
    trackedState: trackedState,
    severity: severity,
    messages: messages,
    progress: delayed ? 0 : progress ?? 0.5,
    sizeLeft: delayed ? 0 : 1536 * 1024 * 1024,
    protocol: protocol,
    downloadId: delayed
        ? null
        : downloadId == 'own'
        ? 'download-$id'
        : downloadId,
    eta: eta,
    quality: Quality(id: 3, name: quality),
    downloadClient: delayed ? null : 'Torrents',
    needsManualImport: needsManualImport,
    parent: parent,
    itemRef: itemRef,
    episode: episode,
    size: size,
    details: details,
    movie: movie,
    album: album,
    book: book,
  );
}

void useScreen(WidgetTester tester, [Size size = const Size(400, 800)]) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> step(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

final moreButton = find.widgetWithText(OutlinedButton, 'More');

Future<void> chooseFromMore(WidgetTester tester, String label) async {
  await tester.tap(moreButton);
  await step(tester);
  await tester.tap(find.text(label));
  await step(tester);
}

Future<void> go(WidgetTester tester, String destination) async {
  await tester.tap(
    find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(destination),
    ),
  );
  await step(tester);
}
