library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../search/add/add_draft.dart';
import 'import_match.dart';
import 'import_state.dart';

(ActiveInstance, ExistingImport)? importTarget(
  ProfileScope? scope,
  String instanceId,
) {
  final active = scope?.instance(instanceId);
  if (active == null) return null;
  return switch (active.capability(CapabilityKind.lookup)) {
    final ExistingImport provider => (active, provider),
    _ => null,
  };
}

MediaKind? importKind(ProfileScope? scope, String instanceId) =>
    importTarget(scope, instanceId)?.$2.itemKinds.firstOrNull;

final importProvider = NotifierProvider.autoDispose
    .family<ImportController, ImportState, String>(ImportController.new);

class ImportController extends Notifier<ImportState> {
  ImportController(this.instanceId);

  final String instanceId;

  var _generation = 0;

  @override
  ImportState build() {
    ref.listen(scopeProvider, (_, scope) {
      if (importTarget(scope, instanceId) == null) _generation++;
    });
    scheduleMicrotask(load);
    return const ImportState();
  }

  Future<void> load() async {
    final target = importTarget(ref.read(scopeProvider), instanceId);
    if (target == null) {
      state = const ImportState(phase: ImportFailed(NotFound()));
      return;
    }
    final (active, provider) = target;
    final generation = ++_generation;
    state = const ImportState();
    try {
      final roots = await provider.importRoots();
      if (_stale(generation, active)) return;
      final kind = provider.itemKinds.first;
      final options = await provider.addOptions(kind);
      if (_stale(generation, active)) return;
      switch ((roots, options)) {
        case (Err(:final error), _) || (_, Err(:final error)):
          state = ImportState(phase: ImportFailed(error));
        case (Ok(value: final roots), Ok(value: final options)):
          final remembered = await _remembered();
          if (_stale(generation, active)) return;
          final draft = AddDraft.from(
            kind,
            options,
            remembered,
          ).withSearchNow(false).withSearchForCutoffUnmet(false);
          final ready = ImportReady(
            options: options,
            draft: draft,
            roots: roots,
          );
          state = ImportState(phase: ready, rows: _rowsOf(ready.root));
          unawaited(_lookUp(generation));
      }
    } catch (error, stackTrace) {
      if (_stale(generation, active)) return;
      ref
          .read(appServicesProvider)
          .log
          .log(
            LogLevel.error,
            'The import list failed to load (${error.runtimeType})',
            stackTrace: stackTrace,
          );
      state = const ImportState(phase: ImportFailed(MalformedResponse()));
    }
  }

  Future<AddChoices?> _remembered() async {
    final services = ref.read(appServicesProvider);
    try {
      return await services.preferences.lastAddChoices(instanceId);
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'The add choices could not be read (${error.runtimeType})',
      );
      return null;
    }
  }

  bool _stale(int generation, ActiveInstance active) =>
      !ref.mounted || generation != _generation || !active.isCurrent;

  List<ImportRow> _rowsOf(ImportRoot? root) => [
    for (final folder in [...?root?.folders]..sort(_byName))
      ImportRow(folder: folder),
  ];

  static int _byName(UnmappedFolder a, UnmappedFolder b) {
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.path.compareTo(b.path);
  }

  void change(AddDraft draft) {
    final phase = state.phase;
    if (phase is! ImportReady || state.running) return;
    final rootChanged = draft.rootFolderId != phase.draft.rootFolderId;
    final ready = phase.withDraft(draft);
    if (!rootChanged) {
      state = state.copy(phase: ready);
      return;
    }
    final generation = ++_generation;
    state = state.copy(phase: ready, rows: _rowsOf(ready.root));
    unawaited(_lookUp(generation));
  }

  Future<void> _lookUp(int generation) async {
    while (true) {
      final target = importTarget(ref.read(scopeProvider), instanceId);
      if (target == null || !ref.mounted || generation != _generation) return;
      final (active, provider) = target;
      final next = state.rows
          .where((row) => row.lookup is LookupWaiting)
          .firstOrNull;
      if (next == null) return;
      final path = next.folder.path;
      _update(path, (row) => row.copy(lookup: const LookupRunning()));
      Result<List<AddCandidate>, ServiceFailure> answer;
      try {
        answer = await provider.lookup(next.folder.name);
      } catch (error) {
        answer = const Err<List<AddCandidate>, ServiceFailure>(
          MalformedResponse(),
        );
      }
      if (_stale(generation, active)) return;
      switch (answer) {
        case Ok(:final value):
          final clearOnly = !provider.itemKinds.contains(MediaKind.series);
          final found = _ofKind(provider, value);
          final (:best, :kind) = bestMatch(
            next.folder.name,
            found,
            unclearIsGuess: clearOnly,
          );
          _update(
            path,
            (row) => row.copy(
              lookup: LookupDone(found),
              chosen: best,
              kind: kind,
              needsChoice: kind == MatchKind.guess && best != null && clearOnly,
              selected: kind == MatchKind.exact && !inLibrary(best!),
            ),
          );
        case Err(:final error):
          _update(path, (row) => row.copy(lookup: LookupFailed(error)));
      }
    }
  }

  static List<AddCandidate> _ofKind(
    ExistingImport provider,
    List<AddCandidate> candidates,
  ) {
    final kind = provider.itemKinds.first;
    return [
      for (final candidate in candidates)
        if (candidate.kind == kind) candidate,
    ];
  }

  void _update(String path, ImportRow Function(ImportRow row) change) {
    state = state.copy(
      rows: [
        for (final row in state.rows)
          if (row.folder.path == path) change(row) else row,
      ],
    );
  }

  void stopLookups() {
    _generation++;
    state = state.copy(
      rows: [
        for (final row in state.rows)
          if (row.lookup is LookupWaiting || row.lookup is LookupRunning)
            row.copy(lookup: const LookupStopped())
          else
            row,
      ],
    );
  }

  Future<void> retryLookup(String path) async {
    if (state.running) return;
    _update(
      path,
      (row) => row.copy(
        lookup: const LookupWaiting(),
        chosen: null,
        kind: null,
        chosenByUser: false,
        needsChoice: false,
        selected: false,
      ),
    );
    unawaited(_lookUp(_generation));
  }

  ServiceResult<List<AddCandidate>> search(String term) async {
    final target = importTarget(ref.read(scopeProvider), instanceId);
    if (target == null) return const Err(NotFound());
    try {
      return switch (await target.$2.lookup(term)) {
        Ok(:final value) => Ok(_ofKind(target.$2, value)),
        final failed => failed,
      };
    } catch (error) {
      return const Err(MalformedResponse());
    }
  }

  void choose(String path, AddCandidate candidate) {
    if (state.running) return;
    state = state.copy(selectionChanged: false);
    _update(
      path,
      (row) => row.copy(
        chosen: candidate,
        kind: MatchKind.exact,
        chosenByUser: true,
        needsChoice: false,
        selected: !inLibrary(candidate),
        result: null,
      ),
    );
  }

  void toggle(String path, {required bool selected}) {
    if (state.running) return;
    state = state.copy(selectionChanged: false);
    _update(path, (row) => row.copy(selected: selected && row.canSelect));
  }

  void selectMatched() {
    if (state.running) return;
    state = state.copy(
      selectionChanged: false,
      rows: [
        for (final row in state.rows)
          row.copy(
            selected:
                row.canSelect && (row.kind == MatchKind.exact || row.selected),
          ),
      ],
    );
  }

  void selectFailed() {
    if (state.running) return;
    state = state.copy(
      selectionChanged: false,
      rows: [
        for (final row in state.rows)
          row.copy(selected: row.result is ResultFailed),
      ],
    );
  }

  void clearSelection() {
    if (state.running) return;
    state = state.copy(
      selectionChanged: false,
      rows: [for (final row in state.rows) row.copy(selected: false)],
    );
  }

  Future<void> addSelected({required int confirmedCount}) async {
    final phase = state.phase;
    if (phase is! ImportReady || state.running) return;
    final target = importTarget(ref.read(scopeProvider), instanceId);
    final choices = phase.draft.choices;
    final plan = planned(state.rows);
    if (target == null || choices == null || plan.isEmpty) return;
    if (plan.length != confirmedCount) {
      state = state.copy(selectionChanged: true);
      return;
    }
    final (active, provider) = target;
    state = state.copy(
      running: true,
      sent: 0,
      total: plan.length,
      selectionChanged: false,
    );
    final unknown = <String>{};
    for (final row in plan) {
      if (!ref.mounted || !active.isCurrent) break;
      final path = row.folder.path;
      _update(path, (row) => row.copy(result: const ResultAdding()));
      Result<ItemRef, ServiceFailure> answer;
      try {
        answer = await provider.addExisting(row.chosen!, choices, row.folder);
      } catch (error, stackTrace) {
        ref
            .read(appServicesProvider)
            .log
            .log(
              LogLevel.error,
              'Adding failed (${error.runtimeType})',
              stackTrace: stackTrace,
            );
        answer = const Err(OutcomeUnknown());
      }
      if (!ref.mounted) return;
      if (answer case Err(error: OutcomeUnknown())) unknown.add(path);
      _update(
        path,
        (row) => switch (answer) {
          Ok(:final value) => row.copy(
            result: ResultAdded(value),
            selected: false,
          ),
          Err(:final error) => row.copy(result: ResultFailed(error)),
        },
      );
      state = state.copy(sent: state.sent + 1);
    }
    if (ref.mounted && active.isCurrent && unknown.isNotEmpty) {
      await _confirm(provider, active, unknown);
    }
    if (ref.mounted) state = state.copy(running: false);
  }

  Future<void> _confirm(
    ExistingImport provider,
    ActiveInstance active,
    Set<String> paths,
  ) async {
    Result<List<ImportRoot>, ServiceFailure> answer;
    try {
      answer = await provider.importRoots();
    } catch (error) {
      return;
    }
    if (!ref.mounted || !active.isCurrent) return;
    if (answer case Ok(value: final roots)) {
      final listed = {
        for (final root in roots)
          for (final folder in root.folders) folder.path,
      };
      final phase = state.phase;
      state = state.copy(
        phase: phase is ImportReady ? phase.withRoots(roots) : phase,
        rows: [
          for (final row in state.rows)
            if (paths.contains(row.folder.path) &&
                !listed.contains(row.folder.path))
              row.copy(result: const ResultUnlisted(), selected: false)
            else
              row,
        ],
      );
    }
  }
}
