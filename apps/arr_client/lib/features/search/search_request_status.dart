/// What a request service says of one result, and the ways to it.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'search_requests.dart';

/// One request service's part of a result: whether each variant is there, how
/// its requests stand and, where the identity may, the way to request it.
class SearchRequestStatus extends ConsumerStatefulWidget {
  const SearchRequestStatus({
    required this.instance,
    required this.discovery,
    required this.found,
    required this.showsName,
    required this.offersDetails,
    super.key,
  });

  /// The request service.
  final ActiveInstance instance;

  /// Its titles.
  final DiscoveryProvider discovery;

  /// The title as the search found it.
  final DiscoveryTitle found;

  /// Whether to say which service this is, where there are several.
  final bool showsName;

  /// Whether to offer the service's screen of the title, where the result
  /// itself leads elsewhere.
  final bool offersDetails;

  @override
  ConsumerState<SearchRequestStatus> createState() =>
      _SearchRequestStatusState();
}

class _SearchRequestStatusState extends ConsumerState<SearchRequestStatus> {
  RequestKey get _key => (
    widget.discovery,
    DiscoveryRef(
      mediaType: widget.found.mediaType,
      tmdbId: widget.found.tmdbId,
    ),
  );

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(SearchRequestStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    _start();
  }

  // Not while the tree is being built.
  void _start() => scheduleMicrotask(_follow);

  void _follow() {
    if (!mounted) return;
    final notifier = ref.read(searchRequestsProvider.notifier);
    if (widget.instance.capability(CapabilityKind.request)
        case final requests?) {
      notifier.follow(widget.discovery, requests);
    }
    // Only a title the server has a record of can have been requested.
    if (widget.found.mediaId != null) notifier.readOnce(_key);
  }

  void _open(ModuleRoute route) => unawaited(
    openRequestScreen(
      context,
      ref.read(searchRequestsProvider.notifier),
      route.location,
      _key,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final key = _key;
    final read = ref.watch(searchRequestsProvider.select((all) => all[key]));
    final title = read?.title ?? widget.found;
    final permissions = widget.instance.permissions;
    final has4k = title.shows4k(permissions);
    final requests = widget.instance.capability(CapabilityKind.request);

    // Nothing is offered before it is known how a title's requests stand, and
    // nothing can be pressed while what is shown may be out of date.
    final known = read?.title != null || widget.found.mediaId == null;
    final failed = read?.failed ?? false;
    final reading = (read?.reading ?? false) || (read == null && !known);
    final sending = read?.sending ?? false;
    final current = known && !reading && !failed && !sending;

    Widget? request({required bool is4k}) {
      if (requests == null ||
          !known ||
          title.requestBlock(permissions, is4k: is4k) != null) {
        return null;
      }
      return OutlinedButton(
        onPressed: current
            ? () => _open(requests.requestRoute(title, is4k: is4k))
            : null,
        child: Text(is4k ? strings.searchRequest4k : strings.searchRequest),
      );
    }

    final actions = [
      ?request(is4k: false),
      if (has4k) ?request(is4k: true),
      if (widget.offersDetails)
        TextButton(
          onPressed: () => _open(widget.discovery.detailRoute(title)),
          child: Text(
            strings.searchRequestDetails(widget.instance.instance.name),
          ),
        ),
      if (failed)
        TextButton(
          onPressed: () =>
              unawaited(ref.read(searchRequestsProvider.notifier).read(key)),
          child: Text(UiLocalizations.of(context).retry),
        ),
    ];

    final status = _requestLabel(strings, title.requestStatus);
    final status4k = _requestLabel(strings, title.requestStatus4k);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.showsName)
                Text(
                  widget.instance.instance.name,
                  style: theme.textTheme.titleSmall,
                ),
              _Line(
                _availabilityIcon(title.availability),
                _availabilityLabel(strings, title.availability),
              ),
              if (status != null) _Line(Icons.assignment_outlined, status),
              if (has4k)
                _Line(
                  _availabilityIcon(title.availability4k),
                  strings.search4k(
                    _availabilityLabel(strings, title.availability4k),
                  ),
                ),
              if (status4k != null)
                _Line(Icons.assignment_outlined, strings.search4k(status4k)),
              if (failed)
                _Line(Icons.error_outline, strings.searchRequestUnread),
            ],
          ),
        ),
        if (reading || sending)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: LinearProgressIndicator(
              semanticsLabel: sending
                  ? strings.searchRequestSending
                  : strings.searchRequestReading,
            ),
          ),
        if (actions.isNotEmpty) Wrap(spacing: 8, children: actions),
      ],
    );
  }
}

/// An icon with the words it stands beside, which say the same.
class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: MediaQuery.textScalerOf(context).scale(16),
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

String _availabilityLabel(
  AppLocalizations strings,
  Availability availability,
) => switch (availability) {
  Availability.unknown => strings.searchAvailabilityNone,
  Availability.pending => strings.searchAvailabilityPending,
  Availability.processing => strings.searchAvailabilityProcessing,
  Availability.partial => strings.searchAvailabilityPartial,
  Availability.available => strings.searchAvailabilityAvailable,
  Availability.blocklisted => strings.searchAvailabilityBlocklisted,
  Availability.deleted => strings.searchAvailabilityDeleted,
};

IconData _availabilityIcon(Availability availability) => switch (availability) {
  Availability.unknown => Icons.remove_circle_outline,
  Availability.pending => Icons.schedule,
  Availability.processing => Icons.downloading,
  Availability.partial => Icons.timelapse,
  Availability.available => Icons.check_circle_outline,
  Availability.blocklisted => Icons.block,
  Availability.deleted => Icons.delete_outline,
};

/// Null where there is no request, or its status is one the app does not know.
String? _requestLabel(AppLocalizations strings, RequestStatus? status) =>
    switch (status) {
      RequestStatus.pending => strings.searchRequestPending,
      RequestStatus.approved => strings.searchRequestApproved,
      RequestStatus.declined => strings.searchRequestDeclined,
      RequestStatus.failed => strings.searchRequestFailed,
      RequestStatus.completed => strings.searchRequestCompleted,
      RequestStatus.unknown || null => null,
    };
