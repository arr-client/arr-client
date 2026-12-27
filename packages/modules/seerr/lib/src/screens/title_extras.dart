library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import '../routes.dart';
import 'person_photo.dart';
import 'seerr_source.dart';

String plain(String text) => serverText(text) ?? '';

final _lineBreaks = RegExp(r'\n+');

String paragraphs(String text) =>
    [for (final part in text.split(_lineBreaks)) ?serverText(part)]
        .join('\n\n');

bool isUnknownRoute(ServiceFailure failure) =>
    failure is NotFound || failure is Validation;

void openPath(BuildContext context, SeerrSource source, String path) =>
    unawaited(
      context.push<void>(
        ModuleRoute(instanceId: source.instanceId, path: path).location,
      ),
    );

class TitleExtrasSection extends StatelessWidget {
  const TitleExtrasSection({
    required this.source,
    required this.extras,
    super.key,
  });

  final SeerrSource source;

  final TitleExtras extras;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final collection = extras.collection;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (extras.directors.isNotEmpty) ...[
          const SizedBox(height: 16),
          _People(
            heading: strings.directedBy,
            people: extras.directors,
            artwork: source.artwork,
            onOpen: (id) => openPath(context, source, personPath(id)),
          ),
        ],
        if (extras.creators.isNotEmpty) ...[
          const SizedBox(height: 16),
          _People(
            heading: strings.createdBy,
            people: extras.creators,
            artwork: source.artwork,
            onOpen: (id) => openPath(context, source, personPath(id)),
          ),
        ],
        if (collection != null) ...[
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.collections_bookmark_outlined),
            title: Text(strings.partOfCollection(plain(collection.name))),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                openPath(context, source, collectionPath(collection.id)),
          ),
        ],
      ],
    );
  }
}

class CastRow extends StatelessWidget {
  const CastRow({required this.source, required this.member, super.key});

  final SeerrSource source;

  final CastMember member;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: PersonPhoto(photo: member.person.photo, artwork: source.artwork),
      title: Text(plain(member.person.name)),
      subtitle: member.character == null
          ? null
          : Text(strings.castAs(plain(member.character!))),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openPath(context, source, personPath(member.person.id)),
    );
  }
}

class _People extends StatelessWidget {
  const _People({
    required this.heading,
    required this.people,
    required this.artwork,
    required this.onOpen,
  });

  final String heading;

  final List<PersonRef> people;

  final ArtworkLoader artwork;

  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(heading, style: Theme.of(context).textTheme.titleMedium),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final person in people)
            TextButton(
              onPressed: () => onOpen(person.id),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PersonPhoto(photo: person.photo, artwork: artwork),
                  const SizedBox(width: 8),
                  Flexible(child: Text(plain(person.name))),
                ],
              ),
            ),
        ],
      ),
    ],
  );
}
