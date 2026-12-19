library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import '../routes.dart';
import 'extras_controllers.dart';
import 'person_photo.dart';
import 'seerr_source.dart';
import 'title_line.dart';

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

final castOpenProvider = NotifierProvider.autoDispose
    .family<CastOpen, bool, (SeerrSource, DiscoveryRef)>(CastOpen.new);

final class CastOpen extends Notifier<bool> {
  CastOpen(this.key);

  final (SeerrSource, DiscoveryRef) key;

  @override
  bool build() => false;

  void toggle() => state = !state;
}

class CastHeader extends StatelessWidget {
  const CastHeader({required this.open, required this.onToggle, super.key});

  final bool open;

  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    return Semantics(
      expanded: open,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          strings.castHeading,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        trailing: Icon(open ? Icons.expand_less : Icons.expand_more),
        onTap: onToggle,
      ),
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

class TitleShelves extends StatelessWidget {
  const TitleShelves({required this.source, required this.wanted, super.key});

  final SeerrSource source;

  final DiscoveryRef wanted;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(strings.similarHeading),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TitleShelf(
              shelf: (source, wanted, ShelfKind.similar),
              source: source,
            ),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(strings.recommendedHeading),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TitleShelf(
              shelf: (source, wanted, ShelfKind.recommended),
              source: source,
            ),
          ],
        ),
      ],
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

class TitleShelf extends ConsumerWidget {
  const TitleShelf({required this.shelf, required this.source, super.key});

  final ShelfKey shelf;

  final SeerrSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final state = ref.watch(shelfProvider(shelf));
    final controller = ref.read(shelfProvider(shelf).notifier);
    final items = state.items;
    final failure = state.failure;
    if (items == null) {
      if (failure == null) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: CircularProgressIndicator(
              semanticsLabel: UiLocalizations.of(context).loading,
            ),
          ),
        );
      }
      return _Failure(
        failure: failure,
        onRetry: () => unawaited(controller.refresh()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failure != null)
          _Failure(
            failure: failure,
            onRetry: () => unawaited(controller.refresh()),
          ),
        if (items.isEmpty && failure == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(strings.shelfEmpty),
          ),
        for (final title in items) TitleLine(source: source, title: title),
        if (state.moreFailure case final failure?)
          Semantics(
            liveRegion: true,
            child: Text(failureMessage(context, failure)),
          ),
        if (state.loadingMore)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Center(
              child: CircularProgressIndicator(
                semanticsLabel: UiLocalizations.of(context).loading,
              ),
            ),
          )
        else if (state.hasMore)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => unawaited(controller.more()),
              child: Text(strings.loadMore),
            ),
          ),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.failure, required this.onRetry});

  final ServiceFailure failure;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            isUnknownRoute(failure)
                ? strings.shelfNotOffered
                : failureMessage(context, failure),
          ),
        ),
        if (!isUnknownRoute(failure))
          TextButton(
            onPressed: onRetry,
            child: Text(UiLocalizations.of(context).retry),
          ),
      ],
    );
  }
}
