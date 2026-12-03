/// Services whose manual import the test answers for.
library;

import 'dart:async';

import 'package:core/core.dart';

import '../../../app/fake_library.dart';
import '../../../app/support.dart';
import '../queue/support.dart';

/// A queue with files to import, which records what is corrected and sent.
class FakeImportQueue extends FakeQueue {
  var files = <ManualImportCandidate>[];

  /// Fails reading the files while set.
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

  /// The tracks of each release, by its id.
  final tracks = <int, List<ImportTrack>>{};

  /// Fails reading tracks while set.
  ServiceFailure? tracksFailure;

  /// The releases an album is not monitored for, by id.
  final unmonitored = <int>{};

  /// Holds back the answer to a read of a release while set, with what was
  /// there when it was asked.
  Completer<void>? releaseGate;

  /// What the service refuses to import, one or several together; nothing
  /// unless set.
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

  /// Each candidate the server was asked to evaluate.
  final reprocessed = <ManualImportCandidate>[];

  /// What the server makes of a candidate; as sent unless set.
  ManualImportCandidate Function(ManualImportCandidate sent)? evaluate;

  ServiceFailure? reprocessFailure;

  /// Each import sent.
  final imports = <List<ManualImportCandidate>>[];

  /// Why an import fails.
  ServiceFailure? importFailure;

  /// Holds back every import while set.
  Completer<void>? importGate;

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
    return switch (importFailure) {
      final failure? => Err(failure),
      null => const Ok(
        Command(id: 9, name: 'ManualImport', status: CommandStatus.queued),
      ),
    };
  }
}

/// Answers for the command of an import.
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

/// A library with the episodes of its series.
class FakeEpisodes extends FakeLibrary {
  FakeEpisodes({super.itemKind, super.items});

  /// By the series' id.
  final episodes = <int, List<LibraryItem>>{};

  @override
  ServiceResult<List<LibraryItem>> children(ItemRef parent) async =>
      Ok(episodes[parent.remoteId] ?? const []);

  /// How many files each book has, by its id.
  final bookFiles = <int, int>{};

  /// Fails reading files while set.
  ServiceFailure? filesFailure;

  /// Holds back the answer to a read of files while set, with what was there
  /// when it was asked.
  Completer<void>? filesGate;

  @override
  ServiceResult<List<MediaFile>> files(ItemRef ref) async {
    if (filesFailure case final failure?) return Err(failure);
    final held = [
      for (var i = 0; i < (bookFiles[ref.remoteId] ?? 0); i++)
        MediaFile(id: i + 1, path: '/books/$i.epub', size: 1),
    ];
    await filesGate?.future;
    return Ok(held);
  }
}

/// A service with a queue, a library and commands, for one instance.
class ImportModule extends FakeModule {
  ImportModule({this.kind = MediaKind.movie})
    : super(
        'media',
        offers: {
          CapabilityKind.queue,
          CapabilityKind.library,
          CapabilityKind.command,
        },
      );

  final MediaKind kind;
  final queue = FakeImportQueue();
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
