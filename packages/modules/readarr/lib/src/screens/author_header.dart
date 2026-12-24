library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import 'readarr_actions.dart';
import 'readarr_actions_controller.dart';
import 'readarr_sources.dart';

enum AuthorPrimary { search, downloading, haveAll, unreleased }

AuthorPrimary? authorPrimaryOf(Author author, {required bool canSearch}) =>
    switch (author.state) {
      ItemState.downloading => AuthorPrimary.downloading,
      ItemState.downloaded => AuthorPrimary.haveAll,
      ItemState.unreleased => AuthorPrimary.unreleased,
      ItemState.needsAttention ||
      ItemState.partial ||
      ItemState.unmonitored ||
      ItemState.missing => canSearch ? AuthorPrimary.search : null,
    };

int? downloadingBooks(List<Book>? books) {
  if (books == null) return null;
  final count = books.where((book) => book.state == ItemState.downloading);
  return count.isEmpty ? null : count.length;
}

int seriesCountOf(List<Book> books) => {
  for (final book in books)
    if (book.seriesTitle case final title? when title.isNotEmpty) title,
}.length;

MediaImage? _firstOf(List<MediaImage> images, List<MediaImageType> types) =>
    [for (final type in types) ...images.where((image) => image.type == type)]
        .firstOrNull;

class AuthorHeader extends ConsumerWidget {
  const AuthorHeader({
    required this.sources,
    required this.author,
    required this.books,
    required this.isStale,
    super.key,
  });

  final ReadarrSources sources;

  final Author author;

  final ViewState<List<Book>> books;

  final bool isStale;

  static bool offersSearch(ReadarrSources sources, Author author) =>
      authorPrimaryOf(
        author,
        canSearch: sources.commands.supports(
          CommandAction.search,
          MediaTarget(author.ref),
        ),
      ) ==
      AuthorPrimary.search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final target = MediaTarget(author.ref);
    final primary = authorPrimaryOf(
      author,
      canSearch: sources.commands.supports(CommandAction.search, target),
    );
    final searching = primary == AuthorPrimary.search
        ? ref.watch(
            readarrActionsProvider((sources, target))
                .select((state) => state.commands[CommandAction.search]?.busy),
          )
        : null;
    final list = switch (books) {
      ViewData(:final value) => value,
      ViewLoading() || ViewError() => null,
    };
    final lastYear = author.lastBook?.year;
    final facts = [
      if (author.bookCount > 0) strings.authorBookCountFact(author.bookCount),
      if (list != null && seriesCountOf(list) > 0)
        strings.authorSeriesCountFact(seriesCountOf(list)),
      if (lastYear != null) strings.authorLastReleaseFact('$lastYear'),
    ];
    final sharp = _firstOf(author.images, const [
      MediaImageType.fanart,
      MediaImageType.banner,
    ]);
    final portrait = sharp != null
        ? null
        : _firstOf(author.images, const [
            MediaImageType.poster,
            MediaImageType.cover,
          ]);
    final backdropImage = sharp ?? portrait;
    final backdrop = backdropImage == null
        ? null
        : artworkImageOf(context, sources.artwork, backdropImage);
    final action = switch (primary) {
      AuthorPrimary.search => TitleAction.button(
        label: strings.authorSearchMissing,
        icon: Icons.search,
        onPressed: isStale || (searching ?? false)
            ? null
            : () => unawaited(
                startReadarrCommand(
                  context,
                  ref,
                  sources,
                  target,
                  CommandAction.search,
                ),
              ),
      ),
      AuthorPrimary.downloading => TitleAction.status(
        label: switch (downloadingBooks(list)) {
          final count? => strings.authorDownloadingBooks(count),
          null => strings.authorDownloadingSome,
        },
        icon: ItemState.downloading.stateIcon,
        tone: ItemState.downloading.tone(context),
      ),
      AuthorPrimary.haveAll => TitleAction.status(
        label: strings.authorHaveAllBooks(author.bookCount),
        icon: ItemState.downloaded.stateIcon,
        tone: ItemState.downloaded.tone(context),
      ),
      AuthorPrimary.unreleased => TitleAction.status(
        label: ui.stateUnreleased,
        icon: ItemState.unreleased.stateIcon,
        tone: ItemState.unreleased.tone(context),
      ),
      null => null,
    };
    return TitleHeader(
      title: author.title,
      backdrop: backdrop,
      blurBackdrop: portrait != null,
      poster: ArtworkPoster(
        kind: MediaKind.author,
        images: author.images,
        artwork: sources.artwork,
        width: TitleHeader.posterWidth,
        title: author.title,
        full: true,
      ),
      heroTag: ('title-poster', author.ref),
      factLine: facts.isEmpty ? null : facts.join(strings.separator),
      chips: [
        if (primary == null || primary == AuthorPrimary.search)
          ItemStateLine(author.state),
      ],
      action: action,
    );
  }
}
