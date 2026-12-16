library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'bazarr_source.dart';
import 'poster_thumb.dart';

class PosterHeader extends StatelessWidget {
  const PosterHeader({
    required this.source,
    required this.image,
    required this.title,
    required this.child,
    super.key,
  });

  final BazarrSource source;

  final MediaImage? image;

  final String title;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final poster = PosterThumb(source: source, image: image, title: title);
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PosterHint(source: source),
        if (stacked) ...[
          poster,
          const SizedBox(height: 12),
          child,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              poster,
              const SizedBox(width: 12),
              Expanded(child: child),
            ],
          ),
      ],
    );
  }
}
