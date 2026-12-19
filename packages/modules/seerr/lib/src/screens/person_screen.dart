import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'extras_controllers.dart';
import 'person_photo.dart';
import 'seerr_source.dart';
import 'title_extras.dart';
import 'title_line.dart';

class PersonScreen extends ConsumerWidget {
  const PersonScreen({required this.source, required this.id, super.key});

  final SeerrSource source;

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final key = (source, id);
    final state = ref.watch(personProvider(key));
    Future<void> refresh() => ref.read(personProvider(key).notifier).refresh();
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (state) {
          ViewData(:final value) => plain(value.detail.name),
          ViewLoading() || ViewError() => '',
        }),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.refresh,
            onPressed: () => unawaited(refresh()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: switch (state) {
          ViewError(:final failure) when isUnknownRoute(failure) =>
            StateMessage(
              icon: Icons.info_outline,
              message: strings.pageNotOffered,
              announce: true,
            ),
          _ => RefreshIndicator(
            onRefresh: refresh,
            child: StateScaffold<PersonPage>(
              state: state,
              onRetry: () => unawaited(refresh()),
              builder: (context, page, {required isStale}) => _Person(
                source: source,
                page: page,
                onRetry: () => unawaited(refresh()),
              ),
            ),
          ),
        },
      ),
    );
  }
}

sealed class _Row {
  const _Row();
}

final class _Heading extends _Row {
  const _Heading(this.text);

  final String text;
}

final class _Credit extends _Row {
  const _Credit(this.credit);

  final PersonCredit credit;
}

final class _Unread extends _Row {
  const _Unread(this.failure);

  final ServiceFailure failure;
}

final class _Facts extends _Row {
  const _Facts(this.detail);

  final PersonDetail detail;
}

int _newestFirst(PersonCredit a, PersonCredit b) =>
    (b.title.year ?? 0).compareTo(a.title.year ?? 0);

class _Person extends StatelessWidget {
  const _Person({
    required this.source,
    required this.page,
    required this.onRetry,
  });

  final SeerrSource source;

  final PersonPage page;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final credits = page.credits;
    final cast = [...?credits?.cast]..sort(_newestFirst);
    final crew = [...?credits?.crew]..sort(_newestFirst);
    final rows = <_Row>[
      _Facts(page.detail),
      if (page.creditsFailure case final failure?) _Unread(failure),
      if (credits != null && cast.isEmpty && crew.isEmpty)
        _Heading(strings.personNoCredits),
      if (cast.isNotEmpty) ...[
        _Heading(strings.personActing),
        for (final credit in cast) _Credit(credit),
      ],
      if (crew.isNotEmpty) ...[
        _Heading(strings.personCrew),
        for (final credit in crew) _Credit(credit),
      ],
    ];
    return LayoutBuilder(
      builder: (context, constraints) => ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
        itemCount: rows.length,
        itemBuilder: (context, index) => switch (rows[index]) {
          _Facts(:final detail) => _PersonFacts(
            detail: detail,
            artwork: source.artwork,
          ),
          _Unread(:final failure) => Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Column(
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
            ),
          ),
          _Heading(:final text) => Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 4),
            child: Semantics(
              header: true,
              child: Text(text, style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          _Credit(:final credit) => TitleLine(
            source: source,
            title: credit.title,
            role: credit.role,
          ),
        },
      ),
    );
  }
}

class _PersonFacts extends StatelessWidget {
  const _PersonFacts({required this.detail, required this.artwork});

  final PersonDetail detail;

  final ArtworkLoader artwork;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final born = detail.birthday;
    final died = detail.deathday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PersonPortrait(photo: detail.portrait, artwork: artwork),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(plain(detail.name), style: theme.textTheme.titleLarge),
                  if (detail.department case final department?)
                    Text(strings.personKnownFor(plain(department))),
                  if (born != null)
                    Text(strings.personBorn(formatMediumDay(context, born))),
                  if (died != null)
                    Text(strings.personDied(formatMediumDay(context, died))),
                  if (detail.placeOfBirth case final place?)
                    Text(strings.personPlace(plain(place))),
                ],
              ),
            ),
          ],
        ),
        if (detail.biography case final biography?) ...[
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              strings.personBiography,
              style: theme.textTheme.titleMedium,
            ),
          ),
          Text(paragraphs(biography)),
        ],
      ],
    );
  }
}
