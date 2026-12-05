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

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({required this.source, super.key});

  final SeerrSource source;

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

enum _Change { approve, decline, retry, delete }

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  Future<void> _change(
    MediaRequest request,
    String name,
    _Change change,
  ) async {
    final strings = SeerrLocalizations.of(context);
    final source = widget.source;
    if (change == _Change.decline || change == _Change.delete) {
      final delete = change == _Change.delete;
      final requester = serverText(request.requestedBy.name);
      final confirmed = await showConfirmDialog(
        context,
        title: delete ? strings.deleteTitle : strings.declineTitle,
        target: [
          name,
          if (request.is4k) strings.variant4k,
          ?_seasonsOf(strings, request),
          if (requester != null) strings.requestedBy(requester),
        ].join(' · '),
        consequence: delete
            ? strings.deleteConsequence
            : strings.declineConsequence,
        confirmLabel: delete ? strings.deleteRequest : strings.declineRequest,
      );
      if (!confirmed || !mounted) return;
    }

    final requests = source.requests;
    final id = request.id;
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
    final source = widget.source;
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
        onChange: _change,
      ),
    );
  }
}

String? _seasonsOf(SeerrLocalizations strings, MediaRequest request) {
  if (request.seasons.isEmpty) return null;
  final seasons = [...request.seasons]..sort();
  return strings.seasonList(
    seasons.length,
    [for (final number in seasons) number == 0 ? strings.specials : '$number']
        .join(', '),
  );
}

class _RequestRow extends ConsumerWidget {
  const _RequestRow({
    required this.source,
    required this.listing,
    required this.request,
    required this.isStale,
    required this.onChange,
    super.key,
  });

  final SeerrSource source;
  final Listing<MediaRequest> listing;
  final MediaRequest request;
  final bool isStale;

  final Future<void> Function(MediaRequest request, String name, _Change change)
  onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final title = listing.titles[request.titleRef];
    final name =
        title?.title ??
        strings.unnamedTitle(
          mediaTypeLabel(strings, request.titleRef.mediaType),
          '${request.titleRef.tmdbId}',
        );
    final user = listing.user;
    final sending =
        ref.watch(manageSendsProvider)[(
          instanceId: source.instanceId,
          kind: ChangeKind.request,
          target: request.id,
        )] ==
        SendMark.sending;

    Widget button(_Change change, String label) => TextButton(
      onPressed: isStale || sending
          ? null
          : () => unawaited(onChange(request, name, change)),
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

    final requester = serverText(request.requestedBy.name);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: InkWell(
              onTap: () => unawaited(
                context.push<void>(
                  ModuleRoute(
                    instanceId: source.instanceId,
                    path: titleRefPath(titlePattern, request.titleRef),
                  ).location,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (title != null) ...[
                    TitlePoster(
                      title: title,
                      artwork: source.artwork,
                      width: 56,
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: theme.textTheme.titleMedium),
                        Text(
                          [
                            mediaTypeLabel(strings, request.titleRef.mediaType),
                            if (title?.year case final year?) '$year',
                            if (request.is4k) strings.variant4k,
                          ].join(' · '),
                        ),
                        if (_seasonsOf(strings, request) case final seasons?)
                          Text(seasons),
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
