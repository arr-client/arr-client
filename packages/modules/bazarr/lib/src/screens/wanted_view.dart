library;

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

const searchTitleLimit = 10;

const searchRequestLimit = 20;

enum WantedKind { missing, extrasOnly, none }

WantedKind missingKindOf(List<SubtitleLanguage> missing) {
  if (missing.isEmpty) return WantedKind.none;
  return missing.any((language) => !language.forced && !language.hi)
      ? WantedKind.missing
      : WantedKind.extrasOnly;
}

WantedKind wantedKindOf(SubtitleWant want) => missingKindOf(want.missing);

int requestCount(Iterable<SubtitleWant> wants) =>
    wants.fold(0, (count, want) => count + want.missing.length);

bool canAdd(Iterable<SubtitleWant> selected, SubtitleWant want) =>
    selected.length < searchTitleLimit &&
    want.missing.isNotEmpty &&
    requestCount(selected) + want.missing.length <= searchRequestLimit;

bool nothingSent(ServiceFailure failure) => switch (failure) {
  Validation() ||
  AuthFailed() ||
  Forbidden() ||
  DnsFailure() ||
  CertificateUntrusted() ||
  CertificateChanged() ||
  WrongService() ||
  HostRejected() ||
  UnsupportedVersion() ||
  WritesRefused() ||
  PermissionDenied() ||
  NotReady() => true,
  Unreachable(:final connectionFailed) => connectionFailed,
  ProxyInterception() ||
  Redirected() ||
  RenamingRefused() ||
  PartlyDeleted() ||
  NotFound() ||
  Conflict() ||
  ServerError() ||
  MalformedResponse() ||
  OutcomeUnknown() => false,
};

enum SearchOutcome {
  waiting,
  sending,
  requested,
  refused,
  noAnswer,
  notSent,
  stopped,
  leftOut,
}

final class SearchStep {
  SearchStep(this.want, this.language, {this.outcome = SearchOutcome.waiting});

  final SubtitleWant want;

  final SubtitleLanguage language;

  SearchOutcome outcome;

  ServiceFailure? failure;
}

final class SearchRun extends ChangeNotifier {
  SearchRun(this.steps);

  final List<SearchStep> steps;

  var done = false;

  var stopped = false;

  var userStopped = false;

  void stop() {
    if (done || userStopped) return;
    userStopped = true;
    notifyListeners();
  }

  int count(SearchOutcome outcome) =>
      steps.where((step) => step.outcome == outcome).length;

  bool get leftUnsent =>
      count(SearchOutcome.notSent) + count(SearchOutcome.stopped) > 0;

  int get answered => steps
      .where(
        (step) =>
            step.outcome != SearchOutcome.waiting &&
            step.outcome != SearchOutcome.sending,
      )
      .length;

  Future<void> run(
    Future<Result<void, ServiceFailure>>? Function(SearchStep step) send,
  ) async {
    for (final step in steps) {
      if (step.outcome == SearchOutcome.leftOut) continue;
      if (stopped) {
        step.outcome = SearchOutcome.notSent;
        continue;
      }
      if (userStopped) {
        step.outcome = SearchOutcome.stopped;
        continue;
      }
      final sending = send(step);
      if (sending == null) {
        step.outcome = SearchOutcome.leftOut;
        continue;
      }
      step.outcome = SearchOutcome.sending;
      notifyListeners();
      final result = await sending;
      switch (result) {
        case Ok():
          step.outcome = SearchOutcome.requested;
        case Err(error: Validation()):
          step.outcome = SearchOutcome.refused;
        case Err(:final error) when nothingSent(error):
          step.outcome = SearchOutcome.notSent;
          step.failure = error;
          stopped = true;
        case Err(:final error):
          step.outcome = SearchOutcome.noAnswer;
          step.failure = error;
          stopped = true;
      }
      notifyListeners();
    }
    done = true;
    notifyListeners();
  }
}

List<SearchStep> planSearch(
  Iterable<SubtitleWant> wants, {
  required bool Function(SubtitleMedia media) held,
}) => [
  for (final want in wants)
    for (final language in want.missing)
      SearchStep(
        want,
        language,
        outcome: held(want.media)
            ? SearchOutcome.leftOut
            : SearchOutcome.waiting,
      ),
];
