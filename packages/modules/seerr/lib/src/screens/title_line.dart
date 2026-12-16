library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import 'labels.dart';
import 'request_look.dart';
import 'seerr_source.dart';
import 'title_parts.dart';

class TitleLine extends StatelessWidget {
  const TitleLine({
    required this.source,
    required this.title,
    this.role,
    super.key,
  });

  final SeerrSource source;

  final DiscoveryTitle title;

  final String? role;

  static const _posterWidth = 56.0;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final standard = requestLook(
      strings,
      title.requestStatus,
      title.availability,
      forTitle: true,
    );
    final fourK = requestLook(
      strings,
      title.requestStatus4k,
      title.availability4k,
      forTitle: true,
    );
    return MergeSemantics(
      child: InkWell(
        onTap: () => unawaited(
          context.push<void>(source.discovery.detailRoute(title).location),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TitlePoster(
                title: title,
                artwork: source.artwork,
                width: _posterWidth,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title.title, style: theme.textTheme.titleMedium),
                    Text(
                      titleFacts(strings, title),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (serverText(role) case final role?) Text(role),
                    if (standard != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: RequestStateChip(standard),
                      )
                    else
                      IconLine(
                        availabilityIcon(title.availability),
                        availabilityLabel(strings, title.availability),
                      ),
                    if (fourK != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: RequestStateChip(fourK, is4k: true),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
