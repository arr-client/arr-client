import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../l10n/generated/seerr_localizations.dart';
import '../../routes.dart';
import '../labels.dart';
import '../request_look.dart';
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
  final _asking = <int>{};

  Future<void> _change(
    MediaRequest request,
    String name,
    _Change change,
  ) async {
    if (!_asking.add(request.id)) return;
    try {
      await _ask(request, name, change);
    } finally {
      _asking.remove(request.id);
    }
  }

  Future<void> _ask(MediaRequest request, String name, _Change change) async {
    final strings = SeerrLocalizations.of(context);
    final source = widget.source;
    final series = request.titleRef.mediaType == DiscoveryMediaType.series;
    final requester = serverText(request.requestedBy.name);
    final target = [
      name,
      if (request.is4k) strings.variant4k,
      ?_seasonsOf(strings, request),
      if (requester != null) strings.requestedBy(requester),
    ].join(' · ');
    final String title;
    final String consequence;
    final String confirmLabel;
    switch (change) {
      case _Change.approve:
        title = strings.approveTitle;
        consequence = series
            ? strings.approveSendsSonarr(name)
            : strings.approveSendsRadarr(name);
        confirmLabel = strings.approveAndSend;
      case _Change.retry:
        title = strings.retryTitle;
        consequence = series
            ? strings.retrySendsSonarr(name)
            : strings.retrySendsRadarr(name);
        confirmLabel = strings.retryAndSend;
      case _Change.decline:
        title = strings.declineTitle;
        consequence = strings.declineConsequence;
        confirmLabel = strings.declineRequest;
      case _Change.delete:
        title = strings.deleteTitle;
        consequence = strings.deleteConsequence;
        confirmLabel = strings.deleteRequest;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: title,
      target: target,
      consequence: consequence,
      confirmLabel: confirmLabel,
      destructive: change == _Change.decline || change == _Change.delete,
    );
    if (!confirmed || !mounted) return;

    if (change != _Change.delete) {
      final expected = change == _Change.retry
          ? RequestStatus.failed
          : RequestStatus.pending;
      final refusal = await _recheck(request.id, name, expected, change);
      if (!mounted) return;
      if (refusal != null) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(content: Text(refusal)));
        return;
      }
    }

    final requests = source.requests;
    final id = request.id;
    final sending = ref.read(manageSendsProvider.notifier).send<Object?>(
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
    final result = await sending;
    if (!mounted) return;
    final readBack = switch (result) {
      Err(error: Conflict() || OutcomeUnknown()) => await _readBack(id),
      _ => null,
    };
    if (!mounted) return;
    await reportChange<Object?>(
      context,
      sending: Future.value(result),
      accepted: switch (result) {
        Ok(value: final RequestStatus status) => _answered(
          strings,
          change,
          status,
          name,
          series,
        ),
        _ => strings.deleted(name),
      },
      unknown: [strings.changeUnknown(name), ?readBack].join(' '),
      refused: (reason) => strings.changeRefused(name, reason),
      explain: (failure) => switch (failure) {
        Conflict() => [
          change == _Change.retry
              ? strings.requestNotFailed(name)
              : strings.requestNotWaiting(name),
          ?readBack,
        ].join(' '),
        NotFound() => strings.requestGone(name),
        Forbidden() => strings.requestNotAllowed(name),
        _ => null,
      },
    );
  }

  RequestStatus? _promised(_Change change) => switch (change) {
    _Change.approve || _Change.retry => RequestStatus.approved,
    _Change.decline => RequestStatus.declined,
    _Change.delete => null,
  };

  String _answered(
    SeerrLocalizations strings,
    _Change change,
    RequestStatus status,
    String name,
    bool series,
  ) {
    if (status == _promised(change)) {
      return switch (change) {
        _Change.approve =>
          series
              ? strings.approvedSentSonarr(name)
              : strings.approvedSentRadarr(name),
        _Change.retry =>
          series
              ? strings.retriedSentSonarr(name)
              : strings.retriedSentRadarr(name),
        _Change.decline || _Change.delete => strings.declined(name),
      };
    }
    return switch (requestStatusLabel(strings, status)) {
      final label? => strings.answerStatus(name, label),
      null => strings.answerStatusUnknown(name),
    };
  }

  Future<String?> _recheck(
    int id,
    String name,
    RequestStatus expected,
    _Change change,
  ) async {
    final strings = SeerrLocalizations.of(context);
    final found = await _reread(id);
    return switch (found) {
      _Unread() => strings.askNotChecked(name),
      _Missing() => strings.requestGone(name),
      _Found(:final status) when status == expected => null,
      _Found(:final status) => [
        change == _Change.retry
            ? strings.requestNotFailed(name)
            : strings.requestNotWaiting(name),
        ?_statusSentence(strings, status),
      ].join(' '),
    };
  }

  Future<String> _readBack(int id) async {
    final strings = SeerrLocalizations.of(context);
    return switch (await _reread(id)) {
      _Unread() => strings.readBackFailed,
      _Missing() => strings.readBackGone,
      _Found(:final status) =>
        _statusSentence(strings, status) ?? strings.readBackFailed,
    };
  }

  String? _statusSentence(SeerrLocalizations strings, RequestStatus status) =>
      switch (requestStatusLabel(strings, status)) {
        final label? => strings.readBackStatus(label),
        null => null,
      };

  Future<_Read> _reread(int id) async {
    final provider = requestListProvider(widget.source);
    await ref.read(provider.notifier).reload();
    if (!mounted) return const _Unread();
    final state = ref.read(provider);
    if (state is! ViewData<Listing<MediaRequest>> || state.staleness != null) {
      return const _Unread();
    }
    for (final item in state.value.items) {
      if (item.id == id) return _Found(item.status);
    }
    return const _Missing();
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

sealed class _Read {
  const _Read();
}

final class _Unread extends _Read {
  const _Unread();
}

final class _Missing extends _Read {
  const _Missing();
}

final class _Found extends _Read {
  const _Found(this.status);

  final RequestStatus status;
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
    final look = requestLook(strings, request.status, request.availability);
    final tone = look?.tone(context);
    final series = request.titleRef.mediaType == DiscoveryMediaType.series;
    final fetching = isFetching(request.status, request.availability);
    final first = request.fetches.isEmpty ? null : request.fetches.first;
    final progress = first == null
        ? null
        : [
            if (first.fraction case final fraction?)
              strings.fetchPercent((fraction * 100).round()),
            if (first.timeLeft case final left?)
              strings.fetchTimeLeft(formatDuration(context, left)),
            if (first.status case final status?) strings.fetchStatus(status),
          ].join(' · ');
    final decided = request.decidedBy;
    final decidedName = serverText(decided?.name);
    final decidedWhen = request.updatedAt;
    final decision =
        decidedName != null &&
            decidedWhen != null &&
            (request.status == RequestStatus.declined ||
                request.status == RequestStatus.approved)
        ? (request.status == RequestStatus.declined
              ? strings.declinedBy
              : strings.approvedBy)(
            decidedName,
            formatDay(context, decidedWhen),
          )
        : null;
    final created = request.createdAt;

    Widget card(Widget child) {
      if (tone == null || look == null) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: child,
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: StateAccent(
          state: look.state,
          child: ColoredBox(
            color: tone.container,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: tone.onContainer),
                child: child,
              ),
            ),
          ),
        ),
      );
    }

    return card(
      Column(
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
                        if (look != null) RequestStateChip(look),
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
                        if (created != null)
                          Text(
                            strings.requestedOn(formatDay(context, created)),
                          ),
                        if (decision != null) Text(decision),
                        if (fetching && progress == null)
                          IconLine(
                            Icons.hourglass_empty,
                            series
                                ? strings.waitingForSonarr
                                : strings.waitingForRadarr,
                          ),
                        if (fetching && progress != null && progress.isNotEmpty)
                          IconLine(Icons.downloading, progress),
                        if (fetching && first?.fraction != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: LinearProgressIndicator(
                              value: first!.fraction,
                              color: tone?.accent,
                              backgroundColor: tone?.accent.withValues(
                                alpha: 0.25,
                              ),
                              semanticsLabel: progress,
                            ),
                          ),
                        if (look == null)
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
