library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../discover/followed_people_data.dart';

class FollowedPeopleScreen extends ConsumerWidget {
  const FollowedPeopleScreen({super.key});

  static const photo = 56.0;

  static const buttonHeight = 48.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final state = ref.watch(followedPeopleProvider);
    final scope = ref.watch(scopeProvider);
    final artwork = scope
        ?.providers(CapabilityKind.discovery)
        .map((source) => source.$1.context.artwork)
        .firstOrNull;
    final margin = pageMargin(context);
    final line = state.failed
        ? strings.followedNotWritten
        : switch (state.unfollowed) {
            final name? => strings.followedUnfollowed(name),
            null => null,
          };
    return Scaffold(
      appBar: AppBar(title: Text(strings.followedSettingsTitle)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(margin, 16, margin, 24),
          children: [
            Text(
              strings.followedSettingsNote,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (line != null)
              Semantics(
                container: true,
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(line),
                ),
              ),
            const SizedBox(height: 8),
            if (state.read && state.people.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(strings.followedSettingsEmpty),
              ),
            for (final person in state.people)
              _FollowedRow(
                key: ValueKey(person.id),
                person: person,
                artwork: artwork,
              ),
          ],
        ),
      ),
    );
  }
}

class _FollowedRow extends ConsumerWidget {
  const _FollowedRow({required this.person, required this.artwork, super.key});

  final FollowedPerson person;

  final ArtworkLoader? artwork;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  width: FollowedPeopleScreen.photo,
                  height: FollowedPeopleScreen.photo,
                  child: ClipOval(
                    child: ArtworkPoster(
                      kind: MediaKind.movie,
                      images: [?person.image],
                      artwork: artwork,
                      width: FollowedPeopleScreen.photo,
                      title: person.name,
                      initials: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    person.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            ],
          ),
          Semantics(
            container: true,
            button: true,
            label: strings.followedUnfollowSpoken(person.name),
            excludeSemantics: true,
            onTap: () => unawaited(
              ref.read(followedPeopleProvider.notifier).unfollow(person),
            ),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size(48, FollowedPeopleScreen.buttonHeight),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () => unawaited(
                ref.read(followedPeopleProvider.notifier).unfollow(person),
              ),
              icon: const Icon(Icons.person_remove_outlined),
              label: Text(strings.followedUnfollow),
            ),
          ),
        ],
      ),
    );
  }
}
