library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'discover_rails_data.dart';
import 'hidden_note.dart';
import 'hidden_titles_data.dart';
import 'saved_titles_data.dart';

enum QuickChoice { request, open, hide }

typedef QuickSession = Result<SessionUser, ServiceFailure>;

const quickPosterWidth = 140.0;

const quickButtonHeight = 48.0;

const hiddenUndoTime = Duration(seconds: 6);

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
  bool canHide = true,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  container.read(savedTitlesProvider.notifier).clearNotice();
  final messenger = ScaffoldMessenger.maybeOf(context);
  final strings = AppLocalizations.of(context);
  final choice = await showModalBottomSheet<QuickChoice>(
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
      canHide: canHide,
    ),
  );
  if (choice != QuickChoice.hide) return choice;
  final notifier = container.read(hiddenTitlesProvider.notifier);
  final done = await notifier.hide(
    HiddenTitle(
      serviceId: instanceId,
      mediaType: title.mediaType,
      tmdbId: title.tmdbId,
      title: title.title,
      year: title.year,
      poster: HiddenTitle.posterOf(title.poster),
    ),
  );
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        persist: false,
        duration: hiddenUndoTime,
        content: Text(
          done ? strings.hiddenDone(title.title) : strings.hiddenNotWritten,
        ),
        action: done
            ? SnackBarAction(
                label: strings.hiddenUndo,
                onPressed: () =>
                    unawaited(notifier.show(title.mediaType, title.tmdbId)),
              )
            : null,
      ),
    );
  return choice;
}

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
    this.canHide = true,
    super.key,
  });

  final bool canHide;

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
              SaveTitleRow(
                title: title,
                instanceId: instanceId,
                held: standing == TitleStanding.available || held != null,
              ),
              if (canHide) NotForMeRow(title: title),
            ],
          ),
        ),
      ),
    );
  }
}

class SaveTitleRow extends ConsumerWidget {
  const SaveTitleRow({
    required this.title,
    required this.instanceId,
    required this.held,
    super.key,
  });

  final DiscoveryTitle title;

  final String instanceId;

  final bool held;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final saved = ref.watch(savedTitlesProvider);
    final isSaved = saved.contains(title.mediaType, title.tmdbId);
    if (ref.watch(scopeProvider.select((scope) => scope == null)) ||
        (held && !isSaved)) {
      return const SizedBox.shrink();
    }
    final notice = saved.notice;
    final line = switch (notice) {
      SavedNotice(kind: SavedNoticeKind.saved, :final title) =>
        strings.savedDoneSaved(title),
      SavedNotice(kind: SavedNoticeKind.removed, :final title) =>
        strings.savedDoneRemoved(title),
      SavedNotice(kind: SavedNoticeKind.failed) => strings.savedNotWritten,
      null => null,
    };
    final notifier = ref.read(savedTitlesProvider.notifier);
    void toggle() => unawaited(
      isSaved
          ? notifier.remove(title.mediaType, title.tmdbId, title.title)
          : notifier.save(
              SavedTitle(
                serviceId: instanceId,
                mediaType: title.mediaType,
                tmdbId: title.tmdbId,
                title: title.title,
                year: title.year,
                poster: SavedTitle.posterOf(title.poster),
              ),
            ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: isSaved
                ? strings.savedActionRemoveSpoken(title.title)
                : strings.savedActionSaveSpoken(title.title),
            button: true,
            excludeSemantics: true,
            onTap: toggle,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, quickButtonHeight),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: toggle,
              icon: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
              label: Text(
                isSaved ? strings.savedActionRemove : strings.savedActionSave,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              strings.savedRailNote,
              style: theme.textTheme.bodySmall,
            ),
          ),
          if (line != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(line, style: theme.textTheme.bodyMedium),
              ),
            ),
        ],
      ),
    );
  }
}

class NotForMeRow extends ConsumerWidget {
  const NotForMeRow({required this.title, super.key});

  final DiscoveryTitle title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(scopeProvider.select((scope) => scope == null))) {
      return const SizedBox.shrink();
    }
    final strings = AppLocalizations.of(context);
    if (ref.watch(
      hiddenTitlesProvider.select(
        (state) => state.contains(title.mediaType, title.tmdbId),
      ),
    )) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: HiddenNote(
          mediaType: title.mediaType,
          tmdbId: title.tmdbId,
          title: title.title,
        ),
      );
    }
    final spoken = strings.hiddenActionSpoken(title.title);
    void hide() => Navigator.of(context).pop(QuickChoice.hide);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: spoken,
            button: true,
            excludeSemantics: true,
            onTap: hide,
            child: Tooltip(
              message: spoken,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, quickButtonHeight),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: hide,
                icon: const Icon(Icons.visibility_off_outlined),
                label: Text(strings.hiddenAction),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              strings.hiddenActionNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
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
