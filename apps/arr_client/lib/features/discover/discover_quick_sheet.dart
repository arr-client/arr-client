library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'discover_rails_data.dart';

enum QuickChoice { request, open }

typedef QuickSession = Result<SessionUser, ServiceFailure>;

const quickPosterWidth = 140.0;

const quickButtonHeight = 48.0;

final discoverQuickSessionProvider = FutureProvider.autoDispose
    .family<QuickSession, String>((ref, instanceId) async {
      final requests = ref
          .read(scopeProvider)
          ?.instance(instanceId)
          ?.capability(CapabilityKind.request);
      if (requests == null) return const Err(NotFound());
      try {
        return await requests.session();
      } on Object {
        return const Err(MalformedResponse());
      }
    });

bool quickAsks({
  required DiscoveryTitle title,
  required bool canRequest,
  required bool isStale,
  required bool held,
}) => canRequest && !isStale && !held && standingOf(title) == null;

Future<QuickChoice?> showDiscoverQuickSheet(
  BuildContext context, {
  required DiscoveryTitle title,
  required String instanceId,
  required ArtworkLoader? artwork,
  required String? reason,
  required bool canRequest,
  bool isStale = false,
  PosterChip? held,
  bool stateKnown = true,
}) => showModalBottomSheet<QuickChoice>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => DiscoverQuickSheet(
    title: title,
    instanceId: instanceId,
    artwork: artwork,
    reason: reason,
    canRequest: canRequest,
    isStale: isStale,
    held: held,
    stateKnown: stateKnown,
  ),
);

class DiscoverQuickSheet extends ConsumerWidget {
  const DiscoverQuickSheet({
    required this.title,
    required this.instanceId,
    required this.artwork,
    required this.reason,
    required this.canRequest,
    this.isStale = false,
    this.held,
    this.stateKnown = true,
    super.key,
  });

  final DiscoveryTitle title;

  final String instanceId;

  final ArtworkLoader? artwork;

  final String? reason;

  final bool canRequest;

  final bool isStale;

  final PosterChip? held;

  final bool stateKnown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final standing = standingOf(title);
    final asking = quickAsks(
      title: title,
      canRequest: canRequest,
      isStale: isStale,
      held: held != null,
    );
    final session = asking
        ? ref.watch(discoverQuickSessionProvider(instanceId))
        : null;
    final user = switch (session) {
      AsyncData(value: Ok(:final value)) => value,
      _ => null,
    };
    final block = user == null
        ? null
        : title.requestBlock(user.permissions, is4k: false);
    final canSend = asking && block == null;
    final overview = title.overview?.trim();
    final rating = title.rating;
    final movie = title.mediaType == DiscoveryMediaType.movie;
    final (stateIcon, stateWord) = switch ((held, standing)) {
      (final held?, _) => (held.icon, held.label),
      (_, TitleStanding.available) => (
        Icons.check_circle,
        strings.discoverAvailable,
      ),
      (_, TitleStanding.partly) => (
        Icons.incomplete_circle,
        strings.discoverPartlyAvailable,
      ),
      (_, TitleStanding.requested) => (
        Icons.hourglass_top,
        strings.discoverRequested,
      ),
      (_, null) when !stateKnown => (
        Icons.help_outline,
        strings.discoverQuickStateUnknown,
      ),
      (_, null) => (
        Icons.add_circle_outline,
        strings.discoverQuickNotRequested,
      ),
    };
    final explanation = switch (standing) {
      _ when held != null => strings.discoverQuickStateHeld,
      TitleStanding.available => strings.discoverQuickStateAvailable,
      TitleStanding.partly => strings.discoverQuickStatePartly,
      TitleStanding.requested => strings.discoverQuickStateRequested,
      null when isStale => strings.discoverQuickStale,
      null when !canRequest => null,
      null => switch ((session, block, user)) {
        (null, _, _) => null,
        (AsyncData(value: Err()) || AsyncError(), _, _) =>
          strings.discoverQuickPlanFailed,
        (_, RequestBlock.notPermitted, _) => strings.discoverQuickNotPermitted,
        (_, RequestBlock.blocklisted, _) => strings.discoverQuickBlocklisted,
        (_, RequestBlock.available, _) => strings.discoverQuickStateAvailable,
        (_, RequestBlock.requested, _) => strings.discoverQuickStateRequested,
        (_, null, final user?) => switch (title.requestPlan(
          user.permissions,
          is4k: false,
        )) {
          RequestPlan.approvedAtOnce =>
            movie
                ? strings.discoverQuickPlanApprovedMovie
                : strings.discoverQuickPlanApprovedSeries,
          RequestPlan.waiting => strings.discoverQuickPlanWaiting,
        },
        _ => strings.discoverQuickPlanReading,
      },
    };
    final reading = session is AsyncLoading<QuickSession>;
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: strings.discoverQuickSheetLabel(title.title),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ExcludeSemantics(
                  child: SizedBox(
                    width: quickPosterWidth,
                    height: quickPosterWidth * 1.5,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: ArtworkPoster(
                        kind: movie ? MediaKind.movie : MediaKind.series,
                        images: [?title.poster],
                        artwork: artwork,
                        width: quickPosterWidth,
                        title: title.title,
                        typographic: true,
                        fade: true,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                child: Text(title.title, style: theme.textTheme.titleLarge),
              ),
              if (reason case final reason? when reason.isNotEmpty)
                Text(
                  reason,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              if (rating != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Semantics(
                    label: UiLocalizations.of(context)
                        .posterCardRatingSpoken(rating),
                    excludeSemantics: true,
                    child: Row(
                      children: [
                        const Icon(Icons.star, size: 18),
                        const SizedBox(width: 4),
                        Text(
                          UiLocalizations.of(context).posterCardRating(rating),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              if (overview != null && overview.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    overview,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(stateIcon, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(stateWord, style: theme.textTheme.titleSmall),
                  ),
                ],
              ),
              if (explanation != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Semantics(
                    liveRegion: reading,
                    child: Text(explanation, style: theme.textTheme.bodyMedium),
                  ),
                ),
              const SizedBox(height: 16),
              if (canSend)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, quickButtonHeight),
                  ),
                  onPressed: () =>
                      Navigator.of(context).pop(QuickChoice.request),
                  icon: const Icon(Icons.send_outlined),
                  label: Text(strings.discoverRequest),
                ),
              if (canSend) const SizedBox(height: 8),
              _OpenButton(primary: !canSend),
            ],
          ),
        ),
      ),
    );
  }
}

class _OpenButton extends StatelessWidget {
  const _OpenButton({required this.primary});

  final bool primary;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, quickButtonHeight)),
    );
    void open() => Navigator.of(context).pop(QuickChoice.open);
    final label = Text(strings.discoverQuickOpen);
    return primary
        ? FilledButton.tonal(style: style, onPressed: open, child: label)
        : OutlinedButton(style: style, onPressed: open, child: label);
  }
}
