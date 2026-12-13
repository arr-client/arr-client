library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';

class RequestLook {
  const RequestLook(this.state, this.icon, this.word);

  final ItemState state;

  final IconData icon;

  final String word;

  StateTone tone(BuildContext context) => state.tone(context);
}

RequestLook? requestLook(
  SeerrLocalizations strings,
  RequestStatus? status,
  Availability availability, {
  bool forTitle = false,
  bool fetching = false,
}) {
  RequestLook declined() =>
      RequestLook(ItemState.missing, Icons.block, strings.stateDeclined);
  RequestLook failed() =>
      RequestLook(ItemState.missing, Icons.error_outline, strings.stateFailed);
  RequestLook removed() => RequestLook(
    ItemState.unmonitored,
    Icons.delete_outline,
    strings.stateRemoved,
  );
  RequestLook blocklisted() =>
      RequestLook(ItemState.unmonitored, Icons.block, strings.stateBlocklisted);
  RequestLook waiting() => RequestLook(
    ItemState.needsAttention,
    Icons.schedule,
    strings.stateWaiting,
  );
  RequestLook approved() => fetching
      ? RequestLook(
          ItemState.downloading,
          Icons.downloading,
          strings.stateFetching,
        )
      : RequestLook(
          ItemState.downloading,
          Icons.thumb_up_outlined,
          strings.stateApproved,
        );
  RequestLook available(String word) =>
      RequestLook(ItemState.downloaded, Icons.check_circle, word);
  RequestLook partly() => RequestLook(
    ItemState.partial,
    Icons.incomplete_circle,
    strings.statePartly,
  );

  final there =
      availability == Availability.available ||
      availability == Availability.partial;
  if (!(forTitle && there)) {
    if (status == RequestStatus.declined) return declined();
    if (status == RequestStatus.failed) return failed();
  }
  if (availability == Availability.deleted) return removed();
  if (availability == Availability.blocklisted) return blocklisted();
  switch (status) {
    case RequestStatus.pending:
      return waiting();
    case RequestStatus.approved:
      return switch (availability) {
        Availability.available => available(strings.stateAvailable),
        Availability.partial => partly(),
        _ => approved(),
      };
    case RequestStatus.completed:
      return availability == Availability.partial
          ? partly()
          : available(strings.stateCompleted);
    case RequestStatus.declined || RequestStatus.failed:
      return availability == Availability.available
          ? available(strings.stateAvailable)
          : partly();
    case RequestStatus.unknown || null:
      final known = switch (availability) {
        Availability.available => available(strings.stateAvailable),
        Availability.partial => partly(),
        Availability.processing => approved(),
        Availability.pending => waiting(),
        _ => null,
      };
      if (known != null || status == null) return known;
      return RequestLook(
        ItemState.unmonitored,
        Icons.help_outline,
        strings.stateUnknown,
      );
  }
}

String? newestRequestNote(
  SeerrLocalizations strings,
  RequestStatus? status,
  Availability availability,
) {
  if (availability != Availability.available &&
      availability != Availability.partial) {
    return null;
  }
  return switch (status) {
    RequestStatus.declined => strings.newestRequestDeclined,
    RequestStatus.failed => strings.newestRequestFailed,
    _ => null,
  };
}

bool isFetching(RequestStatus status, Availability availability) =>
    status == RequestStatus.approved &&
    switch (availability) {
      Availability.available ||
      Availability.deleted ||
      Availability.blocklisted => false,
      _ => true,
    };

class RequestStateChip extends StatelessWidget {
  const RequestStateChip(this.look, {this.is4k = false, super.key});

  final RequestLook look;

  final bool is4k;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    return StateChip(
      tone: look.tone(context),
      icon: look.icon,
      text: is4k ? strings.in4k(look.word) : look.word,
    );
  }
}
