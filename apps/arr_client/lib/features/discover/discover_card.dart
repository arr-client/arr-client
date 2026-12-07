library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';

const discoverCardWidth = 144.0;

class DiscoverCard extends StatelessWidget {
  const DiscoverCard({
    required this.entry,
    required this.artworkInstanceId,
    required this.adding,
    required this.onOpen,
    required this.onAdd,
    this.onRequest,
    super.key,
  });

  final DiscoveryEntry entry;
  final String artworkInstanceId;
  final bool adding;
  final VoidCallback? onOpen;
  final VoidCallback onAdd;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final detail = entry.becauseOf.isNotEmpty
        ? strings.discoverBecause(entry.becauseOf.join(', '))
        : entry.year?.toString();
    final spoken = strings.discoverCardLabel(
      entry.title,
      [
        detail ?? strings.discoverYearUnknown,
        if (entry.requested) strings.discoverRequested,
      ].join(', '),
    );
    return SizedBox(
      width: discoverCardWidth,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: scheme.surfaceContainerHigh,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  button: onOpen != null,
                  label: spoken,
                  onTap: onOpen,
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: onOpen,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          PosterThumbnail(
                            instanceId: artworkInstanceId,
                            kind: entry.mediaType == DiscoveryMediaType.movie
                                ? MediaKind.movie
                                : MediaKind.series,
                            images: [?entry.poster],
                            title: entry.title,
                            width: discoverCardWidth,
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                            child: Text(
                              entry.title,
                              style: theme.textTheme.titleSmall,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (entry.requested)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                              child: StateChip(
                                tone: ItemState.unreleased.tone(context),
                                icon: Icons.hourglass_top,
                                text: strings.discoverRequested,
                              ),
                            ),
                          if (detail != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 2, 8, 0),
                              child: Text(
                                detail,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (onRequest != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
                  child: Semantics(
                    button: true,
                    label: strings.discoverRequestLabel(entry.title),
                    excludeSemantics: true,
                    onTap: onRequest,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: onRequest,
                      icon: const Icon(Icons.send_outlined),
                      label: Text(strings.discoverRequest),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Semantics(
                  button: true,
                  enabled: !adding,
                  label: adding
                      ? (entry.mediaType == DiscoveryMediaType.movie
                            ? strings.discoverLookingUpLabelRadarr(entry.title)
                            : strings.discoverLookingUpLabel(entry.title))
                      : strings.discoverAddLabel(entry.title),
                  excludeSemantics: true,
                  onTap: adding ? null : onAdd,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: adding ? null : onAdd,
                    icon: adding
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add),
                    label: Text(
                      adding ? strings.discoverLookingUp : strings.discoverAdd,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
