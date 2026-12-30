library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../artwork/row_thumbnail.dart';
import 'calendar_look.dart';
import 'calendar_options_data.dart';
import 'calendar_search.dart';
import 'merge.dart';
import 'service_answer.dart';
import 'today.dart';

class ReleaseTile extends ConsumerWidget {
  const ReleaseTile({
    required this.release,
    required this.showService,
    this.swipe = false,
    super.key,
  });

  final DatedRelease release;

  final bool showService;

  final bool swipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = release.event;
    if (event.slot == null) return _PlainTile(release, showService, swipe);
    final now = ref.watch(nowProvider);
    return release.members.length > 1
        ? _CollapsedTile(
            release,
            showService: showService,
            now: now,
            swipe: swipe,
          )
        : _EpisodeTile(
            release,
            showService: showService,
            now: now,
            swipe: swipe,
          );
  }
}

typedef _Details = ({String shown, String spoken});

_Details _details(
  BuildContext context,
  CalendarEvent event,
  String service,
  bool showService,
) {
  final strings = AppLocalizations.of(context);
  final timed = event.dateKind == CalendarDateKind.airDate;
  final kind = timed ? null : releaseKindLabel(strings, event.dateKind);
  String join(Iterable<String?> parts) =>
      parts.whereType<String>().where((part) => part.isNotEmpty).join(' · ');
  return (
    shown: join([
      if (timed) formatTime(context, event.date),
      kind,
      if (showService) service,
    ]),
    spoken: join([
      if (timed) formatSpokenWhen(context, event.date),
      kind,
      if (showService) service,
    ]),
  );
}

class _PlainTile extends ConsumerWidget {
  const _PlainTile(this.release, this.showService, this.swipe);

  final DatedRelease release;

  final bool showService;

  final bool swipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = release.event;
    final details = _details(context, event, release.service, showService);
    final search = ReleaseSearch.of(
      context,
      ref,
      event,
      ref.watch(nowProvider),
    );
    return _Searchable(
      search: search,
      release: release,
      swipe: swipe,
      child: StateAccent(
        state: event.state,
        child: ListTile(
          tileColor: StateAccent.tint(context, event.state),
          leading: StateLeading(
            thumbnail: _thumbnail(event.itemRef, event.images, event.title),
            icon: _mediaIcon(event.itemRef.kind),
            badge: StateBadge.item(
              context,
              event.state,
              announce: !event.state.needsWord,
            ),
          ),
          title: Text(event.title),
          subtitle: _Subtitle(
            details: details,
            chips: [if (event.state.needsWord) ItemStateLine(event.state)],
          ),
          onTap: () => openItem(context, ref, event.itemRef, event.title),
          onLongPress: search.onLongPress,
        ),
      ),
    );
  }
}

class _Searchable extends StatelessWidget {
  const _Searchable({
    required this.search,
    required this.release,
    required this.swipe,
    required this.child,
  });

  final ReleaseSearch search;

  final DatedRelease release;

  final bool swipe;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!search.offered) return child;
    final event = release.event;
    final onSearch = search.onSearch;
    return Semantics(
      customSemanticsActions: search.actions,
      onLongPressHint: AppLocalizations.of(context).calendarSearchMenuHint,
      child: swipe && onSearch != null
          ? SwipeActions(
              dismissKey: ValueKey((
                release.service,
                event.itemRef,
                event.date,
              )),
              start: RowAction(
                icon: Icons.search,
                label: UiLocalizations.of(context).rowActionSearch,
                spoken: AppLocalizations.of(context)
                    .wantedSearchItem(event.title),
                onInvoke: onSearch,
              ),
              child: child,
            )
          : child,
    );
  }
}

class _Subtitle extends StatelessWidget {
  const _Subtitle({required this.details, required this.chips});

  final _Details details;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (details.shown.isNotEmpty)
        Text(details.shown, semanticsLabel: details.spoken),
      if (chips.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(spacing: 4, runSpacing: 4, children: chips),
        ),
    ],
  );
}

class _EpisodeTile extends ConsumerWidget {
  const _EpisodeTile(
    this.release, {
    required this.showService,
    required this.now,
    required this.swipe,
  });

  final DatedRelease release;

  final bool showService;

  final DateTime now;

  final bool swipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(calendarOptionsProvider);
    final event = release.event;
    final status = event.status(now)!;
    final details = _details(context, event, release.service, showService);
    final markers = orderedMarkers(event.slot!.markers);
    final title = options.showEpisodeInformation
        ? event.title
        : event.groupTitle ?? event.title;
    final search = ReleaseSearch.of(context, ref, event, now);
    return _Searchable(
      search: search,
      release: release,
      swipe: swipe,
      child: StateAccent.toned(
        tone: status.tone(context),
        child: ListTile(
          tileColor: status.tone(context).container,
          leading: StateLeading(
            thumbnail: EpisodeThumbnail(
              instanceId: event.itemRef.instanceId,
              images: event.images,
              title: event.title,
            ),
            badge: status.badge(context, announce: !status.needsWord),
          ),
          title: Text(title),
          subtitle: _Subtitle(
            details: details,
            chips: [
              ?status.tag(context),
              for (final marker in markers) MarkerChip(marker),
            ],
          ),
          onTap: () => openItem(context, ref, event.itemRef, event.title),
          onLongPress: search.onLongPress,
        ),
      ),
    );
  }
}

const _urgency = [
  CalendarStatus.missing,
  CalendarStatus.onAir,
  CalendarStatus.downloading,
  CalendarStatus.unaired,
  CalendarStatus.unmonitored,
  CalendarStatus.downloaded,
];

Map<CalendarStatus, int> statusCounts(
  Iterable<CalendarEvent> events,
  DateTime now,
) {
  final counts = <CalendarStatus, int>{};
  for (final event in events) {
    if (event.status(now) case final status?) {
      counts.update(status, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  return {for (final status in _urgency) status: ?counts[status]};
}

class _CollapsedTile extends ConsumerStatefulWidget {
  const _CollapsedTile(
    this.release, {
    required this.showService,
    required this.now,
    required this.swipe,
  });

  final DatedRelease release;

  final bool showService;

  final DateTime now;

  final bool swipe;

  @override
  ConsumerState<_CollapsedTile> createState() => _CollapsedTileState();
}

class _CollapsedTileState extends ConsumerState<_CollapsedTile> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final release = widget.release;
    final event = release.event;
    final counts = statusCounts(release.members, widget.now);
    final urgent = counts.keys.first;
    final markers = orderedMarkers({
      for (final member in release.members) ...member.slot!.markers,
    });
    final details = _details(
      context,
      event,
      release.service,
      widget.showService,
    );
    final count = strings.calendarEpisodeCount(release.members.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StateAccent.toned(
          tone: urgent.tone(context),
          child: Semantics(
            onTapHint: _open
                ? strings.calendarCollapsedHide
                : strings.calendarCollapsedShow,
            child: ListTile(
              tileColor: urgent.tone(context).container,
              leading: StateLeading(
                thumbnail: EpisodeThumbnail(
                  instanceId: event.itemRef.instanceId,
                  images: event.images,
                  title: event.groupTitle ?? event.title,
                ),
                badge: urgent.badge(
                  context,
                  announce: !(urgent.needsWord || counts.length > 1),
                ),
              ),
              title: Text(event.groupTitle ?? event.title),
              subtitle: _Subtitle(
                details: (
                  shown: [
                    count,
                    if (details.shown.isNotEmpty) details.shown,
                  ].join(' · '),
                  spoken: [
                    count,
                    if (details.spoken.isNotEmpty) details.spoken,
                  ].join(' · '),
                ),
                chips: [
                  for (final MapEntry(:key, :value) in counts.entries)
                    if (counts.length > 1 || key.needsWord)
                      StatusChip(key, count: value),
                  for (final marker in markers) MarkerChip(marker),
                ],
              ),
              trailing: Icon(_open ? Icons.expand_less : Icons.expand_more),
              onTap: () => setState(() => _open = !_open),
            ),
          ),
        ),
        if (_open)
          for (final member in release.members)
            ReleaseTile(
              release: (
                event: member,
                service: release.service,
                members: [member],
              ),
              showService: widget.showService,
              swipe: widget.swipe,
            ),
      ],
    );
  }
}

class ImportTile extends ConsumerWidget {
  const ImportTile({required this.entry, required this.showService, super.key});

  final DatedImport entry;
  final bool showService;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = entry.item;
    final itemRef = item.itemRef;
    return StateAccent(
      state: ItemState.downloaded,
      child: ListTile(
        tileColor: StateAccent.tint(context, ItemState.downloaded),
        leading: StateLeading(
          thumbnail: itemRef == null
              ? null
              : _thumbnail(itemRef, item.images, item.title),
          icon: itemRef == null
              ? Icons.insert_drive_file_outlined
              : _mediaIcon(itemRef.kind),
          badge: StateBadge.item(context, ItemState.downloaded),
        ),
        title: Text(item.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              [
                formatTime(context, item.importedAt),
                ?item.quality?.name,
                if (showService) entry.service,
              ].join(' · '),
              semanticsLabel: [
                formatSpokenWhen(context, item.importedAt),
                ?item.quality?.name,
                if (showService) entry.service,
              ].join(' · '),
            ),
          ],
        ),
        onTap: itemRef == null
            ? null
            : () => openItem(context, ref, itemRef, item.title),
      ),
    );
  }
}

String? itemLocationOf(WidgetRef ref, ItemRef item, String title) {
  final library = ref
      .read(scopeProvider)
      ?.instance(item.instanceId)
      ?.capability(CapabilityKind.library);
  if (library == null) return null;
  try {
    return library.detailRoute(item).location;
  } on UnimplementedError {
    return itemPlaceholderLocation(item.instanceId, title);
  }
}

void openItem(BuildContext context, WidgetRef ref, ItemRef item, String title) {
  final location = itemLocationOf(ref, item, title);
  if (location != null) unawaited(context.push<void>(location));
}

class CalendarNote extends StatelessWidget {
  const CalendarNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenMargin(MediaQuery.sizeOf(context).width),
        vertical: 8,
      ),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class ServiceNotice<T> extends StatelessWidget {
  const ServiceNotice({required this.answer, required this.onRetry, super.key});

  final ServiceAnswer<T> answer;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final failure = answer.failure;
    final fetchedAt = answer.fetchedAt;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: theme.colorScheme.surfaceContainerHigh,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(margin, 8, margin, 0),
              child: Text(answer.name, style: theme.textTheme.titleSmall),
            ),
            if (answer.value != null && fetchedAt != null)
              StaleNotice(
                staleness: Staleness(fetchedAt: fetchedAt, failure: failure),
                onRetry: onRetry,
              )
            else
              Padding(
                padding: EdgeInsets.symmetric(horizontal: margin, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (failure != null)
                      Semantics(
                        liveRegion: true,
                        child: Text(failureMessage(context, failure)),
                      ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: onRetry,
                        child: Text(
                          UiLocalizations.of(context).retry,
                          semanticsLabel: AppLocalizations.of(context)
                              .calendarRetryService(answer.name),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget? _thumbnail(ItemRef ref, List<MediaImage> images, String title) =>
    switch (ref.kind) {
      MediaKind.episode => EpisodeThumbnail(
        instanceId: ref.instanceId,
        images: images,
        title: title,
      ),
      MediaKind.album when images.isNotEmpty => CoverThumbnail(
        instanceId: ref.instanceId,
        images: images,
      ),
      _ when images.isNotEmpty => PosterThumbnail(
        instanceId: ref.instanceId,
        kind: ref.kind,
        images: images,
        title: title,
      ),
      _ => null,
    };

IconData _mediaIcon(MediaKind kind) => switch (kind) {
  MediaKind.movie => Icons.movie_outlined,
  MediaKind.series || MediaKind.episode => Icons.theaters_outlined,
  MediaKind.artist ||
  MediaKind.album ||
  MediaKind.track => Icons.album_outlined,
  MediaKind.author || MediaKind.book => Icons.book_outlined,
};

String? releaseKindLabel(AppLocalizations strings, CalendarDateKind kind) =>
    switch (kind) {
      CalendarDateKind.inCinemas => strings.calendarInCinemas,
      CalendarDateKind.digitalRelease => strings.calendarDigitalRelease,
      CalendarDateKind.physicalRelease => strings.calendarPhysicalRelease,
      CalendarDateKind.airDate => strings.calendarAirs,
      CalendarDateKind.releaseDate => strings.calendarReleased,
      CalendarDateKind.unknown => null,
    };
