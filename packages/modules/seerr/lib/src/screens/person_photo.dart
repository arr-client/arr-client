library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

const personPhotoSize = 40.0;

const personPortraitWidth = 96.0;

class PersonPhoto extends StatelessWidget {
  const PersonPhoto({
    required this.photo,
    required this.artwork,
    this.size = personPhotoSize,
    super.key,
  });

  final double size;

  final MediaImage? photo;

  final ArtworkLoader artwork;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: ArtworkPoster(
          kind: MediaKind.movie,
          images: [?photo],
          artwork: artwork,
          width: size,
          icon: Icons.person_outline,
        ),
      ),
    ),
  );
}

class PersonPortrait extends StatelessWidget {
  const PersonPortrait({required this.photo, required this.artwork, super.key});

  final MediaImage? photo;

  final ArtworkLoader artwork;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: personPortraitWidth,
      height: personPortraitWidth * 1.5,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ArtworkPoster(
          kind: MediaKind.movie,
          images: [?photo],
          artwork: artwork,
          width: personPortraitWidth,
          icon: Icons.person_outline,
        ),
      ),
    ),
  );
}
