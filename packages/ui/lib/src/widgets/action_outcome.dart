import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'failure_message.dart';
import 'screen_messages.dart';

Future<Result<T, ServiceFailure>> runAction<T>(
  BuildContext context, {
  required ServiceResult<T> Function() action,
  required String acceptedMessage,
  required VoidCallback onRefresh,
  VoidCallback? onGone,
  String Function(String message)? describeFailure,
  String Function(T value)? describeAccepted,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final started = unreadFailuresOf(messenger).round;
  final result = await action();

  final left = unreadFailuresOf(messenger).round != started;
  final aboutLeftScreen =
      left &&
      onGone != null &&
      result is Err<T, ServiceFailure> &&
      result.error is NotFound;
  if (messenger.mounted && !aboutLeftScreen) {
    var message = switch (result) {
      Ok(:final value) => describeAccepted?.call(value) ?? acceptedMessage,
      Err(error: NotFound()) => UiLocalizations.of(messenger.context).itemGone,
      Err(:final error) => failureMessage(messenger.context, error),
    };
    final failed = result is Err;
    if (failed) message = describeFailure?.call(message) ?? message;
    final maxHeight = MediaQuery.sizeOf(messenger.context).height / 3;
    final unread = unreadFailuresOf(messenger);
    if (unread.count == 0) messenger.clearSnackBars();
    final snackBar = messenger.showSnackBar(
      SnackBar(
        content: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(primary: false, child: Text(message)),
        ),
        persist: failed,
        showCloseIcon: failed,
      ),
    );
    if (failed) {
      unread.count++;
      final round = unread.round;
      unawaited(
        snackBar.closed.then((_) {
          if (unread.round == round && unread.count > 0) unread.count--;
        }),
      );
    }
  }

  switch (result) {
    case Err(error: NotFound()):
      onGone?.call();
    case Err(error: OutcomeUnknown()):
      onRefresh();
    case Ok() || Err():
      break;
  }
  return result;
}
