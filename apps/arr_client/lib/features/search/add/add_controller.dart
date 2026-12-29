library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../add_request.dart';
import 'add_draft.dart';
import 'add_sends.dart';
import 'add_state.dart';

List<(ActiveInstance, LookupProvider)> addTargets(
  ProfileScope? scope,
  MediaKind kind,
) => [
  if (scope != null)
    for (final (active, lookup) in scope.providers(CapabilityKind.lookup))
      if (lookup.itemKinds.contains(kind)) (active, lookup),
];

ItemRef? heldRef(AddCandidate candidate, String instanceId) => candidate
    .existingRefs
    .where((ref) => ref.instanceId == instanceId)
    .firstOrNull;

final addProvider = NotifierProvider.autoDispose
    .family<AddController, AddState, AddRequest>(AddController.new);

class AddController extends Notifier<AddState> {
  AddController(this.request);

  final AddRequest request;

  AddCandidate get _candidate => request.candidate;

  final _reads = <String, Object>{};

  final _clients = <String, Object>{};

  final _drafts = <String, AddDraft>{};

  final _sending = <String>{};

  @override
  AddState build() {
    ref.listen(scopeProvider, (_, scope) => _scopeChanged(scope));
    ref.listen(addSendsProvider, (before, now) {
      for (final key
          in before?.sending.difference(now.sending) ?? const <AddKey>{}) {
        final (id, _, _) = key;
        if (key == addKey(id, _candidate) &&
            !_sending.contains(id) &&
            state.targets.containsKey(id)) {
          _read(id);
        }
      }
    });
    final removals = ref
        .read(appServicesProvider)
        .cache
        .removals
        .listen(_removed);
    ref.onDispose(removals.cancel);
    scheduleMicrotask(_confirm);
    return const AddState();
  }

  void _removed(ItemRef gone) {
    if (!ref.mounted) return;
    if (state.targets[gone.instanceId] case TargetHeld(ref: final held)
        when held == gone) {
      _read(gone.instanceId);
    }
  }

  void _confirm() {
    if (!ref.mounted) return;
    final sent = ref.read(addSendsProvider).sent;
    for (final (active, _) in addTargets(
      ref.read(scopeProvider),
      _candidate.kind,
    )) {
      final id = active.instance.id;
      if ((sent.contains(addKey(id, _candidate)) ||
              heldRef(_candidate, id) != null) &&
          !state.targets.containsKey(id)) {
        _read(id);
      }
    }
  }

  void open() {
    final targets = [
      for (final (active, _) in addTargets(
        ref.read(scopeProvider),
        _candidate.kind,
      ))
        active.instance.id,
    ];
    final selected = state.selected;
    if (selected != null && targets.contains(selected) && !_known(selected)) {
      select(selected);
      return;
    }
    final first =
        targets.where((id) => !_known(id)).firstOrNull ??
        (targets.contains(selected) ? selected : targets.firstOrNull);
    if (first != null) select(first);
  }

  void select(String instanceId) {
    state = state.copyWith(selected: instanceId);
    switch (state.targets[instanceId]) {
      case null:
        _read(instanceId);
      case TargetFailed(:final after):
        _read(instanceId, problem: after);
      case TargetLoading() || TargetHeld() || TargetReady():
        break;
    }
  }

  void retry(String instanceId) {
    final target = state.targets[instanceId];
    _read(instanceId, problem: target is TargetFailed ? target.after : null);
  }

  void change(String instanceId, AddDraft draft) {
    if (state.targets[instanceId] case final TargetReady ready) {
      _set(instanceId, ready.withDraft(draft));
    }
  }

  Future<Result<AddedItem, ServiceFailure>?> submit(String instanceId) async {
    final ready = state.targets[instanceId];
    final (active, lookup) = _target(instanceId);
    if (ready is! TargetReady || active == null || lookup == null) return null;
    final choices = ready.draft.choices;
    if (choices == null) return null;

    final sends = ref.read(addSendsProvider.notifier);
    _sending.add(instanceId);
    _set(
      instanceId,
      TargetReady(
        candidate: ready.candidate,
        options: ready.options,
        draft: ready.draft,
        remembered: ready.remembered,
      ),
    );
    final result = await sends.send(active, lookup, ready.candidate, choices);
    if (!ref.mounted) return result;
    _sending.remove(instanceId);
    if (result == null || !active.isCurrent) return result;

    switch (result) {
      case Ok(:final value):
        _reads.remove(instanceId);
        _set(
          instanceId,
          TargetHeld(
            value.item,
            added: true,
            searchFailure: value.searchFailure,
          ),
        );
      case Err(error: final error && (Conflict() || OutcomeUnknown())):
        await _read(instanceId, problem: error, checking: true);
      case Err(error: final error && Validation()):
        await _read(instanceId, problem: error);
      case Err(:final error):
        _set(
          instanceId,
          TargetReady(
            candidate: ready.candidate,
            options: ready.options,
            draft: ready.draft,
            problem: error,
            remembered: ready.remembered,
          ),
        );
    }
    return result;
  }

  bool _known(String instanceId) => switch (state.targets[instanceId]) {
    TargetHeld() => true,
    TargetReady() => false,
    _ => heldRef(_candidate, instanceId) != null,
  };

  Future<void> _read(
    String instanceId, {
    ServiceFailure? problem,
    bool checking = false,
  }) async {
    final (active, lookup) = _target(instanceId);
    if (active == null || lookup == null) return;
    final read = _reads[instanceId] = Object();
    _clients[instanceId] = active.context.http;
    bool stale() =>
        !ref.mounted ||
        !identical(_reads[instanceId], read) ||
        !active.isCurrent;
    void fail(ServiceFailure failure) =>
        _set(instanceId, TargetFailed(failure, after: problem));

    final sent = ref
        .read(addSendsProvider)
        .sent
        .contains(addKey(instanceId, _candidate));
    final searched = heldRef(_candidate, instanceId) != null;
    _set(instanceId, TargetLoading(checking: checking));

    try {
      var candidate = _candidate;
      if (sent ||
          searched ||
          !candidate.sourceByInstance.containsKey(instanceId)) {
        final found = await lookup.find(candidate);
        if (stale()) return;
        switch (found) {
          case Err(:final error):
            fail(error);
            return;
          case Ok(:final value):
            if (heldRef(value, instanceId) case final held?) {
              _set(instanceId, TargetHeld(held, after: problem));
              return;
            }
            candidate = value;
        }
      }

      final answer = await lookup.addOptions(candidate.kind);
      if (stale()) return;
      switch (answer) {
        case Err(:final error):
          fail(error);
        case Ok(value: final options):
          final remembered = await _remembered(instanceId);
          if (stale()) return;
          _set(
            instanceId,
            TargetReady(
              candidate: candidate,
              options: options,
              draft:
                  _drafts[instanceId]?.fitting(options) ??
                  AddDraft.from(candidate.kind, options, remembered),
              problem: problem,
              remembered: remembered != null,
            ),
          );
      }
    } catch (error, stackTrace) {
      if (stale()) return;
      ref
          .read(appServicesProvider)
          .log
          .log(
            LogLevel.error,
            'A module failed to read (${error.runtimeType})',
            stackTrace: stackTrace,
          );
      fail(const MalformedResponse());
    }
  }

  Future<AddChoices?> _remembered(String instanceId) async {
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

  (ActiveInstance?, LookupProvider?) _target(String instanceId) {
    for (final (active, lookup) in addTargets(
      ref.read(scopeProvider),
      _candidate.kind,
    )) {
      if (active.instance.id == instanceId) return (active, lookup);
    }
    return (null, null);
  }

  void _set(String instanceId, AddTarget target) {
    if (target is TargetReady) _drafts[instanceId] = target.draft;
    state = state.copyWith(targets: {...state.targets, instanceId: target});
  }

  void _scopeChanged(ProfileScope? scope) {
    final gone = {
      for (final MapEntry(key: id, value: client) in _clients.entries)
        if (!identical(scope?.instance(id)?.context.http, client)) id,
    };
    for (final id in gone) {
      _clients.remove(id);
      _reads.remove(id);
      _sending.remove(id);
    }
    if (gone.isNotEmpty) {
      state = state.copyWith(
        targets: {
          for (final MapEntry(key: id, value: target) in state.targets.entries)
            if (!gone.contains(id)) id: target,
        },
      );
    }
    scheduleMicrotask(_confirm);
    final selected = state.selected;
    if (scope != null &&
        selected != null &&
        !state.targets.containsKey(selected)) {
      open();
    }
  }
}
