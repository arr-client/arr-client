import 'package:core/core.dart';

import '../search/add/add_draft.dart';
import 'import_match.dart';

sealed class FolderLookup {
  const FolderLookup();
}

final class LookupWaiting extends FolderLookup {
  const LookupWaiting();
}

final class LookupRunning extends FolderLookup {
  const LookupRunning();
}

final class LookupDone extends FolderLookup {
  const LookupDone(this.candidates);

  final List<AddCandidate> candidates;
}

final class LookupStopped extends FolderLookup {
  const LookupStopped();
}

final class LookupFailed extends FolderLookup {
  const LookupFailed(this.failure);

  final ServiceFailure failure;
}

sealed class FolderResult {
  const FolderResult();
}

final class ResultAdding extends FolderResult {
  const ResultAdding();
}

final class ResultAdded extends FolderResult {
  const ResultAdded(this.ref);

  final ItemRef ref;
}

final class ResultUnlisted extends FolderResult {
  const ResultUnlisted();
}

final class ResultFailed extends FolderResult {
  const ResultFailed(this.failure);

  final ServiceFailure failure;
}

final class ImportRow {
  const ImportRow({
    required this.folder,
    this.lookup = const LookupWaiting(),
    this.chosen,
    this.kind,
    this.chosenByUser = false,
    this.selected = false,
    this.needsChoice = false,
    this.result,
  });

  final UnmappedFolder folder;
  final FolderLookup lookup;
  final AddCandidate? chosen;
  final MatchKind? kind;
  final bool chosenByUser;
  final bool selected;
  final bool needsChoice;
  final FolderResult? result;

  List<AddCandidate> get candidates => switch (lookup) {
    LookupDone(:final candidates) => candidates,
    _ => const [],
  };

  bool get added => result is ResultAdded;

  bool get adding => result is ResultAdding;

  bool get settled =>
      lookup is LookupDone || lookup is LookupFailed || lookup is LookupStopped;

  bool get takenAlready => chosen != null && inLibrary(chosen!);

  bool get unlisted => result is ResultUnlisted;

  bool get canSelect =>
      chosen != null &&
      !takenAlready &&
      !added &&
      !adding &&
      !unlisted &&
      !needsChoice;

  ImportRow copy({
    FolderLookup? lookup,
    Object? chosen = _keep,
    Object? kind = _keep,
    bool? chosenByUser,
    bool? selected,
    bool? needsChoice,
    Object? result = _keep,
  }) => ImportRow(
    folder: folder,
    lookup: lookup ?? this.lookup,
    chosen: identical(chosen, _keep) ? this.chosen : chosen as AddCandidate?,
    kind: identical(kind, _keep) ? this.kind : kind as MatchKind?,
    chosenByUser: chosenByUser ?? this.chosenByUser,
    selected: selected ?? this.selected,
    needsChoice: needsChoice ?? this.needsChoice,
    result: identical(result, _keep) ? this.result : result as FolderResult?,
  );
}

const Object _keep = Object();

Set<String> duplicatePaths(List<ImportRow> rows) {
  final seen = <Object>{};
  final duplicates = <String>{};
  for (final row in rows) {
    final chosen = row.chosen;
    if (!row.selected || !row.canSelect || chosen == null) continue;
    final id = identityOf(chosen);
    if (id != null && !seen.add(id)) duplicates.add(row.folder.path);
  }
  return duplicates;
}

List<ImportRow> planned(List<ImportRow> rows) {
  final duplicates = duplicatePaths(rows);
  return [
    for (final row in rows)
      if (row.selected &&
          row.canSelect &&
          !duplicates.contains(row.folder.path))
        row,
  ];
}

sealed class ImportPhase {
  const ImportPhase();
}

final class ImportLoading extends ImportPhase {
  const ImportLoading();
}

final class ImportFailed extends ImportPhase {
  const ImportFailed(this.failure);

  final ServiceFailure failure;
}

final class ImportReady extends ImportPhase {
  const ImportReady({
    required this.options,
    required this.draft,
    required this.roots,
  });

  final AddOptions options;
  final AddDraft draft;
  final List<ImportRoot> roots;

  ImportRoot? get root =>
      roots.where((root) => root.id == draft.rootFolderId).firstOrNull;

  ImportReady withDraft(AddDraft draft) =>
      ImportReady(options: options, draft: draft, roots: roots);

  ImportReady withRoots(List<ImportRoot> roots) =>
      ImportReady(options: options, draft: draft, roots: roots);
}

final class ImportState {
  const ImportState({
    this.phase = const ImportLoading(),
    this.rows = const [],
    this.running = false,
    this.sent = 0,
    this.total = 0,
    this.selectionChanged = false,
  });

  final ImportPhase phase;
  final List<ImportRow> rows;
  final bool running;
  final int sent;
  final int total;
  final bool selectionChanged;

  int get matching => rows.where((row) => !row.settled).length;

  int get added => rows.where((row) => row.added).length;

  int get unlisted => rows.where((row) => row.unlisted).length;

  int get failed => rows.where((row) => row.result is ResultFailed).length;

  ImportState copy({
    ImportPhase? phase,
    List<ImportRow>? rows,
    bool? running,
    int? sent,
    int? total,
    bool? selectionChanged,
  }) => ImportState(
    phase: phase ?? this.phase,
    rows: rows ?? this.rows,
    running: running ?? this.running,
    sent: sent ?? this.sent,
    total: total ?? this.total,
    selectionChanged: selectionChanged ?? this.selectionChanged,
  );
}
