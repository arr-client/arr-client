import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../format/server_text.dart';
import '../l10n/generated/ui_localizations.dart';
import '../theme/cinema_text.dart';
import 'artwork_poster.dart';
import 'poster_card.dart';
import 'poster_rail.dart';
import 'screen_margin.dart';
import 'section_heading.dart';

const peopleShown = 10;

const _listFrom = 1.5;

class PersonFace {
  const PersonFace({
    required this.name,
    required this.onOpen,
    required this.artwork,
    this.knownFor,
    this.photo,
  });

  final String name;

  final ArtworkLoader? artwork;

  final String? knownFor;

  final MediaImage? photo;

  final VoidCallback onOpen;
}

String _spoken(BuildContext context, PersonFace face, int index, int count) {
  final l10n = UiLocalizations.of(context);
  final name = serverText(face.name) ?? '';
  final known = serverText(face.knownFor);
  return [
    known == null ? name : l10n.peopleFaceSpoken(name, known),
    l10n.posterCardPosition(index + 1, count),
  ].join(l10n.posterCardSeparator);
}

class PeopleRail extends StatelessWidget {
  const PeopleRail({required this.faces, super.key});

  final List<PersonFace> faces;

  @override
  Widget build(BuildContext context) {
    final shown = faces.take(peopleShown).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final l10n = UiLocalizations.of(context);
    final large = MediaQuery.textScalerOf(context).scale(14) / 14 >= _listFrom;
    if (large) return _PeopleList(faces: shown);
    return PosterRail(
      title: l10n.peopleRailTitle,
      note: l10n.peopleRailNote,
      itemCount: shown.length,
      square: true,
      withReason: true,
      extraReasonLines: 1,
      itemBuilder: (context, index, width) => PersonFaceCard(
        face: shown[index],
        index: index,
        count: shown.length,
        width: width,
      ),
    );
  }
}

class _PeopleList extends StatelessWidget {
  const _PeopleList({required this.faces});

  final List<PersonFace> faces;

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final margin = pageMargin(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.posterRailLabel(l10n.peopleRailTitle, faces.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.symmetric(horizontal: margin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeading(l10n.peopleRailTitle),
                Text(l10n.peopleRailNote, style: CinemaText.reason(context)),
              ],
            ),
          ),
          const SizedBox(height: SectionSpacing.headingToContent),
          for (final (index, face) in faces.indexed)
            PersonFaceRow(face: face, index: index, count: faces.length),
        ],
      ),
    );
  }
}

class PersonFaceCard extends StatelessWidget {
  const PersonFaceCard({
    required this.face,
    required this.index,
    required this.count,
    required this.width,
    super.key,
  });

  final PersonFace face;

  final int index;

  final int count;

  final double width;

  static const minTarget = 48.0;

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final name = serverText(face.name) ?? '';
    final known = serverText(face.knownFor);
    return Semantics(
      container: true,
      button: true,
      label: _spoken(context, face, index, count),
      excludeSemantics: true,
      onTap: face.onOpen,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: minTarget,
          minHeight: minTarget,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: face.onOpen,
          child: Column(
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  width: width,
                  height: width,
                  child: ClipOval(
                    child: ArtworkPoster(
                      kind: MediaKind.movie,
                      images: [?face.photo],
                      artwork: face.artwork,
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
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: CinemaText.cardTitle(context),
              ),
              if (known != null)
                Text(
                  l10n.peopleKnownFor(known),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: CinemaText.reason(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class PersonFaceRow extends StatelessWidget {
  const PersonFaceRow({
    required this.face,
    required this.index,
    required this.count,
    super.key,
  });

  final PersonFace face;

  final int index;

  final int count;

  static const photo = 56.0;

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final name = serverText(face.name) ?? '';
    final known = serverText(face.knownFor);
    return Semantics(
      container: true,
      button: true,
      label: _spoken(context, face, index, count),
      excludeSemantics: true,
      onTap: face.onOpen,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: PersonFaceCard.minTarget),
        child: InkWell(
          onTap: face.onOpen,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: pageMargin(context),
              vertical: 4,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: photo,
                    height: photo,
                    child: ClipOval(
                      child: ArtworkPoster(
                        kind: MediaKind.movie,
                        images: [?face.photo],
                        artwork: face.artwork,
                        width: photo,
                        title: name,
                        initials: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: CinemaText.cardTitle(context),
                      ),
                      if (known != null)
                        Text(
                          l10n.peopleKnownFor(known),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: CinemaText.reason(context),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
