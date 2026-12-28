library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seerr/seerr_module.dart' show WatchHost, WhereToWatch;
import 'package:ui/ui.dart';

import '../../features/calendar/today.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../providers.dart';
import 'cast_and_trailer_data.dart';
import 'detail_refresh.dart';

final _videoKey = RegExp(r'^[A-Za-z0-9_-]{6,20}$');

Uri? safeTrailer(Uri? url) {
  if (url == null) return null;
  final query = url.query;
  final id = query.startsWith('v=') ? query.substring(2) : null;
  final safe =
      url.isScheme('https') &&
      url.host == 'www.youtube.com' &&
      !url.hasPort &&
      url.userInfo.isEmpty &&
      !url.hasFragment &&
      url.path == '/watch' &&
      id != null &&
      _videoKey.hasMatch(id);
  return safe ? url : null;
}

enum CastAndTrailerPart { castAndTrailer, trailer, watchProviders }

final class _WatchHost implements WatchHost {
  const _WatchHost(this.instanceId, this.watchRegion, this.artwork);

  final String instanceId;

  @override
  final WatchRegionScope? watchRegion;

  @override
  final ArtworkLoader artwork;

  @override
  bool operator ==(Object other) =>
      other is _WatchHost && other.instanceId == instanceId;

  @override
  int get hashCode => instanceId.hashCode;
}

class CastAndTrailerSlot extends ConsumerWidget {
  const CastAndTrailerSlot({
    required this.item,
    required this.tmdbId,
    required this.title,
    this.part = CastAndTrailerPart.castAndTrailer,
    super.key,
  });

  final CastAndTrailerPart part;

  final ItemRef item;

  final int? tmdbId;

  final String? title;

  DiscoveryRef? get _ref {
    final id = tmdbId;
    if (id == null || id <= 0) return null;
    return switch (item.kind) {
      MediaKind.movie => DiscoveryRef(
        mediaType: DiscoveryMediaType.movie,
        tmdbId: id,
      ),
      MediaKind.series => DiscoveryRef(
        mediaType: DiscoveryMediaType.series,
        tmdbId: id,
      ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wanted = _ref;
    final scope = ref.watch(scopeProvider);
    final source = scope?.providers(CapabilityKind.discovery).firstOrNull;
    if (wanted == null ||
        scope == null ||
        source == null ||
        titleCastOf(source.$2) == null) {
      return const SizedBox.shrink();
    }
    final key = (item: item, title: wanted);
    final state = ref.watch(castAndTrailerProvider(key));
    if (part != CastAndTrailerPart.watchProviders) {
      ref.listen(
        detailRefreshProvider(item),
        (_, _) =>
            unawaited(ref.read(castAndTrailerProvider(key).notifier).reload()),
      );
    }
    final read = state.read;
    final id = state.discoveryId;
    if (read == null || id == null) return const SizedBox.shrink();
    final holder = scope.instance(id)?.context;
    if (part == CastAndTrailerPart.watchProviders) {
      if (holder == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: PosterRail.margin),
        child: WhereToWatch(
          source: _WatchHost(id, holder.watchRegion, holder.artwork),
          regions: read.watch,
        ),
      );
    }
    final cast = part == CastAndTrailerPart.trailer
        ? const <CastCredit>[]
        : read.cast.take(castShown).toList();
    final trailer = safeTrailer(read.trailer);
    if (cast.isEmpty && trailer == null) return const SizedBox.shrink();
    final artwork = holder?.artwork;
    final stamp = state.reading
        ? null
        : state.staleSince(ref.read(clockProvider)());
    final strings = AppLocalizations.of(context);
    final name = serverText(title);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (trailer != null)
            _TrailerButton(url: trailer, title: name, hasCast: cast.isNotEmpty),
          if (cast.isNotEmpty)
            PosterRail(
              title: strings.castHeading,
              note: strings.castNote,
              itemCount: cast.length,
              square: true,
              withReason: true,
              readAt: stamp,
              itemBuilder: (context, index, width) => _CastCard(
                credit: cast[index],
                index: index,
                count: cast.length,
                width: width,
                artwork: artwork,
              ),
            ),
        ],
      ),
    );
  }
}

class _TrailerButton extends StatelessWidget {
  const _TrailerButton({
    required this.url,
    required this.title,
    required this.hasCast,
  });

  final Uri url;

  final String? title;

  final bool hasCast;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final spoken = title == null
        ? strings.castTrailer
        : strings.castTrailerSpoken(title!);
    void open() => unawaited(
      openExternalPage(
        context,
        url,
        failedMessage: strings.castTrailerFailed('$url'),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(
        left: pageMargin(context),
        right: pageMargin(context),
        bottom: hasCast ? 8 : 0,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          button: true,
          label: spoken,
          excludeSemantics: true,
          onTap: open,
          child: OutlinedButton.icon(
            onPressed: open,
            icon: const Icon(Icons.play_circle_outline),
            label: Text(strings.castTrailer),
          ),
        ),
      ),
    );
  }
}

class _CastCard extends StatelessWidget {
  const _CastCard({
    required this.credit,
    required this.index,
    required this.count,
    required this.width,
    required this.artwork,
  });

  final CastCredit credit;

  final int index;

  final int count;

  final double width;

  final ArtworkLoader? artwork;

  static const _largeText = 2.0;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final large = MediaQuery.textScalerOf(context).scale(14) / 14 >= _largeText;
    final name = serverText(credit.name) ?? '';
    final character = serverText(credit.character);
    final role = character == null ? null : strings.castAs(character);
    final label = [
      name,
      ?role,
      ui.posterCardPosition(index + 1, count),
    ].join(ui.posterCardSeparator);
    void open() => unawaited(context.push<void>(credit.route.location));
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: open,
        child: Column(
          children: [
            ExcludeSemantics(
              child: SizedBox(
                width: width,
                height: width,
                child: ClipOval(
                  child: ArtworkPoster(
                    kind: MediaKind.movie,
                    images: [?credit.photo],
                    artwork: artwork,
                    width: width,
                    title: name,
                    initials: true,
                  ),
                ),
              ),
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
  }
}
