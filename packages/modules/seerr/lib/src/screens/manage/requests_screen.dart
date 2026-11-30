import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../l10n/generated/seerr_localizations.dart';
import '../../routes.dart';
import '../labels.dart';
import '../request_sends.dart';
import '../seerr_source.dart';
import '../title_parts.dart';
import 'list_controllers.dart';
import 'listing_controller.dart';
import 'manage_changes.dart';
import 'manage_parts.dart';
import 'manage_rules.dart';
import 'send_change.dart';

/// The requests of one instance, each with what the user may do about it: spec
/// story 9, scenario 4.
///
/// It must be below a Riverpod `ProviderScope`.
class RequestsScreen extends ConsumerWidget {
  /// Creates the screen of [source].
  const RequestsScreen({required this.source, super.key});

  /// The instance's.
  final SeerrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(requestListProvider(source));
    return ListingScaffold<MediaRequest>(
      title: strings.requestsTitle,
      state: state,
      controller: ref.read(requestListProvider(source).notifier),
      emptyMessage: strings.requestsNone,
      row: (listing, request, {required isStale}) => _RequestRow(
        key: ValueKey(request.id),
        source: source,
        listing: listing,
        request: request,
        isStale: isStale,
      ),
    );
  }
}

/// What can be done about a request.
enum _Change { approve, decline, retry, delete }

class _RequestRow extends ConsumerStatefulWidget {
  const _RequestRow({
    required this.source,
    required this.listing,
    required this.request,
    required this.isStale,
    super.key,
  });

  final SeerrSource source;
  final Listing<MediaRequest> listing;
  final MediaRequest request;
  final bool isStale;

  @override
  ConsumerState<_RequestRow> createState() => _RequestRowState();
}

class _RequestRowState extends ConsumerState<_RequestRow> {
  DiscoveryTitle? get _title => widget.listing.titles[widget.request.titleRef];

  // Names the title, also where it could not be read.
  String _name(SeerrLocalizations strings) =>
      _title?.title ??
      strings.unnamedTitle(
        mediaTypeLabel(strings, widget.request.titleRef.mediaType),
        '${widget.request.titleRef.tmdbId}',
      );

  Future<void> _change(_Change change) async {
    final strings = SeerrLocalizations.of(context);
    final source = widget.source;
    final request = widget.request;
    final name = _name(strings);
    // What cannot be taken back is confirmed first.
    if (change == _Change.decline || change == _Change.delete) {
      final delete = change == _Change.delete;
      final requester = serverText(request.requestedBy.name);
      final confirmed = await showConfirmDialog(
        context,
        title: delete ? strings.deleteTitle : strings.declineTitle,
        target: [
          name,
          if (request.is4k) strings.variant4k,
          if (requester != null) strings.requestedBy(requester),
        ].join(' · '),
        consequence: delete
            ? strings.deleteConsequence
            : strings.declineConsequence,
        confirmLabel: delete ? strings.deleteRequest : strings.declineRequest,
      );
      // An edit of the instance takes the screen from under the dialog.
      if (!confirmed || !mounted) return;
    }

    final requests = source.requests;
    final id = request.id;
    // Null while another change of this request is on its way.
    final sending = ref.read(manageSendsProvider.notifier).send<void>(
      source,
      ChangeKind.request,
      id,
      switch (change) {
        _Change.approve => () => requests.approve(id),
        _Change.decline => () => requests.decline(id),
        _Change.retry => () => requests.retry(id),
        _Change.delete => () => requests.delete(id),
      },
      title: request.titleRef,
    );
    if (sending == null) return;
    await reportChange<void>(
      context,
      sending: sending,
      accepted: switch (change) {
        _Change.approve => strings.approved(name),
        _Change.decline => strings.declined(name),
        _Change.retry => strings.retried(name),
        _Change.delete => strings.deleted(name),
      },
      unknown: strings.changeUnknown(name),
      refused: (reason) => strings.changeRefused(name, reason),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final request = widget.request;
    final title = _title;
    final user = widget.listing.user;
    final sending =
        ref.watch(manageSendsProvider)[(
          instanceId: widget.source.instanceId,
          kind: ChangeKind.request,
          target: request.id,
        )] ==
        SendMark.sending;

    Widget button(_Change change, String label) => TextButton(
      onPressed: widget.isStale || sending
          ? null
          : () => unawaited(_change(change)),
      child: Text(label),
    );
    final actions = [
      if (user != null) ...[
        if (mayDecide(request, user)) ...[
          button(_Change.approve, strings.approve),
          button(_Change.decline, strings.decline),
        ],
        if (mayRetry(request, user))
          button(_Change.retry, strings.retryRequest),
        if (request.canBeDeletedBy(user))
          button(_Change.delete, strings.delete),
      ],
    ];

    final seasons = [...request.seasons]..sort();
    final requester = serverText(request.requestedBy.name);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => unawaited(
              context.push<void>(
                ModuleRoute(
                  instanceId: widget.source.instanceId,
                  path: titleRefPath(titlePattern, request.titleRef),
                ).location,
              ),
            ),
            child: MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null) ...[
                    TitlePoster(
                      title: title,
                      artwork: widget.source.artwork,
                      width: 56,
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _name(strings),
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          [
                            mediaTypeLabel(strings, request.titleRef.mediaType),
                            if (title?.year case final year?) '$year',
                            if (request.is4k) strings.variant4k,
                          ].join(' · '),
                        ),
                        if (seasons.isNotEmpty)
                          Text(
                            strings.seasonList(
                              seasons.length,
                              [
                                for (final number in seasons)
                                  number == 0 ? strings.specials : '$number',
                              ].join(', '),
                            ),
                          ),
                        if (requester != null)
                          Text(strings.requestedBy(requester)),
                        if (requestStatusLabel(strings, request.status)
                            case final status?)
                          IconLine(Icons.assignment_outlined, status),
                        IconLine(
                          availabilityIcon(request.availability),
                          availabilityLabel(strings, request.availability),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (sending)
            LinearProgressIndicator(semanticsLabel: strings.changeSending),
          if (actions.isNotEmpty)
            Wrap(alignment: WrapAlignment.end, spacing: 8, children: actions),
        ],
      ),
    );
  }
}
