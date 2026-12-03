/// What the manual import of one download reads and sends.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../queue/queue_controller.dart';
import 'import_file.dart';

/// How long after an answer the import's command is asked for again
/// (research R11).
const importCommandPollInterval = Duration(seconds: 2);

/// One download of one instance. An edited instance has another client, so
/// that nothing read or chosen through the old one is sent through the new.
typedef ManualImportKey = ({String instanceId, Object client, QueueItem item});

/// The manual import of one download, while its screen is open.
final manualImportProvider = NotifierProvider.autoDispose
    .family<ManualImportController, ManualImportState, ManualImportKey>(
      ManualImportController.new,
    );

/// What the files of an import are matched to.
enum ImportKind {
  /// A movie.
  movie,

  /// A series and episodes.
  series,

  /// An artist, an album and tracks.
  music,

  /// An author and a book.
  book,
}

/// What the files of [instance] are matched to. Null if this app cannot import
/// for it.
ImportKind? importKind(ActiveInstance instance) =>
    switch (instance.capability(CapabilityKind.library)?.itemKind) {
      MediaKind.movie => ImportKind.movie,
      MediaKind.series => ImportKind.series,
      MediaKind.artist => ImportKind.music,
      MediaKind.author => ImportKind.book,
      _ => null,
    };

/// An album and a release of it.
typedef ImportReleaseKey = (int albumId, int releaseId);

/// The release the server chose for [candidate], if it chose one.
ImportReleaseKey? importReleaseKey(ManualImportCandidate candidate) =>
    switch ((candidate.albumId, candidate.albumReleaseId)) {
      (final album?, final release?) => (album, release),
      _ => null,
    };

bool _canImportNothing(List<ManualImportCandidate> candidates) => false;

/// What is known of a download's files and of an import of them.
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
    this.sending = false,
    this.outcomeUnknown = false,
    this.command,
    this.commandFailure,
  });

  /// What the files are matched to.
  final ImportKind kind;

  /// What the service says of whether candidates can be imported.
  final bool Function(List<ManualImportCandidate> candidates) canImport;

  /// The files as last read, with the user's corrections; null if no read has
  /// succeeded.
  final List<ImportFile>? files;

  /// When [files] was read.
  final DateTime? fetchedAt;

  /// Why reading the files last failed; null if it succeeded.
  final ServiceFailure? failure;

  /// Whether the files are being read.
  final bool loading;

  final ImportChoices? choices;
  final ServiceFailure? choicesFailure;

  /// The movies, series, artists or authors of the library; null until read.
  final List<LibraryItem>? items;
  final ServiceFailure? itemsFailure;

  /// The episodes, albums or books of the series, artists or authors that
  /// were needed, by their id.
  final Map<int, List<LibraryItem>> children;
  final Map<int, ServiceFailure> childFailures;

  /// The releases that were needed, with their tracks.
  final Map<ImportReleaseKey, ImportRelease> releases;
  final Map<ImportReleaseKey, ServiceFailure> releaseFailures;

  /// How many files each book that was needed has, of any edition, by its id.
  final Map<int, int> bookFiles;
  final Map<int, ServiceFailure> bookFileFailures;

  /// Whether an import is being sent.
  final bool sending;

  /// Whether an import was sent of which it is not known whether the server
  /// received it.
  final bool outcomeUnknown;

  /// The command of the accepted import, as last read.
  final Command? command;

  /// Why [command] could not be read again.
  final ServiceFailure? commandFailure;

  /// Whether an accepted import has not finished, as far as is known.
  bool get commandRunning => !(command?.isFinished ?? true);

  /// Whether the files shown may no longer be what the server has.
  bool get isStale => failure != null;

  /// Whether a correction or an import may be made.
  bool get canChange => !loading && !isStale && !sending && !commandRunning;

  /// The item that [ref] names, if it was read.
  LibraryItem? item(ItemRef ref) =>
      items?.where((item) => item.ref == ref).firstOrNull;

  /// The episode [id] of [series], if it was read.
  Episode? episode(ItemRef series, int id) => child(series, id) as Episode?;

  /// The episode, album or book [id] of [parent], if it was read.
  LibraryItem? child(ItemRef parent, int id) => children[parent.remoteId]
      ?.where((child) => child.ref.remoteId == id)
      .firstOrNull;

  /// The release of [candidate], if it was read.
  ImportRelease? releaseOf(ManualImportCandidate candidate) =>
      releases[importReleaseKey(candidate)];

  /// The tracks [candidate] can be matched to, if they were read.
  List<ImportTrack>? tracksOf(ManualImportCandidate candidate) =>
      releaseOf(candidate)?.tracks;

  /// The track [id] of [candidate]'s release, if it was read.
  ImportTrack? track(ManualImportCandidate candidate, int id) =>
      tracksOf(candidate)?.where((track) => track.id == id).firstOrNull;

  /// Whether [candidate] says enough to be imported, in words the user has
  /// seen: its movie; its series and episodes; its artist, album and tracks;
  /// or its author and book.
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
      // What it would delete is part of what is shown.
      ImportKind.book =>
        _named(match, candidate.bookId) &&
            bookFiles.containsKey(candidate.bookId),
    };
    return named && canImport([candidate]);
  }

  bool _named(ItemRef parent, int? id) =>
      id != null && child(parent, id) != null;

  /// Whether each file marked can be imported, but not all of them together.
  bool get selectionConflicts {
    final selected = [
      for (final file in files ?? const <ImportFile>[])
        if (file.selected) file.candidate,
    ];
    return selected.isNotEmpty &&
        selected.every(isReady) &&
        !canImport(selected);
  }

  /// Whether [file] can be marked together with the others, without being
  /// looked at on its own.
  bool isReadyUnrejected(ImportFile file) =>
      !file.isRejected && isReady(file.candidate);

  /// The files marked for import, if every one of them can be imported now;
  /// otherwise none.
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

/// Reads the files of a download, has corrections evaluated and sends an
/// import. No write is ever sent a second time.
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
  var _sending = false;
  var _outcomeUnknown = false;
  Command? _command;
  ServiceFailure? _commandFailure;
  Timer? _timer;
  var _foreground = true;
  var _readingCommand = false;

  /// Counts the reads of the files, so that what belongs to an older one is
  /// dropped.
  var _generation = 0;

  /// Counts the times the children, releases and books' files were forgotten,
  /// so that a read begun before is dropped.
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
    // Not at once: there is no state to change until this returns.
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(reload());
    });
    return ManualImportState(kind: _kind);
  }

  /// Reads the files, and whatever else is still missing, from the server.
  /// Corrections and the selection are those of what was read before, and go
  /// with it.
  Future<void> reload() async {
    if (!ref.mounted) return;
    final generation = ++_generation;
    _loading = true;
    _childFailures.clear();
    _releaseFailures.clear();
    _bookFileFailures.clear();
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
        // An import or the server may have changed them.
        _children.clear();
        _childFailures.clear();
        _readingChildren.clear();
        _releases.clear();
        _releaseFailures.clear();
        _readingReleases.clear();
        _bookFiles.clear();
        _bookFileFailures.clear();
        _readingBookFiles.clear();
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

  /// Reads again at the user's request what could not be read. After a
  /// rejected sign-in this also has the instance try again.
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
    // The files and their corrections stay.
    _childFailures.clear();
    _releaseFailures.clear();
    _bookFileFailures.clear();
    _publish();
    unawaited(_readChoices());
    unawaited(_readItems());
    _readMatches();
  }

  /// Marks the file at [path] for import, or not.
  void select(String path, bool selected) => _change(
    path,
    (file) => file.withSelected(selected && state.isReady(file.candidate)),
  );

  /// Marks every file that can be imported and that the server did not reject,
  /// or none.
  void selectAll(bool selected) {
    _files = [
      for (final file in _files ?? const <ImportFile>[])
        file.withSelected(selected && state.isReadyUnrejected(file)),
    ];
    _publish();
  }

  /// Applies a correction and, once the file has all the server needs, has the
  /// server evaluate it. If it cannot, the correction stays.
  ///
  /// Chosen tracks are not evaluated, as the server's own web interface does
  /// not: Lidarr would answer with the tracks it identifies instead. A file
  /// whose artist, author, album, book or tracks change is no longer selected.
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
    // What an album's or book's file deletes follows from its match.
    final rematched = albums && !_sameMatch(before.candidate, candidate);
    // The server fails on a file without its movie, series or episodes.
    final complete =
        trackIds == null &&
        candidate.matchedRef != null &&
        (!needsEpisodes || candidate.episodeIds.isNotEmpty);
    final generation = _generation;
    // Kept until the server says otherwise.
    final earlier = before.candidate.rejections.isNotEmpty
        ? before.candidate.rejections
        : before.earlierRejections;
    // A file that lost its episodes cannot stay selected.
    _change(
      path,
      (file) => ImportFile(
        candidate,
        // Its episodes may still be on the way.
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
        return ImportFile(
          candidate,
          selected: file.selected,
          unchecked: true,
          earlierRejections: earlier,
          checkFailure: switch (result) {
            Err(:final error) => error,
            Ok() => const MalformedResponse(),
          },
        );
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

  static bool _sameMatch(ManualImportCandidate a, ManualImportCandidate b) =>
      a.matchedRef == b.matchedRef &&
      a.albumId == b.albumId &&
      a.bookId == b.bookId &&
      _sameIds(a.trackIds, b.trackIds);

  static bool _sameIds(List<int> a, List<int> b) =>
      a.length == b.length && a.toSet().containsAll(b);

  /// Whether the server's [answer] replaced something [sent] named. What it
  /// only added is no replacement.
  static bool _overruled(
    ManualImportCandidate sent,
    ManualImportCandidate answer,
  ) =>
      answer.matchedRef != sent.matchedRef ||
      (sent.albumId != null && answer.albumId != sent.albumId) ||
      (sent.bookId != null && answer.bookId != sent.bookId) ||
      (sent.trackIds.isNotEmpty && !_sameIds(sent.trackIds, answer.trackIds));

  /// Sends the import of [candidates], once.
  ServiceResult<Command> importFiles(
    List<ManualImportCandidate> candidates,
  ) async {
    if (!state.canChange) return const Err(Unreachable());
    final queue = ref.read(queueProvider.notifier);
    _sending = true;
    _outcomeUnknown = false;
    _command = null;
    _commandFailure = null;
    _publish();
    final result = await _send(
      (provider) => provider.importFiles(candidates),
      'A manual import failed',
    );
    // The queue may be gone with the profile, and then reads nothing.
    unawaited(queue.refresh(key.instanceId));
    if (!ref.mounted) return result;
    _sending = false;
    switch (result) {
      case Ok(:final value):
        _command = value;
        // So that the same files are not sent again by mistake.
        _files = [
          for (final file in _files ?? const <ImportFile>[])
            file.withSelected(false),
        ];
      case Err(error: OutcomeUnknown()):
        _outcomeUnknown = true;
      case Err():
        break;
    }
    _publish();
    if (result case Ok(:final value)) {
      if (value.isFinished) {
        unawaited(reload());
      } else {
        _schedule();
      }
    }
    return result;
  }

  /// Reads the command again at the user's request, after that failed.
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
    // Without a way to follow it, how it ends is not known.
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
      // The server forgets finished commands.
      case Err(error: NotFound()):
        _command = _lost(command);
      case Err(:final error):
        _commandFailure = error;
    }
    _publish();
    if (_command?.isFinished ?? false) {
      unawaited(ref.read(queueProvider.notifier).refresh(key.instanceId));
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

  /// Choices read before stay where reading them again fails.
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

  /// Reads the episodes, albums, books, releases and books' files of what the
  /// files are matched to, where they are not yet known.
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
      final book = candidate.bookId;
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

  /// A book's files of every edition, all of which an import deletes. The
  /// statistics of a book count those of its monitored edition only.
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

  /// Episodes by season and number, albums and books by title.
  static int _inOrder(LibraryItem a, LibraryItem b) {
    if (a is Episode && b is Episode) {
      final bySeason = a.seasonNumber.compareTo(b.seasonNumber);
      return bySeason != 0
          ? bySeason
          : a.episodeNumber.compareTo(b.episodeNumber);
    }
    return a.sortTitle.toLowerCase().compareTo(b.sortTitle.toLowerCase());
  }

  /// What the service says of [candidates]; no while it cannot be asked.
  bool _canImport(List<ManualImportCandidate> candidates) =>
      _active()?.capability(CapabilityKind.queue)?.canImport(candidates) ??
      false;

  /// The instance, while it is still the one this was made for.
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

  /// One read, or null if there is no answer to show.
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
        // The type only: the text of an error may quote an address or a secret.
        log.log(LogLevel.error, 'An import read failed (${error.runtimeType})');
        result = Err<T, ServiceFailure>(const MalformedResponse());
      }
    }
    return ref.mounted && _active() != null ? result : null;
  }

  /// One write, sent once.
  ServiceResult<T> _send<T>(
    ServiceResult<T> Function(QueueProvider queue) send,
    String failed,
  ) async {
    final active = _active();
    final provider = active?.capability(CapabilityKind.queue);
    // Nothing is sent for what has been edited, removed or switched away from.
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
      sending: _sending,
      outcomeUnknown: _outcomeUnknown,
      command: _command,
      commandFailure: _commandFailure,
    );
  }
}
