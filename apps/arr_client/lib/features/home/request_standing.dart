import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

typedef RequestStanding = ({ItemState state, IconData icon, String word});

RequestStanding? requestStanding(
  AppLocalizations strings,
  MediaRequest request,
) {
  final status = request.status;
  final availability = request.availability;
  RequestStanding declined() => (
    state: ItemState.missing,
    icon: Icons.block,
    word: strings.homeRequestDeclined,
  );
  RequestStanding failed() => (
    state: ItemState.missing,
    icon: Icons.error_outline,
    word: strings.homeRequestFailed,
  );
  RequestStanding waiting() => (
    state: ItemState.needsAttention,
    icon: Icons.schedule,
    word: strings.homeRequestPending,
  );
  RequestStanding approved() => request.fetches.isNotEmpty
      ? (
          state: ItemState.downloading,
          icon: Icons.downloading,
          word: strings.homeRequestFetching,
        )
      : (
          state: ItemState.downloading,
          icon: Icons.thumb_up_outlined,
          word: strings.homeRequestApproved,
        );
  RequestStanding available(String word) =>
      (state: ItemState.downloaded, icon: Icons.check_circle, word: word);
  RequestStanding partly() => (
    state: ItemState.partial,
    icon: Icons.incomplete_circle,
    word: strings.homeRequestPartial,
  );

  if (status == RequestStatus.declined) return declined();
  if (status == RequestStatus.failed) return failed();
  if (availability == Availability.deleted) {
    return (
      state: ItemState.unmonitored,
      icon: Icons.delete_outline,
      word: strings.homeRequestRemoved,
    );
  }
  if (availability == Availability.blocklisted) {
    return (
      state: ItemState.unmonitored,
      icon: Icons.block,
      word: strings.homeRequestBlocklisted,
    );
  }
  switch (status) {
    case RequestStatus.pending:
      return waiting();
    case RequestStatus.approved:
      return switch (availability) {
        Availability.available => available(strings.homeRequestAvailable),
        Availability.partial => partly(),
        _ => approved(),
      };
    case RequestStatus.completed:
      return availability == Availability.partial
          ? partly()
          : available(strings.homeRequestCompleted);
    case RequestStatus.declined || RequestStatus.failed:
      return null;
    case RequestStatus.unknown:
      return switch (availability) {
        Availability.available => available(strings.homeRequestAvailable),
        Availability.partial => partly(),
        Availability.processing => approved(),
        Availability.pending => waiting(),
        _ => (
          state: ItemState.unmonitored,
          icon: Icons.help_outline,
          word: strings.homeRequestUnknown,
        ),
      };
  }
}
