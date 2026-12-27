library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import '../routes.dart';
import 'extras_controllers.dart';
import 'labels.dart';
import 'person_photo.dart';
import 'person_quick_sheet.dart';
import 'seerr_source.dart';
import 'title_extras.dart';
import 'title_parts.dart';

enum RailStanding { available, partly, requested }

RailStanding? railStandingOf(DiscoveryTitle title) {
  if (title.availability == Availability.available) {
    return RailStanding.available;
  }
  if (title.availability == Availability.partial) return RailStanding.partly;
  if (title.availability == Availability.pending ||
      title.availability == Availability.processing ||
      title.requestStatus == RequestStatus.pending ||
      title.requestStatus == RequestStatus.approved) {
    return RailStanding.requested;
  }
  return null;
}

PosterChip? railChip(SeerrLocalizations strings, DiscoveryTitle title) =>
    switch (railStandingOf(title)) {
      RailStanding.available => PosterChip(
        icon: Icons.check_circle,
        label: strings.railAvailable,
        color: ItemStateColors.dark.of(ItemState.downloaded).accent,
      ),
      RailStanding.partly => PosterChip(
        icon: Icons.incomplete_circle,
        label: strings.railPartlyAvailable,
        color: ItemStateColors.dark.of(ItemState.partial).accent,
      ),
      RailStanding.requested => PosterChip(
        icon: Icons.hourglass_top,
        label: strings.railRequested,
      ),
      null => null,
    };

List<Widget> titleRails(
  BuildContext context, {
  required SeerrSource source,
  required DiscoveryRef wanted,
  required List<CastMember> cast,
}) {
  final strings = SeerrLocalizations.of(context);
  return [
    if (cast.isNotEmpty) CastRail(source: source, cast: cast),
    TitleRail(
      source: source,
      shelf: (source, wanted, ShelfKind.similar),
      heading: strings.similarHeading,
    ),
    TitleRail(
      source: source,
      shelf: (source, wanted, ShelfKind.recommended),
      heading: strings.recommendedHeading,
    ),
  ];
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: CinemaText.railHeading(context),
    ),
  );
}

class TitleRail extends ConsumerStatefulWidget {
  const TitleRail({
    required this.source,
    required this.shelf,
    required this.heading,
    super.key,
  });

  final SeerrSource source;

  final ShelfKey shelf;

  final String heading;

  static const nearEnd = 3;

  @override
  ConsumerState<TitleRail> createState() => _TitleRailState();
}

class _TitleRailState extends ConsumerState<TitleRail> {
  var _askedAt = -1;

  Future<void> _open(DiscoveryTitle entry) async {
    await context.push<void>(
      widget.source.discovery.detailRoute(entry).location,
    );
    if (!mounted) return;
    await _reload();
  }

  Future<void> _reload() {
    _askedAt = -1;
    return ref.read(shelfProvider(widget.shelf).notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final shelf = widget.shelf;
    final heading = widget.heading;
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(shelfProvider(shelf));
    final controller = ref.read(shelfProvider(shelf).notifier);
    ref.listen(
      railsRefreshProvider((shelf.$1, shelf.$2)),
      (_, _) => unawaited(_reload()),
    );
    final items = state.items;
    final failure = state.failure;
    void retry() => unawaited(_reload());
    final Widget content;
    if (items == null) {
      content = failure == null
          ? _RailSkeleton(heading: heading)
          : _RailNote(
              heading: heading,
              message: isUnknownRoute(failure)
                  ? strings.shelfNotOffered
                  : strings.railFailed(
                      heading,
                      failureMessage(context, failure),
                    ),
              onRetry: isUnknownRoute(failure) ? null : retry,
              retryLabel: strings.railRetry(heading),
            );
    } else if (items.isEmpty) {
      return const SizedBox.shrink();
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (failure != null)
            _Quiet(
              message: strings.railStale(heading),
              onRetry: retry,
              retryLabel: strings.railRetry(heading),
            ),
          PosterRail(
            title: heading,
            itemCount: items.length,
            withReason: true,
            itemBuilder: (context, index, width) {
              if (index >= items.length - TitleRail.nearEnd &&
                  items.length != _askedAt) {
                _askedAt = items.length;
                scheduleMicrotask(() {
                  unawaited(controller.more());
                  if (!ref.read(shelfProvider(shelf)).loadingMore) {
                    _askedAt = -1;
                  }
                });
              }
              final entry = items[index];
              final press = quickLookPress(
                context,
                source: source,
                credit: PersonCredit(title: entry),
                isStale: failure != null,
                onOpen: () => _open(entry),
                onChanged: () => unawaited(_reload()),
              );
              return PosterCard(
                key: ValueKey((entry.mediaType, entry.tmdbId)),
                kind: mediaKindOf(entry.mediaType),
                images: [?entry.poster],
                artwork: source.artwork,
                title: entry.title,
                width: width,
                reason: titleFacts(strings, entry),
                chip: railChip(strings, entry),
                rating: entry.rating,
                index: index,
                count: items.length,
                onTap: () => unawaited(_open(entry)),
                onLongPress: press.onLongPress,
                longPressLabel: press.longPressLabel,
              );
            },
          ),
          if (state.loadingMore)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PosterRail.margin,
                vertical: 8,
              ),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  strings.railReadingMore,
                  style: CinemaText.reason(context),
                ),
              ),
            ),
          if (state.moreFailure case final more?)
            _Quiet(
              message: strings.railMoreFailed(failureMessage(context, more)),
              onRetry: () => unawaited(controller.more()),
              retryLabel: strings.railRetry(heading),
            ),
        ],
      );
    }
    return Padding(padding: const EdgeInsets.only(top: 16), child: content);
  }
}

class _Quiet extends StatelessWidget {
  const _Quiet({
    required this.message,
    required this.onRetry,
    required this.retryLabel,
  });

  final String message;

  final VoidCallback onRetry;

  final String retryLabel;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.history_toggle_off,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: CinemaColors.of(context).textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(message, style: CinemaText.reason(context))),
            ],
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: onRetry,
          child: Text(
            UiLocalizations.of(context).retry,
            semanticsLabel: retryLabel,
          ),
        ),
      ],
    ),
  );
}

class _RailNote extends StatelessWidget {
  const _RailNote({
    required this.heading,
    required this.message,
    required this.onRetry,
    required this.retryLabel,
  });

  final String heading;

  final String message;

  final VoidCallback? onRetry;

  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final retry = onRetry;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(heading),
          const SizedBox(height: 4),
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: MediaQuery.textScalerOf(context).scale(16),
                  color: CinemaColors.of(context).textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(message, style: CinemaText.reason(context)),
                ),
              ],
            ),
          ),
          if (retry != null)
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: retry,
              child: Text(
                UiLocalizations.of(context).retry,
                semanticsLabel: retryLabel,
              ),
            ),
        ],
      ),
    );
  }
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton({required this.heading});

  final String heading;

  @override
  Widget build(BuildContext context) {
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final cinema = CinemaColors.of(context);
    return Semantics(
      container: true,
      label: SeerrLocalizations.of(context).railLoading(heading),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PosterRail.margin,
              ),
              child: _Heading(heading),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: PosterRail.margin),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: Row(
                  children: [
                    for (var i = 0; i < 6; i++)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: PosterCard.gap,
                        ),
                        child: SizedBox(
                          width: width,
                          height: width * 1.5,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: cinema.raised,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CastRail extends StatelessWidget {
  const CastRail({required this.source, required this.cast, super.key});

  final SeerrSource source;

  final List<CastMember> cast;

  static const _largeText = 2.0;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final large = MediaQuery.textScalerOf(context).scale(14) / 14 >= _largeText;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: PosterRail(
        title: strings.castHeading,
        itemCount: cast.length,
        square: true,
        withReason: true,
        onSeeAll: () => unawaited(
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => CastListScreen(source: source, cast: cast),
            ),
          ),
        ),
        itemBuilder: (context, index, width) {
          final member = cast[index];
          final name = plain(member.person.name);
          final role = member.character == null
              ? null
              : strings.castAs(plain(member.character!));
          final label = [
            role == null ? name : strings.castCardLabel(name, role),
            ui.posterCardPosition(index + 1, cast.length),
          ].join(ui.posterCardSeparator);
          return Semantics(
            container: true,
            button: true,
            label: label,
            excludeSemantics: true,
            onTap: () =>
                openPath(context, source, personPath(member.person.id)),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () =>
                  openPath(context, source, personPath(member.person.id)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  PersonPhoto(
                    photo: member.person.photo,
                    artwork: source.artwork,
                    size: width,
                  ),
                  const SizedBox(height: PosterCard.gap),
                  Text(
                    name,
                    maxLines: large ? 3 : 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: CinemaText.cardTitle(context),
                  ),
                  if (role != null)
                    Text(
                      role,
                      maxLines: large ? 2 : 1,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: CinemaText.reason(context),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class CastListScreen extends StatelessWidget {
  const CastListScreen({required this.source, required this.cast, super.key});

  final SeerrSource source;

  final List<CastMember> cast;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(SeerrLocalizations.of(context).castHeading)),
    body: SafeArea(
      top: false,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: cast.length,
        itemBuilder: (context, index) =>
            CastRow(source: source, member: cast[index]),
      ),
    ),
  );
}
