import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/ui_localizations.dart';
import 'failure_message.dart';
import 'screen_messages.dart';

/// Sends one change to a server and tells the user how it went.
///
/// [action] is called exactly once for each call: a change is never retried or
/// queued here. Nothing stops a second call while the first is running, so the
/// caller must disable the control until the returned future completes.
///
/// Nothing is reported before it completes, and [acceptedMessage], localized by
/// the caller, only when the server has accepted it. It must not claim more
/// than that: "Search started", not "Movie found".
///
/// - [NotFound]: says the item is gone and calls [onGone].
/// - [OutcomeUnknown]: says so and calls [onRefresh], which loads the real
///   state from the server.
/// - Any other failure: says what happened.
///
/// [describeFailure] rewords the message of a failure, for example to name the
/// instance where several are changed at once.
///
/// A failure stays on screen until dismissed, and later outcomes wait behind
/// it. A success message passes on its own and gives way to a later outcome.
/// Both go when the user leaves the screen (see `ScreenMessages`); one that
/// arrives after the user has left is shown on the screen they are then on,
/// but for "no longer exists" of a caller that gave [onGone], which says that
/// for it [NotFound] means the item is gone: that is about the screen the user
/// has left, and means nothing on the one they are on. [onGone] is still
/// called. A caller without [onGone] may get [NotFound] for something else, such
/// as a missing endpoint, which the user must still be told.
///
/// The message is shown, and the callbacks are called, even if the screen that
/// started the action has been left, so the callbacks must not depend on it.
///
/// Returns the result, for what is specific to the caller, such as updating its
/// state or offering to open an item that already exists.
///
/// [context] must be below a `ScaffoldMessenger` that has a `Scaffold`.
Future<Result<T, ServiceFailure>> runAction<T>(
  BuildContext context, {
  required ServiceResult<T> Function() action,
  required String acceptedMessage,
  required VoidCallback onRefresh,
  VoidCallback? onGone,
  String Function(String message)? describeFailure,
}) async {
  // Taken before the wait, after which context may be unmounted.
  final messenger = ScaffoldMessenger.of(context);
  final started = unreadFailuresOf(messenger).round;
  final result = await action();

  // The messages of a screen are cleared as it is left: if that happened while
  // the server was answering, this one is about a screen that is gone.
  final left = unreadFailuresOf(messenger).round != started;
  final aboutLeftScreen =
      left &&
      onGone != null &&
      result is Err<T, ServiceFailure> &&
      result.error is NotFound;
  if (messenger.mounted && !aboutLeftScreen) {
    var message = switch (result) {
      Ok() => acceptedMessage,
      Err(error: NotFound()) => UiLocalizations.of(messenger.context).itemGone,
      Err(:final error) => failureMessage(messenger.context, error),
    };
    final failed = result is Err;
    if (failed) message = describeFailure?.call(message) ?? message;
    final maxHeight = MediaQuery.sizeOf(messenger.context).height / 3;
    // Only success messages may be cleared: while a failure is unread, this
    // outcome waits behind it.
    final unread = unreadFailuresOf(messenger);
    if (unread.count == 0) messenger.clearSnackBars();
    final snackBar = messenger.showSnackBar(
      SnackBar(
        // Server messages can be long.
        content: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SingleChildScrollView(
            // Not the screen's primary scroll view.
            primary: false,
            child: Text(message),
          ),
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
          // Not one that was cleared with the screen, already forgotten.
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
