import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'extras_controllers.dart';
import 'follow_person.dart';
import 'person_credits.dart';
import 'person_photo.dart';
import 'seerr_source.dart';
import 'title_extras.dart';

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
                isStale: isStale,
                onRetry: () => unawaited(refresh()),
              ),
            ),
          ),
        },
      ),
    );
  }
}

class _Person extends StatefulWidget {
  const _Person({
    required this.source,
    required this.page,
    required this.isStale,
    required this.onRetry,
  });

  final SeerrSource source;

  final PersonPage page;

  final bool isStale;

  final VoidCallback onRetry;

  @override
  State<_Person> createState() => _PersonState();
}

class _PersonState extends State<_Person> {
  var _filter = CreditFilter.all;

  final _open = <String>{};

  void _toggle(String section) => setState(
    () => _open.contains(section) ? _open.remove(section) : _open.add(section),
  );

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final page = widget.page;
    final credits = page.credits;
    final cast = newestFirst([...?credits?.cast]);
    final crew = newestFirst([...?credits?.crew]);
    final every = [...cast, ...crew];
    final counts = {
      for (final filter in CreditFilter.values)
        filter: every.where((credit) => creditMatches(filter, credit)).length,
    };
    final shownCast = [
      for (final credit in cast)
        if (creditMatches(_filter, credit)) credit,
    ];
    final shownCrew = [
      for (final credit in crew)
        if (creditMatches(_filter, credit)) credit,
    ];
    final none = credits != null && every.isEmpty;
    final filteredOut =
        every.isNotEmpty && shownCast.isEmpty && shownCrew.isEmpty;
    CreditSection section(
      String key,
      String heading,
      List<PersonCredit> list,
    ) => CreditSection(
      heading: heading,
      source: widget.source,
      credits: list,
      expanded: _open.contains(key),
      onToggle: () => _toggle(key),
      isStale: widget.isStale,
      onChanged: widget.onRetry,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(margin, margin, margin, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PersonFacts(detail: page.detail, source: widget.source),
                    if (page.creditsFailure case final failure?)
                      _Unread(failure: failure, onRetry: widget.onRetry),
                    if (none) _Heading(strings.personNoCredits),
                  ],
                ),
              ),
            ),
            if (every.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: CreditFilterRow(
                    selected: _filter,
                    counts: counts,
                    onSelected: (filter) => setState(() => _filter = filter),
                  ),
                ),
              ),
            if (filteredOut)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: margin),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(strings.personFilterNone),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () =>
                            setState(() => _filter = CreditFilter.all),
                        child: Text(strings.personFilterClear),
                      ),
                    ],
                  ),
                ),
              ),
            if (shownCast.isNotEmpty)
              ...section(
                'cast',
                strings.personActing,
                shownCast,
              ).slivers(context),
            if (shownCrew.isNotEmpty)
              ...section(
                'crew',
                strings.personCrew,
                shownCrew,
              ).slivers(context),
            SliverToBoxAdapter(child: SizedBox(height: margin)),
          ],
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    ),
  );
}

class _Unread extends StatelessWidget {
  const _Unread({required this.failure, required this.onRetry});

  final ServiceFailure failure;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    return Padding(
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
    );
  }
}

class _PersonFacts extends StatelessWidget {
  const _PersonFacts({required this.detail, required this.source});

  final PersonDetail detail;

  final SeerrSource source;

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
            PersonPortrait(photo: detail.portrait, artwork: source.artwork),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(plain(detail.name), style: theme.textTheme.titleLarge),
                  FollowPerson(source: source, detail: detail),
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
