/// Telling the user how a change went.
library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

/// Waits for [sending] and says how it went: [accepted], or [unknown] where it
/// may or may not have arrived, or [refused] with the reason, which is a full
/// sentence.
Future<Result<T, ServiceFailure>> reportChange<T>(
  BuildContext context, {
  required Future<Result<T, ServiceFailure>> sending,
  required String accepted,
  required String unknown,
  required String Function(String reason) refused,
}) {
  ServiceFailure? failure;
  Result<T, ServiceFailure> note(Result<T, ServiceFailure> result) {
    if (result case Err(:final error)) failure = error;
    return result;
  }

  return runAction<T>(
    context,
    action: () => sending.then(note),
    acceptedMessage: accepted,
    describeFailure: (message) =>
        failure is OutcomeUnknown ? unknown : refused(message),
    // The lists are read again whatever the answer.
    onRefresh: () {},
  );
}
