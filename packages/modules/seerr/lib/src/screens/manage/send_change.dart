library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

Future<Result<T, ServiceFailure>> reportChange<T>(
  BuildContext context, {
  required Future<Result<T, ServiceFailure>> sending,
  required String accepted,
  required String unknown,
  required String Function(String reason) refused,
  String? Function(ServiceFailure failure)? explain,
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
    describeFailure: (message) => switch (failure) {
      OutcomeUnknown() => unknown,
      final failed? => explain?.call(failed) ?? refused(message),
      null => refused(message),
    },
    onRefresh: () {},
  );
}
