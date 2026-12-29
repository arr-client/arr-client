import 'package:core/core.dart';

import 'add_draft.dart';

sealed class AddTarget {
  const AddTarget();
}

final class TargetLoading extends AddTarget {
  const TargetLoading({this.checking = false});

  final bool checking;
}

final class TargetFailed extends AddTarget {
  const TargetFailed(this.failure, {this.after});

  final ServiceFailure failure;

  final ServiceFailure? after;
}

final class TargetHeld extends AddTarget {
  const TargetHeld(
    this.ref, {
    this.added = false,
    this.after,
    this.searchFailure,
  });

  final ItemRef ref;

  final bool added;

  final ServiceFailure? after;

  final ServiceFailure? searchFailure;
}

final class TargetReady extends AddTarget {
  const TargetReady({
    required this.candidate,
    required this.options,
    required this.draft,
    this.problem,
    this.remembered = false,
  });

  final AddCandidate candidate;
  final AddOptions options;
  final AddDraft draft;

  final ServiceFailure? problem;

  final bool remembered;

  TargetReady withDraft(AddDraft draft) => TargetReady(
    candidate: candidate,
    options: options,
    draft: draft,
    problem: problem,
    remembered: remembered,
  );
}

final class AddState {
  const AddState({this.selected, this.targets = const {}});

  final String? selected;

  final Map<String, AddTarget> targets;

  AddState copyWith({String? selected, Map<String, AddTarget>? targets}) =>
      AddState(
        selected: selected ?? this.selected,
        targets: targets ?? this.targets,
      );
}
