library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import 'labels.dart';

class TitlePoster extends StatelessWidget {
  const TitlePoster({
    required this.title,
    required this.artwork,
    required this.width,
    super.key,
  });

  final DiscoveryTitle title;

  final ArtworkLoader artwork;

  final double width;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width * 1.5,
    child: ArtworkPoster(
      kind: mediaKindOf(title.mediaType),
      images: [?title.poster],
      artwork: artwork,
      width: width,
    ),
  );
}

String titleFacts(SeerrLocalizations strings, DiscoveryTitle title) => [
  mediaTypeLabel(strings, title.mediaType),
  if (title.year case final year?) '$year',
].join(' · ');

class IconLine extends StatelessWidget {
  const IconLine(this.icon, this.text, {super.key});

  final IconData icon;

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: MediaQuery.textScalerOf(context).scale(16),
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
