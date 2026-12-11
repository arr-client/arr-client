library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../queue/queue_controller.dart';
import 'import_file.dart';

const importCommandPollInterval = Duration(seconds: 2);

typedef ManualImportKey = ({String instanceId, Object client, QueueItem item});

final manualImportProvider = NotifierProvider.autoDispose
    .family<ManualImportController, ManualImportState, ManualImportKey>(
      ManualImportController.new,
    );

enum ImportKind { movie, series, music, book }

ImportKind? importKind(ActiveInstance instance) =>
    switch (instance.capability(CapabilityKind.library)?.itemKind) {
      MediaKind.movie => ImportKind.movie,
      MediaKind.series => ImportKind.series,
      MediaKind.artist => ImportKind.music,
      MediaKind.author => ImportKind.book,
      _ => null,
    };

typedef ImportReleaseKey = (int albumId, int releaseId);

final class ImportLoss {
  const ImportLoss({required this.deleted, required this.imported});

  final int deleted;

  final int imported;
}

ImportReleaseKey? importReleaseKey(ManualImportCandidate candidate) =>
    switch ((candidate.albumId, candidate.albumReleaseId)) {
      (final album?, final release?) => (album, release),
      _ => null,
    };

bool _canImportNothing(List<ManualImportCandidate> candidates) => false;

String? _noEdition(ManualImportCandidate candidate) => null;

final class ManualImportState {
  const ManualImportState({
    this.kind = ImportKind.movie,
    this.canImport = _canImportNothing,
    this.files,
    this.fetchedAt,
    this.failure,
    this.loading = true,
    this.choices,
    this.choicesFailure,
    this.items,
    this.itemsFailure,
    this.children = const {},
    this.childFailures = const {},
    this.releases = const {},
    this.releaseFailures = const {},
    this.bookFiles = const {},
    this.bookFileFailures = const {},
    this.albumFiles = const {},
    this.loss,
    this.lossUnchecked = false,
    this.choosesEditions = false,
    this.editionId = _noEdition,
    this.editions = const {},
    this.editionFailures = const {},
    this.sending = false,
    this.outcomeUnknown = false,
    this.command,
    this.commandFailure,
  });

  final ImportKind kind;

  final bool Function(List<ManualImportCandidate> candidates) canImport;

  final List<ImportFile>? files;

  final DateTime? fetchedAt;

  final ServiceFailure? failure;

  final bool loading;

  final ImportChoices? choices;
  final ServiceFailure? choicesFailure;

  final List<LibraryItem>? items;
  final ServiceFailure? itemsFailure;

  final Map<int, List<LibraryItem>> children;
  final Map<int, ServiceFailure> childFailures;

  final Map<ImportReleaseKey, ImportRelease> releases;
  final Map<ImportReleaseKey, ServiceFailure> releaseFailures;

  final Map<int, int> bookFiles;
  final Map<int, ServiceFailure> bookFileFailures;

  final Map<int, List<MediaFile>> albumFiles;

  final ImportLoss? loss;

  final bool lossUnchecked;

  final bool choosesEditions;

  final String? Function(ManualImportCandidate candidate) editionId;

  final Map<int, List<Edition>> editions;
  final Map<int, ServiceFailure> editionFailures;

  final bool sending;

  final bool outcomeUnknown;

  final Command? command;

  final ServiceFailure? commandFailure;

  bool get commandRunning => !(command?.isFinished ?? true);

  bool get isStale => failure != null;

  bool get canChange => !loading && !isStale && !sending && !commandRunning;

  LibraryItem? item(ItemRef ref) =>
      items?.where((item) => item.ref == ref).firstOrNull;

  Episode? episode(ItemRef series, int id) => child(series, id) as Episode?;

  LibraryItem? child(ItemRef parent, int id) => children[parent.remoteId]
      ?.where((child) => child.ref.remoteId == id)
      .firstOrNull;

  Edition? editionOf(ManualImportCandidate candidate) {
    final id = editionId(candidate);
    return id == null
        ? null
        : editions[candidate.bookId]
              ?.where((edition) => edition.foreignId == id)
              .firstOrNull;
  }

  ImportRelease? releaseOf(ManualImportCandidate candidate) =>
      releases[importReleaseKey(candidate)];

  List<ImportTrack>? tracksOf(ManualImportCandidate candidate) =>
      releaseOf(candidate)?.tracks;

  ImportTrack? track(ManualImportCandidate candidate, int id) =>
      tracksOf(candidate)?.where((track) => track.id == id).firstOrNull;

  bool isReady(ManualImportCandidate candidate) {
    final match = candidate.matchedRef;
    if (match == null || item(match) == null) return false;
    final named = switch (kind) {
      ImportKind.movie => true,
      ImportKind.series =>
        candidate.episodeIds.isNotEmpty &&
            candidate.episodeIds.every((id) => episode(match, id) != null),
      ImportKind.music =>
        _named(match, candidate.albumId) &&
            candidate.trackIds.isNotEmpty &&
            candidate.trackIds.every((id) => track(candidate, id) != null),
      ImportKind.book =>
        _named(match, candidate.bookId) &&
            bookFiles.containsKey(candidate.bookId),
    };
    return named && canImport([candidate]);
  }

  Set<int> replacedFileIds(Iterable<ImportFile> files) => {
    for (final file in files)
      for (final id in file.candidate.trackIds)
        ?track(file.candidate, id)?.fileId,
  };

  int replacingCount(Iterable<ImportFile> files) => kind != ImportKind.music
      ? 0
      : files
            .where(
              (file) => file.candidate.trackIds.any(
                (id) => track(file.candidate, id)?.hasFile ?? false,
              ),
            )
            .length;

  List<String> collidingNames(Iterable<ImportFile> files) {
    if (kind != ImportKind.music) return const [];
    final replaced = replacedFileIds(files);
    final names = <String>[];
    for (final file in files) {
      final existing = albumFiles[file.candidate.albumId] ?? const [];
      final name = _baseName(file.candidate.path).toLowerCase();
      final collides = existing.any(
        (held) =>
            !replaced.contains(held.id) &&
            _baseName(held.path).toLowerCase() == name,
      );
      if (collides) names.add(_baseName(file.candidate.path));
    }
    return names;
  }

  static String _baseName(String path) => path.split(RegExp(r'[/\\]')).last;

  bool _named(ItemRef parent, int? id) =>
      id != null && child(parent, id) != null;

  bool get selectionConflicts {
    final selected = [
      for (final file in files ?? const <ImportFile>[])
        if (file.selected) file.candidate,
    ];
    return selected.isNotEmpty &&
        selected.every(isReady) &&
        !canImport(selected);
  }

  bool isReadyUnrejected(ImportFile file) =>
      !file.isRejected && isReady(file.candidate);

  List<ImportFile> get importable {
    final selected = [
      for (final file in files ?? const <ImportFile>[])
        if (file.selected) file,
    ];
    return canChange &&
            !selectionConflicts &&
            selected.every((f) => !f.checking && isReady(f.candidate))
        ? selected
        : const [];
  }
}

final class ManualImportController extends Notifier<ManualImportState> {
  ManualImportController(this.key);

  final ManualImportKey key;

  var _kind = ImportKind.movie;
  List<ImportFile>? _files;
  DateTime? _fetchedAt;
  ServiceFailure? _failure;
  var _loading = true;
  ImportChoices? _choices;
  ServiceFailure? _choicesFailure;
  List<LibraryItem>? _items;
  ServiceFailure? _itemsFailure;
  final _children = <int, List<LibraryItem>>{};
  final _childFailures = <int, ServiceFailure>{};
  final _readingChildren = <int>{};
  final _releases = <ImportReleaseKey, ImportRelease>{};
  final _releaseFailures = <ImportReleaseKey, ServiceFailure>{};
  final _readingReleases = <ImportReleaseKey>{};
  final _bookFiles = <int, int>{};
  final _bookFileFailures = <int, ServiceFailure>{};
  final _readingBookFiles = <int>{};
  final _albumFiles = <int, List<MediaFile>>{};
  final _readingAlbumFiles = <int>{};
  Map<ItemRef, Set<int>>? _before;
  Set<ItemRef> _touched = const {};
  ImportLoss? _loss;
  var _lossUnchecked = false;
  final _editions = <int, List<Edition>>{};
  final _editionFailures = <int, ServiceFailure>{};
  final _readingEditions = <int>{};
  var _sending = false;
  var _outcomeUnknown = false;
  Command? _command;
  ServiceFailure? _commandFailure;
  Timer? _timer;
  var _foreground = true;
  var _readingCommand = false;

  var _generation = 0;

  var _childEpoch = 0;

  @override
  ManualImportState build() {
    final lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        _foreground =
            state == AppLifecycleState.resumed ||
            state == AppLifecycleState.inactive;
        if (!_foreground) {
          _timer?.cancel();
        } else if (_commandFailure == null) {
          unawaited(_follow());
        }
      },
    );
    ref.onDispose(() {
      _timer?.cancel();
      lifecycle.dispose();
    });
    final active = _active();
    _kind = (active == null ? null : importKind(active)) ?? ImportKind.movie;
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(reload());
    });
    return ManualImportState(kind: _kind);
  }

  Future<void> reload() async {
    if (!ref.mounted) return;
    final generation = ++_generation;
    _loading = true;
    _childFailures.clear();
    _releaseFailures.clear();
    _bookFileFailures.clear();
    _editionFailures.clear();
    _publish();
    unawaited(_readChoices());
    unawaited(_readItems());
    final result = await _read(
      CapabilityKind.queue,
      (queue) => queue.importCandidates(key.item),
    );
    if (result == null || generation != _generation) return;
    _loading = false;
    switch (result) {
      case Ok(:final value):
        _children.clear();
        _childFailures.clear();
        _readingChildren.clear();
        _releases.clear();
        _releaseFailures.clear();
        _readingReleases.clear();
        _bookFiles.clear();
        _bookFileFailures.clear();
        _readingBookFiles.clear();
        _albumFiles.clear();
        _readingAlbumFiles.clear();
        _editions.clear();
        _editionFailures.clear();
        _readingEditions.clear();
        _childEpoch++;
        _files = [for (final candidate in value) ImportFile(candidate)];
        _fetchedAt = DateTime.now();
        _failure = null;
      case Err(:final error):
        _failure = error;
    }
    _publish();
    _readMatches();
  }

  Future<void> retry() async {
    final services = ref.read(appServicesProvider);
    try {
      final active = _active();
      if (active != null &&
          (active.instance.authFailed || _failure is AuthFailed)) {
        await services.profiles.retryAuth(key.instanceId);
        await services.registry.refresh();
      }
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'A sign-in could not be retried (${error.runtimeType})',
      );
    }
    if (!ref.mounted) return;
    if (_failure != null || _files == null) return reload();
    _childFailures.clear();
    _releaseFailures.clear();
    _bookFileFailures.clear();
    _editionFailures.clear();
    _publish();
    unawaited(_readChoices());
    unawaited(_readItems());
    _readMatches();
  }

  void select(String path, bool selected) => _change(
    path,
    (file) => file.withSelected(selected && state.isReady(file.candidate)),
  );

  void selectAll(bool selected) {
    _files = [
      for (final file in _files ?? const <ImportFile>[])
        file.withSelected(selected && state.isReadyUnrejected(file)),
    ];
    _publish();
  }

  Future<void> correct(
    String path, {
    ItemRef? matchedRef,
    List<int>? episodeIds,
    int? albumId,
    int? bookId,
    List<int>? trackIds,
    Quality? quality,
    List<Language>? languages,
  }) async {
    final before = _files?.where((file) => file.path == path).firstOrNull;
    if (before == null || before.checking || !state.canChange) return;
    final candidate = correctedCandidate(
      before.candidate,
      matchedRef: matchedRef,
      episodeIds: episodeIds,
      albumId: albumId,
      bookId: bookId,
      trackIds: trackIds,
      quality: quality,
      languages: languages,
    );
    final needsEpisodes = _kind == ImportKind.series;
    final albums = _kind == ImportKind.music || _kind == ImportKind.book;
    final rematched = albums && !_sameMatch(before.candidate, candidate);
    final complete =
        trackIds == null &&
        candidate.matchedRef != null &&
        (!needsEpisodes || candidate.episodeIds.isNotEmpty);
    final generation = _generation;
    final earlier = before.candidate.rejections.isNotEmpty
        ? before.candidate.rejections
        : before.earlierRejections;
    _change(
      path,
      (file) => ImportFile(
        candidate,
        selected:
            file.selected &&
            !rematched &&
            (!needsEpisodes || candidate.episodeIds.isNotEmpty),
        checking: complete,
        unchecked: true,
        earlierRejections: earlier,
      ),
    );
    _readMatches();
    if (!complete) return;

    final result = await _send(
      (queue) => queue.reprocess([candidate]),
      'A manual import could not be checked',
    );
    if (!ref.mounted || generation != _generation) return;
    final answer = switch (result) {
      Ok(:final value) => value.where((c) => c.path == path).firstOrNull,
      Err() => null,
    };
    _change(path, (file) {
      if (answer == null) {
        return _unanswered(file, candidate, result, earlier);
      }
      final dropped = needsEpisodes && answer.episodeIds.isEmpty;
      final changed = albums && _overruled(candidate, answer);
      return ImportFile(
        answer,
        selected:
            file.selected && answer.matchedRef != null && !dropped && !changed,
        episodesDropped: dropped,
        matchChanged: changed,
      );
    });
    _readMatches();
  }

  Future<void> chooseEdition(String path, String editionId) async {
    final editions = _importEditions();
    final of = _files?.where((file) => file.path == path).firstOrNull;
    if (editions == null || of == null || !state.canChange) return;
    final match = of.candidate.matchedRef;
    final book = of.candidate.bookId;
    if (match == null || book == null) return;
    final moved = [
      for (final file in _files ?? const <ImportFile>[])
        if (file.candidate.matchedRef == match &&
            file.candidate.bookId == book &&
            editions.importEditionId(file.candidate) != editionId)
          file,
    ];
    if (moved.isEmpty || moved.any((file) => file.checking)) return;
    final sent = {
      for (final file in moved)
        file.path: editions.onEdition(file.candidate, editionId),
    };
    final earlier = {
      for (final file in moved)
        file.path: file.candidate.rejections.isNotEmpty
            ? file.candidate.rejections
            : file.earlierRejections,
    };
    final generation = _generation;
    for (final file in moved) {
      _change(
        file.path,
        (file) => ImportFile(
          sent[file.path]!,
          selected: file.selected,
          checking: true,
          unchecked: true,
          earlierRejections: earlier[file.path]!,
        ),
      );
    }
    final result = await _send(
      (queue) => queue.reprocess(sent.values.toList()),
      'A manual import could not be checked',
    );
    if (!ref.mounted || generation != _generation) return;
    for (final MapEntry(key: path, value: candidate) in sent.entries) {
      final answer = switch (result) {
        Ok(:final value) => value.where((c) => c.path == path).firstOrNull,
        Err() => null,
      };
      _change(path, (file) {
        if (answer == null) {
          return _unanswered(file, candidate, result, earlier[path]!);
        }
        final changed =
            _overruled(candidate, answer) ||
            editions.importEditionId(answer) != editionId;
        return ImportFile(
          answer,
          selected: file.selected && answer.matchedRef != null && !changed,
          matchChanged: changed,
        );
      });
    }
    _readMatches();
  }

  static ImportFile _unanswered(
    ImportFile file,
    ManualImportCandidate sent,
    Result<List<ManualImportCandidate>, ServiceFailure> result,
    List<String> earlier,
  ) => ImportFile(
    sent,
    selected: file.selected,
    unchecked: true,
    earlierRejections: earlier,
    checkFailure: switch (result) {
      Err(:final error) => error,
      Ok() => const MalformedResponse(),
    },
  );

  ImportEditions? _importEditions() =>
      switch (_active()?.capability(CapabilityKind.queue)) {
        final ImportEditions editions => editions,
        _ => null,
      };

  String? _editionId(ManualImportCandidate candidate) =>
      _importEditions()?.importEditionId(candidate);

  static bool _sameMatch(ManualImportCandidate a, ManualImportCandidate b) =>
      a.matchedRef == b.matchedRef &&
      a.albumId == b.albumId &&
      a.bookId == b.bookId &&
      _sameIds(a.trackIds, b.trackIds);

  static bool _sameIds(List<int> a, List<int> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  static bool _overruled(
    ManualImportCandidate sent,
    ManualImportCandidate answer,
  ) =>
      answer.matchedRef != sent.matchedRef ||
      (sent.albumId != null && answer.albumId != sent.albumId) ||
      (sent.bookId != null && answer.bookId != sent.bookId) ||
      (sent.trackIds.isNotEmpty && !_sameIds(sent.trackIds, answer.trackIds));

  ServiceResult<Command> importFiles(
    List<ManualImportCandidate> candidates,
  ) async {
    if (!state.canChange) return const Err(Unreachable());
    final queue = ref.read(queueProvider.notifier);
    _sending = true;
    _outcomeUnknown = false;
    _command = null;
    _commandFailure = null;
    _loss = null;
    _lossUnchecked = false;
    _touched = _filesTouched(candidates);
    _before = null;
    _publish();
    if (_touched.isNotEmpty) {
      _before = await _fileIds(_touched);
      if (!ref.mounted) return const Err(Unreachable());
    }
    final result = await _send(
      (provider) => provider.importFiles(candidates),
      'A manual import failed',
    );
    unawaited(queue.refresh(key.instanceId));
    if (!ref.mounted) return result;
    _sending = false;
    switch (result) {
      case Ok(:final value):
        _command = value;
        _files = [
          for (final file in _files ?? const <ImportFile>[])
            file.withSelected(false),
        ];
      case Err(error: OutcomeUnknown()):
        _outcomeUnknown = true;
        _touched = const {};
      case Err():
        _touched = const {};
    }
    _publish();
    if (result case Ok(:final value)) {
      if (value.isFinished) {
        await _checkFiles();
        unawaited(reload());
      } else {
        _schedule();
      }
    }
    return result;
  }

  Future<void> checkCommand() {
    _commandFailure = null;
    _publish();
    return _follow();
  }

  void _schedule() {
    _timer?.cancel();
    if (_foreground) {
      _timer = Timer(importCommandPollInterval, () => unawaited(_follow()));
    }
  }

  Future<void> _follow() async {
    _timer?.cancel();
    final command = _command;
    if (command == null || command.isFinished || _readingCommand) return;
    if (_active()?.capability(CapabilityKind.command) == null) {
      _command = _lost(command);
      _publish();
      return;
    }
    _readingCommand = true;
    final result = await _read(
      CapabilityKind.command,
      (commands) => commands.commandStatus(command.id),
    );
    _readingCommand = false;
    if (result == null || !identical(command, _command)) return;
    switch (result) {
      case Ok(:final value):
        _command = value;
        _commandFailure = null;
      case Err(error: NotFound()):
        _command = _lost(command);
      case Err(:final error):
        _commandFailure = error;
    }
    _publish();
    if (_command?.isFinished ?? false) {
      unawaited(ref.read(queueProvider.notifier).refresh(key.instanceId));
      await _checkFiles();
      await reload();
    } else if (_commandFailure == null) {
      _schedule();
    }
  }

  static Command _lost(Command command) => Command(
    id: command.id,
    name: command.name,
    status: CommandStatus.unknown,
  );

  Future<void> _readChoices() async {
    _choicesFailure = null;
    final result = await _read(
      CapabilityKind.queue,
      (queue) => queue.importChoices(),
    );
    if (result == null) return;
    switch (result) {
      case Ok(:final value):
        _choices = value;
        _choicesFailure = null;
      case Err(:final error):
        _choicesFailure = error;
    }
    _publish();
  }

  Future<void> _readItems() async {
    _itemsFailure = null;
    final result = await _read(
      CapabilityKind.library,
      (library) => library.list(),
    );
    if (result == null) return;
    switch (result) {
      case Ok(:final value):
        _items = [...value]
          ..sort(
            (a, b) =>
                a.sortTitle.toLowerCase().compareTo(b.sortTitle.toLowerCase()),
          );
        _itemsFailure = null;
      case Err(:final error):
        _itemsFailure = error;
    }
    _publish();
  }

  void _readMatches() {
    if (_kind == ImportKind.movie) return;
    for (final file in _files ?? const <ImportFile>[]) {
      final candidate = file.candidate;
      final match = candidate.matchedRef;
      if (match == null) continue;
      final id = match.remoteId;
      if (!_children.containsKey(id) &&
          !_childFailures.containsKey(id) &&
          _readingChildren.add(id)) {
        unawaited(_readChildrenOf(match));
      }
      final release = importReleaseKey(candidate);
      if (_kind == ImportKind.music &&
          release != null &&
          !_releases.containsKey(release) &&
          !_releaseFailures.containsKey(release) &&
          _readingReleases.add(release)) {
        unawaited(_readReleaseOf(release, candidate));
      }
      final albumId = candidate.albumId;
      if (_kind == ImportKind.music &&
          albumId != null &&
          !_albumFiles.containsKey(albumId) &&
          _readingAlbumFiles.add(albumId)) {
        unawaited(
          _readAlbumFilesOf(
            ItemRef(
              instanceId: match.instanceId,
              kind: MediaKind.album,
              remoteId: albumId,
            ),
          ),
        );
      }
      final book = candidate.bookId;
      if (_kind == ImportKind.book &&
          book != null &&
          _importEditions() != null &&
          !_editions.containsKey(book) &&
          !_editionFailures.containsKey(book) &&
          _readingEditions.add(book)) {
        unawaited(_readEditionsOf(book));
      }
      if (_kind == ImportKind.book &&
          book != null &&
          !_bookFiles.containsKey(book) &&
          !_bookFileFailures.containsKey(book) &&
          _readingBookFiles.add(book)) {
        unawaited(
          _readFilesOf(
            ItemRef(
              instanceId: match.instanceId,
              kind: MediaKind.book,
              remoteId: book,
            ),
          ),
        );
      }
    }
  }

  Future<void> _readAlbumFilesOf(ItemRef album) async {
    final epoch = _childEpoch;
    final result = await _read(
      CapabilityKind.library,
      (library) => library.files(album),
    );
    if (epoch != _childEpoch) return;
    _readingAlbumFiles.remove(album.remoteId);
    if (result case Ok(:final value)) {
      _albumFiles[album.remoteId] = value;
      _publish();
    }
  }

  Set<ItemRef> _filesTouched(List<ManualImportCandidate> candidates) => {
    for (final candidate in candidates)
      if (candidate.matchedRef case final match?)
        if (_kind == ImportKind.music && candidate.albumId != null)
          ItemRef(
            instanceId: match.instanceId,
            kind: MediaKind.album,
            remoteId: candidate.albumId!,
          )
        else if (_kind == ImportKind.book && candidate.bookId != null)
          ItemRef(
            instanceId: match.instanceId,
            kind: MediaKind.book,
            remoteId: candidate.bookId!,
          ),
  };

  Future<Map<ItemRef, Set<int>>?> _fileIds(Set<ItemRef> refs) async {
    final held = <ItemRef, Set<int>>{};
    for (final item in refs) {
      final result = await _read(
        CapabilityKind.library,
        (library) => library.files(item),
      );
      if (result case Ok(:final value)) {
        held[item] = {for (final file in value) file.id};
      } else {
        return null;
      }
    }
    return held;
  }

  Future<void> _checkFiles() async {
    final before = _before;
    final touched = _touched;
    _before = null;
    _touched = const {};
    if (touched.isEmpty) return;
    final after = before == null ? null : await _fileIds(touched);
    if (!ref.mounted) return;
    if (before == null || after == null) {
      _lossUnchecked = true;
    } else {
      var deleted = 0;
      var imported = 0;
      for (final item in touched) {
        final was = before[item] ?? const <int>{};
        final now = after[item] ?? const <int>{};
        deleted += was.difference(now).length;
        imported += now.difference(was).length;
      }
      if (deleted > imported) {
        _loss = ImportLoss(deleted: deleted, imported: imported);
      }
    }
    _publish();
  }

  Future<void> _readEditionsOf(int book) async {
    final epoch = _childEpoch;
    final result = await _read(
      CapabilityKind.queue,
      (queue) => (queue as ImportEditions).importEditions(book),
    );
    if (epoch != _childEpoch) return;
    _readingEditions.remove(book);
    if (result == null) return;
    switch (result) {
      case Ok(:final value):
        _editions[book] = value;
      case Err(:final error):
        _editionFailures[book] = error;
    }
    _publish();
  }

  Future<void> _readFilesOf(ItemRef book) async {
    final epoch = _childEpoch;
    final result = await _read(
      CapabilityKind.library,
      (library) => library.files(book),
    );
    if (epoch != _childEpoch) return;
    _readingBookFiles.remove(book.remoteId);
    if (result == null) return;
    switch (result) {
      case Ok(:final value):
        _bookFiles[book.remoteId] = value.length;
      case Err(:final error):
        _bookFileFailures[book.remoteId] = error;
    }
    _publish();
  }

  Future<void> _readChildrenOf(ItemRef parent) async {
    final epoch = _childEpoch;
    final result = await _read(
      CapabilityKind.library,
      (library) => library.children(parent),
    );
    if (epoch != _childEpoch) return;
    _readingChildren.remove(parent.remoteId);
    if (result == null) return;
    switch (result) {
      case Ok(:final value):
        _children[parent.remoteId] = [...value]..sort(_inOrder);
      case Err(:final error):
        _childFailures[parent.remoteId] = error;
    }
    _publish();
  }

  Future<void> _readReleaseOf(
    ImportReleaseKey release,
    ManualImportCandidate candidate,
  ) async {
    final epoch = _childEpoch;
    final result = await _read(
      CapabilityKind.queue,
      (queue) => queue.importRelease(candidate),
    );
    if (epoch != _childEpoch) return;
    _readingReleases.remove(release);
    if (result == null) return;
    switch (result) {
      case Ok(:final value?):
        _releases[release] = value;
      case Ok():
        _releaseFailures[release] = const MalformedResponse();
      case Err(:final error):
        _releaseFailures[release] = error;
    }
    _publish();
  }

  static int _inOrder(LibraryItem a, LibraryItem b) {
    if (a is Episode && b is Episode) {
      final bySeason = a.seasonNumber.compareTo(b.seasonNumber);
      return bySeason != 0
          ? bySeason
          : a.episodeNumber.compareTo(b.episodeNumber);
    }
    return a.sortTitle.toLowerCase().compareTo(b.sortTitle.toLowerCase());
  }

  bool _canImport(List<ManualImportCandidate> candidates) =>
      _active()?.capability(CapabilityKind.queue)?.canImport(candidates) ??
      false;

  ActiveInstance? _active() {
    final active = ref
        .read(appServicesProvider)
        .registry
        .scope
        ?.instance(key.instanceId);
    return active != null && identical(active.context.http, key.client)
        ? active
        : null;
  }

  Future<Result<T, ServiceFailure>?> _read<C extends Capability, T>(
    CapabilityKind<C> kind,
    ServiceResult<T> Function(C provider) read,
  ) async {
    if (!ref.mounted) return null;
    final active = _active();
    final provider = active?.capability(kind);
    if (active == null || provider == null) return null;
    final log = ref.read(appServicesProvider).log;
    Result<T, ServiceFailure> result;
    if (active.instance.authFailed) {
      result = Err<T, ServiceFailure>(active.instance.authFailure);
    } else {
      try {
        result = await read(provider);
      } catch (error) {
        log.log(LogLevel.error, 'An import read failed (${error.runtimeType})');
        result = Err<T, ServiceFailure>(const MalformedResponse());
      }
    }
    return ref.mounted && _active() != null ? result : null;
  }

  ServiceResult<T> _send<T>(
    ServiceResult<T> Function(QueueProvider queue) send,
    String failed,
  ) async {
    final active = _active();
    final provider = active?.capability(CapabilityKind.queue);
    if (active == null || !active.isCurrent || provider == null) {
      return Err<T, ServiceFailure>(const Unreachable());
    }
    final log = ref.read(appServicesProvider).log;
    try {
      return await send(provider);
    } catch (error) {
      log.log(LogLevel.error, '$failed (${error.runtimeType})');
      return Err<T, ServiceFailure>(const OutcomeUnknown());
    }
  }

  void _change(String path, ImportFile Function(ImportFile file) change) {
    _files = [
      for (final file in _files ?? const <ImportFile>[])
        file.path == path ? change(file) : file,
    ];
    _publish();
  }

  void _publish() {
    if (!ref.mounted) return;
    final files = _files;
    state = ManualImportState(
      kind: _kind,
      canImport: _canImport,
      files: files == null ? null : List.unmodifiable(files),
      fetchedAt: _fetchedAt,
      failure: _failure,
      loading: _loading,
      choices: _choices,
      choicesFailure: _choicesFailure,
      items: _items,
      itemsFailure: _itemsFailure,
      children: {..._children},
      childFailures: {..._childFailures},
      releases: {..._releases},
      releaseFailures: {..._releaseFailures},
      bookFiles: {..._bookFiles},
      bookFileFailures: {..._bookFileFailures},
      albumFiles: {..._albumFiles},
      loss: _loss,
      lossUnchecked: _lossUnchecked,
      choosesEditions: _importEditions() != null,
      editionId: _editionId,
      editions: {..._editions},
      editionFailures: {..._editionFailures},
      sending: _sending,
      outcomeUnknown: _outcomeUnknown,
      command: _command,
      commandFailure: _commandFailure,
    );
  }
}
