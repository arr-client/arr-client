library;

import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../calendar/today.dart';
import 'discover_hero_logic.dart';
import 'discover_quick_sheet.dart';
import 'discover_rails_data.dart';
import 'hidden_titles_data.dart';

class DiscoverHero extends ConsumerStatefulWidget {
  const DiscoverHero({
    required this.instanceId,
    required this.provider,
    required this.requests,
    super.key,
  });

  final String instanceId;

  final DiscoveryProvider provider;

  final RequestProvider? requests;

  @override
  ConsumerState<DiscoverHero> createState() => _DiscoverHeroState();
}

class _DiscoverHeroState extends ConsumerState<DiscoverHero> {
  HeroKey? _kept;

  var _step = 0;

  @override
  Widget build(BuildContext context) {
    final rail = ref.watch(
      discoverRailShownProvider((
        widget.instanceId,
        DiscoveryCategory.trending,
      )),
    );
    final step = ref.watch(discoverHeroStepProvider);
    if (step != _step) {
      _step = step;
      _kept = null;
    }
    final titles = rail.titles;
    if (titles == null) {
      return rail.failure != null && !rail.reading
          ? const SizedBox.shrink()
          : const DiscoverHeroSkeleton();
    }
    final now = ref.read(clockProvider)();
    final title = heroTitle(titles, kept: _kept, now: now, step: step);
    _kept = title == null ? null : heroKeyOf(title);
    if (title == null) return const SizedBox.shrink();
    final artwork = ref
        .watch(scopeProvider)
        ?.instance(widget.instanceId)
        ?.context
        .artwork;
    return _HeroBody(
      key: ValueKey(('discover-hero', widget.instanceId, heroKeyOf(title))),
      title: title,
      instanceId: widget.instanceId,
      artwork: artwork,
      readAt: rail.staleSince(now),
      ask: heroAsk(
        title,
        canRequest: widget.requests != null,
        stale: rail.staleSince(now) != null,
      ),
      onOpen: () => unawaited(_open(title)),
      onRequest: () => unawaited(_request(title)),
    );
  }

  var _going = false;

  Future<void> _open(DiscoveryTitle title) async {
    if (_going) return;
    _going = true;
    try {
      await context.push<void>(widget.provider.detailRoute(title).location);
    } finally {
      _going = false;
    }
    if (mounted) ref.read(discoverReloadProvider.notifier).again();
  }

  Future<void> _request(DiscoveryTitle title) async {
    final requests = widget.requests;
    if (requests == null || _going) return;
    _going = true;
    try {
      await context.push<void>(
        requests.requestRoute(title, is4k: false).location,
      );
    } finally {
      _going = false;
    }
    if (mounted) ref.read(discoverReloadProvider.notifier).again();
  }
}

class _HeroBody extends StatelessWidget {
  const _HeroBody({
    required this.title,
    required this.instanceId,
    required this.artwork,
    required this.readAt,
    required this.ask,
    required this.onOpen,
    required this.onRequest,
    super.key,
  });

  final DiscoveryTitle title;

  final String instanceId;

  final ArtworkLoader? artwork;

  final DateTime? readAt;

  final HeroAsk ask;

  final VoidCallback onOpen;

  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final cinema = CinemaColors.of(context);
    final loader = artwork;
    final image = title.backdrop;
    final backdrop = loader == null || image == null
        ? null
        : artworkImageOf(context, loader, image);
    final kind = title.mediaType == DiscoveryMediaType.movie
        ? strings.discoverKindMovie
        : strings.discoverKindSeries;
    final year = title.year?.toString();
    final reason = strings.discoverHeroReason;
    final facts = year == null
        ? strings.discoverHeroFactsNoYear(reason, kind)
        : strings.discoverHeroFacts(reason, kind, year);
    final spoken = year == null
        ? strings.discoverHeroSpokenNoYear(title.title, reason, kind)
        : strings.discoverHeroSpoken(title.title, year, reason, kind);
    final stamp = readAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          button: true,
          label: spoken,
          onTap: onOpen,
          excludeSemantics: true,
          child: InkWell(
            onTap: onOpen,
            excludeFromSemantics: true,
            child: TitleHeader(
              title: title.title,
              backdrop: backdrop,
              bleed: true,
              inset: pageMargin(context),
              titleInset: pageMargin(context),
              compact: true,
              factLine: facts,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(
            pageMargin(context),
            0,
            pageMargin(context),
            8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: _primary(context, strings, cinema),
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Semantics(
                    explicitChildNodes: true,
                    child: SaveTitleRow(
                      title: title,
                      instanceId: instanceId,
                      held: heroHolds(title),
                    ),
                  ),
                ),
              ),
              if (stamp != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ReadStamp(readAt: stamp),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _primary(
    BuildContext context,
    AppLocalizations strings,
    CinemaColors cinema,
  ) {
    if (ask == HeroAsk.requested) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            const ExcludeSemantics(child: Icon(Icons.hourglass_top)),
            const SizedBox(width: 8),
            Flexible(child: Text(strings.discoverRequested)),
          ],
        ),
      );
    }
    final request = ask == HeroAsk.request;
    final style = FilledButton.styleFrom(
      minimumSize: const Size(48, 48),
      tapTargetSize: MaterialTapTargetSize.padded,
      backgroundColor: cinema.accent,
      foregroundColor: cinema.canvas,
    );
    final label = request ? strings.discoverRequest : strings.discoverQuickOpen;
    final action = request ? onRequest : onOpen;
    return Semantics(
      label: request ? strings.discoverRequestLabel(title.title) : label,
      button: true,
      excludeSemantics: true,
      onTap: action,
      child: FilledButton(
        style: style,
        onPressed: action,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Icon(request ? Icons.send_outlined : Icons.arrow_forward),
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}

class DiscoverHeroSkeleton extends StatelessWidget {
  const DiscoverHeroSkeleton({super.key});

  static const below = 152.0;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final height = min(width * 9 / 16, TitleHeader.maxBackdropHeight) + below;
    return Semantics(
      container: true,
      label: AppLocalizations.of(context).discoverHeroLoading,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: ColoredBox(color: CinemaColors.of(context).raised),
        ),
      ),
    );
  }
}
