import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/destinations.dart';
import '../adapters/seasons.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'destination_choice.dart';
import 'destinations_controller.dart';
import 'labels.dart';
import 'request_rules.dart';
import 'request_sends.dart';
import 'request_summary.dart';
import 'safe_text.dart';
import 'seasons_controller.dart';
import 'seerr_source.dart';
import 'title_controller.dart';
import 'title_facts.dart';
import 'title_parts.dart';

int? newestOpenSeason(List<SeasonChoice> seasons) {
  int? newest;
  for (final season in seasons) {
    if (season.isOpen && (newest == null || season.number > newest)) {
      newest = season.number;
    }
  }
  return newest;
}

String? seasonAiringLine(
  BuildContext context,
  SeerrLocalizations strings,
  DateTime? airDate,
  DateTime now,
) {
  if (airDate == null) return null;
  final day = DateTime(airDate.year, airDate.month, airDate.day);
  final today = DateTime(now.year, now.month, now.day);
  final material = MaterialLocalizations.of(context);
  return day.isAfter(today)
      ? strings.seasonAirs(material.formatMonthYear(day))
      : material.formatYear(day);
}

class RequestScreen extends ConsumerStatefulWidget {
  const RequestScreen({
    required this.source,
    required this.wanted,
    required this.is4k,
    super.key,
  });

  final SeerrSource source;

  final DiscoveryRef wanted;

  final bool is4k;

  @override
  ConsumerState<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends ConsumerState<RequestScreen> {
  final _chosen = <int>{};

  int? _serverId;

  int? _profileId;

  TitleKey get _key => (widget.source, widget.wanted);

  SeasonsKey get _seasonsKey =>
      (source: widget.source, tmdbId: widget.wanted.tmdbId, is4k: widget.is4k);

  SendKey get _sendKey => (
    instanceId: widget.source.instanceId,
    title: widget.wanted,
    is4k: widget.is4k,
  );

  DestinationsKey _destinationsKey(DiscoveryMediaType type) =>
      (source: widget.source, type: type, is4k: widget.is4k);

  Future<void> _refresh() async {
    ref.invalidate(seasonsProvider(_seasonsKey));
    ref.invalidate(destinationsProvider);
    await ref.read(titleProvider(_key).notifier).refresh();
  }

  Future<void> _send(
    DiscoveryTitle title,
    List<int> seasons,
    Destination? destination,
  ) async {
    final strings = SeerrLocalizations.of(context);
    final sends = ref.read(requestSendsProvider.notifier);
    final arrival = arrivalOf(
      title,
      is4k: widget.is4k,
      before: sends.seenBefore(_sendKey),
      userId: switch (ref.read(titleProvider(_key))) {
        ViewData(:final value) => value.user?.id,
        _ => null,
      },
    );
    if (ref.read(requestSendsProvider)[_sendKey] == SendMark.unknown &&
        arrival == null) {
      final confirmed = await showConfirmDialog(
        context,
        title: strings.sendAgainTitle,
        target: title.title,
        consequence: strings.sendUnknown,
        confirmLabel: strings.sendAgain,
        destructive: false,
      );
      if (!confirmed || !mounted) return;
    }

    final sending = sends.send(
      widget.source,
      title,
      is4k: widget.is4k,
      seasons: seasons,
      destination: destination,
      seen: {for (final request in title.requests) request.id},
    );
    if (sending == null) return;
    final route = ModalRoute.of(context);
    ServiceFailure? failure;
    final result = await runAction<MediaRequest>(
      context,
      action: () async {
        final result = await sending;
        if (result case Err(:final error)) failure = error;
        return result;
      },
      acceptedMessage: strings.requestSentUnclear(title.title),
      describeAccepted: (request) => _accepted(strings, title, request),
      describeFailure: (message) => switch (failure) {
        OutcomeUnknown() => strings.requestOutcomeUnknown(title.title),
        Conflict() => strings.requestExists(title.title),
        Validation(:final messages) => switch (hostFreeText(
          messages.join(' '),
        )) {
          final reason? => strings.requestRefused(title.title, reason),
          null => strings.requestNotSent(
            title.title,
            failureMessage(context, const Validation([])),
          ),
        },
        ServerError(:final statusCode) => strings.requestNotSent(
          title.title,
          failureMessage(context, ServerError(statusCode: statusCode)),
        ),
        _ => strings.requestNotSent(title.title, message),
      },
      onRefresh: () {},
    );
    if (result is Ok && mounted && (route?.isCurrent ?? false)) {
      await Navigator.maybePop(context);
    }
  }

  static String _accepted(
    SeerrLocalizations strings,
    DiscoveryTitle title,
    MediaRequest request,
  ) {
    final name = title.title;
    final movie = title.mediaType == DiscoveryMediaType.movie;
    return switch (request.status) {
      RequestStatus.pending => strings.requestSentWaiting(name),
      RequestStatus.approved
          when request.availability == Availability.processing =>
        strings.requestSentProcessing(name),
      RequestStatus.approved =>
        movie
            ? strings.requestSentApprovedMovie(name)
            : strings.requestSentApprovedSeries(name),
      _ => strings.requestSentUnclear(name),
    };
  }

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(titleProvider(_key));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.is4k ? strings.request4k : strings.request),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: () => unawaited(_refresh()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: StateScaffold<TitlePage>(
          state: state,
          itemId: widget.wanted,
          onRetry: () => unawaited(_refresh()),
          builder: (context, page, {required isStale}) =>
              _form(context, page, isStale: isStale),
        ),
      ),
    );
  }

  Widget _form(BuildContext context, TitlePage page, {required bool isStale}) {
    final strings = SeerrLocalizations.of(context);
    final title = page.title;
    final user = page.user;
    final isSeries = title.mediaType == DiscoveryMediaType.series;
    final block = user == null
        ? null
        : requestBlock(title, user, is4k: widget.is4k);
    final offered = user != null && block == null;
    final mark = ref.watch(requestSendsProvider)[_sendKey];
    final arrival = mark == SendMark.unknown
        ? arrivalOf(
            title,
            is4k: widget.is4k,
            before: ref
                .read(requestSendsProvider.notifier)
                .seenBefore(_sendKey),
            userId: user?.id,
          )
        : null;
    final arrivalStatus = requestStatusLabel(strings, arrival?.status);
    final arrived = switch ((arrival, arrivalStatus)) {
      (final shown?, final status?) => switch (shown.owner) {
        ArrivalOwner.own => strings.requestArrived(title.title, status),
        ArrivalOwner.unknown => strings.requestShown(title.title, status),
      },
      _ => null,
    };

    final seasons = offered && isSeries
        ? ref.watch(seasonsProvider(_seasonsKey))
        : null;
    final choices = switch (seasons?.value) {
      Ok(:final value) => value,
      _ => null,
    };
    final open = [
      for (final season in choices?.seasons ?? const <SeasonChoice>[])
        if (season.isOpen) season.number,
    ];
    final selected = choices?.mayChoose ?? true
        ? [
            for (final number in open)
              if (_chosen.contains(number)) number,
          ]
        : open;
    final mayChoose =
        offered &&
        user.permissions.contains(ServicePermission.chooseDestination);
    final destinations = mayChoose
        ? ref.watch(destinationsProvider(_destinationsKey(title.mediaType)))
        : null;
    final servers = switch (destinations?.value) {
      Ok(:final value) => value,
      _ => const <DestinationServer>[],
    };
    final destination = destinationOf(
      servers,
      serverId: _serverId,
      profileId: _profileId,
    );
    final ready =
        (!isSeries || selected.isNotEmpty && !(seasons?.isLoading ?? true)) &&
        !(destinations?.isLoading ?? false);

    final usage = switch (title.mediaType) {
      DiscoveryMediaType.movie => user?.quota?.movies,
      DiscoveryMediaType.series => user?.quota?.series,
    };

    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        padding: EdgeInsets.symmetric(
          horizontal: pageMargin(context),
          vertical: screenMargin(constraints.maxWidth),
        ),
        children: [
          TitleHeader(
            title: title.title,
            backdrop: switch (page.facts.backdrop) {
              final picture? => artworkImageOf(
                context,
                widget.source.artwork,
                picture,
              ),
              null => null,
            },
            poster: TitlePoster(
              title: title,
              artwork: widget.source.artwork,
              width: TitleHeader.posterWidth,
            ),
            factLine: titleFacts(strings, title),
            rating: switch (title.rating) {
              final rating? => strings.titleRating(rating),
              null => null,
            },
            chips: [if (widget.is4k) const FourKChip()],
            compact: true,
          ),
          if (page.userFailure case final failure?) ...[
            const SizedBox(height: 16),
            Text(strings.permissionsUnread),
            Text(failureMessage(context, failure)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => unawaited(_refresh()),
                child: Text(UiLocalizations.of(context).retry),
              ),
            ),
          ],
          if (arrived case final arrived?) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ExcludeSemantics(
                    child: Icon(Icons.check_circle_outline),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(arrived)),
                ],
              ),
            ),
          ],
          if (block case final block?
              when arrived == null || block != RequestBlock.requested) ...[
            const SizedBox(height: 16),
            RequestBlockNote(title: title, block: block, is4k: widget.is4k),
          ],
          if (offered) ...[
            if (seasons != null) ..._seasons(context, seasons, open),
            if (destinations != null)
              ..._destinations(context, destinations, servers, title),
            if (usage != null)
              RequestQuotaNote(usage: usage, chosen: selected.length),
            const SizedBox(height: 16),
            Text(
              requestPlanLine(
                strings,
                title.requestPlan(user.permissions, is4k: widget.is4k),
              ),
            ),
            if (mark == SendMark.unknown && arrived == null) ...[
              const SizedBox(height: 16),
              Semantics(liveRegion: true, child: Text(strings.sendUnknown)),
            ],
            if (choices == null || open.isNotEmpty) ...[
              const SizedBox(height: 24),
              FilledButton(
                onPressed: isStale || !ready || mark == SendMark.sending
                    ? null
                    : () => unawaited(
                        _send(
                          title,
                          isSeries ? selected : const [],
                          destination,
                        ),
                      ),
                child: Text(
                  mark == SendMark.sending
                      ? strings.sending
                      : switch (title.mediaType) {
                          DiscoveryMediaType.movie => strings.requestMovie,
                          DiscoveryMediaType.series => strings.requestSeasons(
                            selected.length,
                          ),
                        },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  List<Widget> _destinations(
    BuildContext context,
    AsyncValue<Result<List<DestinationServer>, ServiceFailure>> destinations,
    List<DestinationServer> servers,
    DiscoveryTitle title,
  ) {
    final strings = SeerrLocalizations.of(context);
    final gap = const SizedBox(height: 16);
    switch (destinations.value) {
      case null:
        return [
          gap,
          Semantics(liveRegion: true, child: Text(strings.destinationReading)),
          Center(
            child: CircularProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            ),
          ),
        ];
      case Err():
        return [
          gap,
          Semantics(liveRegion: true, child: Text(strings.destinationUnread)),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => ref.invalidate(
                destinationsProvider(_destinationsKey(title.mediaType)),
              ),
              child: Text(UiLocalizations.of(context).retry),
            ),
          ),
        ];
      case Ok():
        if (!offersChoice(servers)) return const [];
        return [
          gap,
          DestinationChoice(
            servers: servers,
            serverId: _serverId,
            profileId: _profileId,
            onServer: (id) => setState(() {
              if (id != _serverId) _profileId = null;
              _serverId = id;
            }),
            onProfile: (id) => setState(() => _profileId = id),
          ),
        ];
    }
  }

  List<Widget> _seasons(
    BuildContext context,
    AsyncValue<Result<SeasonChoices, ServiceFailure>> seasons,
    List<int> open,
  ) {
    final strings = SeerrLocalizations.of(context);
    final heading = [
      const SizedBox(height: 16),
      SectionHeading(strings.seasons),
      const SizedBox(height: SectionSpacing.headingToContent),
    ];
    switch (seasons.value) {
      case null:
        return [
          ...heading,
          Center(
            child: CircularProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            ),
          ),
        ];
      case Err(:final error):
        return [
          ...heading,
          Semantics(
            liveRegion: true,
            child: Text(failureMessage(context, error)),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => ref.invalidate(seasonsProvider(_seasonsKey)),
              child: Text(UiLocalizations.of(context).retry),
            ),
          ),
        ];
      case Ok(value: SeasonChoices(seasons: final all, :final mayChoose)):
        final together = [
          for (final season in all)
            if (season.isOpen && season.inAll) season.number,
        ];
        final ticked = together.where(_chosen.contains).length;
        final newest = newestOpenSeason(all);
        final now = ref.read(titleClockProvider)();
        return [
          ...heading,
          if (open.isEmpty)
            Text(strings.noSeasonsOpen)
          else if (!mayChoose)
            Text(strings.allSeasonsOnly)
          else if (together.length > 1)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (newest != null)
                  WrappingChip.choice(
                    label: strings.newestSeason,
                    selected: _chosen.length == 1 && _chosen.contains(newest),
                    onSelected: (_) => setState(() {
                      if (_chosen.length == 1 && _chosen.contains(newest)) {
                        _chosen.clear();
                      } else {
                        _chosen
                          ..clear()
                          ..add(newest);
                      }
                    }),
                  ),
                WrappingChip.choice(
                  label: strings.allSeasons,
                  selected: ticked == together.length,
                  onSelected: (_) => setState(() {
                    if (ticked == together.length) {
                      _chosen.removeAll(together);
                    } else {
                      _chosen.addAll(together);
                    }
                  }),
                ),
              ],
            ),
          for (final season in all)
            CheckboxListTile(
              key: ValueKey(season.number),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value:
                  season.isOpen &&
                  (!mayChoose || _chosen.contains(season.number)),
              onChanged: season.isOpen && mayChoose
                  ? (value) => setState(() {
                      if (value ?? false) {
                        _chosen.add(season.number);
                      } else {
                        _chosen.remove(season.number);
                      }
                    })
                  : null,
              title: Text(
                season.number == 0
                    ? strings.specials
                    : strings.seasonNumber(season.number),
              ),
              subtitle: switch ([
                if (season.isOpen)
                  ?seasonAiringLine(context, strings, season.airDate, now),
                if (season.episodeCount case final count?)
                  strings.episodeCount(count),
                if (season.requested)
                  strings.seasonRequested
                else if (season.availability != Availability.unknown)
                  availabilityLabel(strings, season.availability),
              ]) {
                [] => null,
                final facts => Text(facts.join(' · ')),
              },
            ),
        ];
    }
  }
}
