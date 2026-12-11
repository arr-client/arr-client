library;

import 'dart:async';

import 'package:core/core.dart';

import '../../../app/fake_library.dart';
import '../../../app/support.dart';
import '../queue/support.dart';

class FakeImportQueue extends FakeQueue {
  var files = <ManualImportCandidate>[];

  ServiceFailure? filesFailure;

  var choices = const ImportChoices(
    qualities: [
      Quality(id: 3, name: 'WEBDL-1080p'),
      Quality(id: 7, name: 'Bluray-1080p'),
    ],
    languages: [
      Language(id: 1, name: 'English'),
      Language(id: 4, name: 'German'),
    ],
  );

  final tracks = <int, List<ImportTrack>>{};

  ServiceFailure? tracksFailure;

  final unmonitored = <int>{};

  Completer<void>? releaseGate;

  bool Function(List<ManualImportCandidate> candidates)? refuses;

  @override
  ServiceResult<ImportRelease?> importRelease(
    ManualImportCandidate candidate,
  ) async {
    if (tracksFailure case final failure?) return Err(failure);
    final id = candidate.albumReleaseId!;
    final listed = tracks[id] ?? const <ImportTrack>[];
    final release = ImportRelease(
      title: 'Pressing $id',
      format: 'CD',
      disambiguation: id == 60 ? 'deluxe' : '',
      trackCount: listed.length,
      monitored: !unmonitored.contains(id),
      tracks: listed,
    );
    await releaseGate?.future;
    return Ok(release);
  }

  @override
  bool canImport(List<ManualImportCandidate> candidates) =>
      !(refuses?.call(candidates) ?? false);

  final reprocessed = <ManualImportCandidate>[];

  ManualImportCandidate Function(ManualImportCandidate sent)? evaluate;

  ServiceFailure? reprocessFailure;

  final imports = <List<ManualImportCandidate>>[];

  ServiceFailure? importFailure;

  Completer<void>? importGate;

  void Function()? afterImport;

  var fileReads = 0;

  @override
  ServiceResult<List<ManualImportCandidate>> importCandidates(
    QueueItem item,
  ) async {
    fileReads++;
    return switch (filesFailure) {
      final failure? => Err(failure),
      null => Ok(List.of(files)),
    };
  }

  @override
  ServiceResult<ImportChoices> importChoices() async => Ok(choices);

  @override
  ServiceResult<List<ManualImportCandidate>> reprocess(
    List<ManualImportCandidate> candidates,
  ) async {
    reprocessed.addAll(candidates);
    return switch (reprocessFailure) {
      final failure? => Err(failure),
      null => Ok([for (final sent in candidates) evaluate?.call(sent) ?? sent]),
    };
  }

  @override
  ServiceResult<Command> importFiles(
    List<ManualImportCandidate> candidates,
  ) async {
    imports.add(candidates);
    await importGate?.future;
    if (importFailure == null) afterImport?.call();
    return switch (importFailure) {
      final failure? => Err(failure),
      null => const Ok(
        Command(id: 9, name: 'ManualImport', status: CommandStatus.queued),
      ),
    };
  }
}

class FakeEditionQueue extends FakeImportQueue implements ImportEditions {
  final editions = <int, List<Edition>>{};

  ServiceFailure? editionsFailure;

  @override
  ServiceResult<List<Edition>> importEditions(int bookId) async =>
      switch (editionsFailure) {
        final failure? => Err(failure),
        null => Ok(editions[bookId] ?? const []),
      };

  @override
  String? importEditionId(ManualImportCandidate candidate) =>
      candidate.rawJson['foreignEditionId'] as String?;

  @override
  ManualImportCandidate onEdition(
    ManualImportCandidate candidate,
    String editionId,
  ) => ManualImportCandidate(
    path: candidate.path,
    size: candidate.size,
    rawJson: {...candidate.rawJson, 'foreignEditionId': editionId},
    downloadId: candidate.downloadId,
    matchedRef: candidate.matchedRef,
    bookId: candidate.bookId,
    quality: candidate.quality,
    rejections: candidate.rejections,
  );

  @override
  bool canImport(List<ManualImportCandidate> candidates) {
    final held = <int?, String?>{};
    return candidates.every(
      (candidate) =>
          importEditionId(candidate) != null &&
          held.putIfAbsent(
                candidate.bookId,
                () => importEditionId(candidate),
              ) ==
              importEditionId(candidate),
    );
  }
}

class FakeCommands implements CommandProvider {
  var status = CommandStatus.completed;
  String? message;
  ServiceFailure? failure;
  var reads = 0;

  @override
  ServiceResult<Command> commandStatus(int commandId) async {
    reads++;
    return switch (failure) {
      final failure? => Err(failure),
      null => Ok(
        Command(
          id: commandId,
          name: 'ManualImport',
          status: status,
          message: message,
        ),
      ),
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeEpisodes extends FakeLibrary {
  FakeEpisodes({super.itemKind, super.items});

  final episodes = <int, List<LibraryItem>>{};

  @override
  ServiceResult<List<LibraryItem>> children(ItemRef parent) async =>
      Ok(episodes[parent.remoteId] ?? const []);

  final bookFiles = <int, int>{};

  final albumFiles = <int, List<MediaFile>>{};

  ServiceFailure? filesFailure;

  Completer<void>? filesGate;

  @override
  ServiceResult<List<MediaFile>> files(ItemRef ref) async {
    if (filesFailure case final failure?) return Err(failure);
    if (ref.kind == MediaKind.album && albumFiles.containsKey(ref.remoteId)) {
      return Ok(List.of(albumFiles[ref.remoteId]!));
    }
    final held = [
      for (var i = 0; i < (bookFiles[ref.remoteId] ?? 0); i++)
        MediaFile(id: i + 1, path: '/books/$i.epub', size: 1),
    ];
    await filesGate?.future;
    return Ok(held);
  }
}

class ImportModule extends FakeModule {
  ImportModule({this.kind = MediaKind.movie, FakeImportQueue? queue})
    : queue = queue ?? FakeImportQueue(),
      super(
        'media',
        offers: {
          CapabilityKind.queue,
          CapabilityKind.library,
          CapabilityKind.command,
        },
      );

  final MediaKind kind;
  final FakeImportQueue queue;
  final commands = FakeCommands();
  late final films = FakeEpisodes(itemKind: kind);
  String? instanceId;

  ItemRef ref(int id, [MediaKind? of]) =>
      ItemRef(instanceId: instanceId!, kind: of ?? kind, remoteId: id);

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (QueueProvider) => queue,
      const (LibraryProvider) => films,
      const (CommandProvider) => commands,
      _ => null,
    };
    return found as T?;
  }
}

Movie movie(ItemRef ref, String title, {int? year = 2020}) => Movie(
  ref: ref,
  title: title,
  sortTitle: title,
  year: year,
  monitored: true,
  state: ItemState.missing,
);

Series show(ItemRef ref, String title) => Series(
  ref: ref,
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.missing,
);

Episode episode(
  ItemRef ref,
  int season,
  int number,
  String title, {
  SeriesType type = SeriesType.standard,
  int? absolute,
  DateTime? airDay,
}) => Episode(
  seriesType: type,
  absoluteEpisodeNumber: absolute,
  airDay: airDay,
  ref: ref,
  title: title,
  sortTitle: title,
  seasonNumber: season,
  episodeNumber: number,
  hasFile: false,
  monitored: true,
  state: ItemState.missing,
);

ManualImportCandidate candidate(
  String name, {
  ItemRef? match,
  List<int> episodeIds = const [],
  List<String> rejections = const [],
  int? albumId,
  int? albumReleaseId,
  List<int> trackIds = const [],
  int? bookId,
}) => ManualImportCandidate(
  path: '/downloads/pack/$name',
  size: 1536 * 1024 * 1024,
  rawJson: const {},
  downloadId: 'download-1',
  matchedRef: match,
  episodeIds: episodeIds,
  albumId: albumId,
  albumReleaseId: albumReleaseId,
  trackIds: trackIds,
  bookId: bookId,
  quality: const Quality(id: 3, name: 'WEBDL-1080p'),
  languages: const [Language(id: 1, name: 'English')],
  rejections: rejections,
);

Artist artist(ItemRef ref, String name) => Artist(
  ref: ref,
  title: name,
  sortTitle: name,
  monitored: true,
  state: ItemState.missing,
);

Album album(ItemRef ref, String title, {String? type}) => Album(
  ref: ref,
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.missing,
  albumType: type,
);

Author author(ItemRef ref, String name) => Author(
  ref: ref,
  title: name,
  sortTitle: name,
  monitored: true,
  state: ItemState.missing,
);

Book book(ItemRef ref, String title, {int size = 0}) => Book(
  ref: ref,
  title: title,
  sortTitle: title,
  monitored: true,
  state: ItemState.missing,
  sizeOnDisk: size,
);
