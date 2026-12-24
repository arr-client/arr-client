library;

import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'detail_parts.dart';
import 'page_facts.dart';
import 'readarr_actions.dart';
import 'readarr_actions_controller.dart';
import 'readarr_sources.dart';

enum BookPrimary { search, downloading, onShelf, unreleased }

BookPrimary? bookPrimaryOf(Book book, {required bool canSearch}) =>
    switch (book.state) {
      ItemState.downloading => BookPrimary.downloading,
      ItemState.downloaded => BookPrimary.onShelf,
      ItemState.unreleased => BookPrimary.unreleased,
      ItemState.needsAttention ||
      ItemState.partial ||
      ItemState.unmonitored ||
      ItemState.missing => canSearch ? BookPrimary.search : null,
    };

String? sharedFormat(ViewState<List<MediaFile>> files) {
  final read = switch (files) {
    ViewData(:final value) => value,
    ViewLoading() || ViewError() => null,
  };
  if (read == null) return null;
  final names = {for (final file in read) ?file.quality?.name};
  return names.length == 1 && names.single.isNotEmpty ? names.single : null;
}

const bookCoverShare = 0.5;

const bookCoverMax = 200.0;

const _coverGap = 4.0;

class BookHeader extends ConsumerWidget {
  const BookHeader({
    required this.sources,
    required this.book,
    required this.files,
    required this.isStale,
    super.key,
  });

  final ReadarrSources sources;

  final Book book;

  final ViewState<List<MediaFile>> files;

  final bool isStale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final target = MediaTarget(book.ref);
    final primary = bookPrimaryOf(
      book,
      canSearch: sources.commands.supports(CommandAction.search, target),
    );
    final searching =
        primary == BookPrimary.search &&
        ref.watch(
          readarrActionsProvider((sources, target)).select(
            (state) => state.commands[CommandAction.search]?.busy ?? false,
          ),
        );
    final author = book.parent;
    final year = book.releaseDate?.year ?? book.year;
    final pages = bookPagesOf(book);
    final facts = [
      if (year != null) NumberFormat('0', strings.localeName).format(year),
      if (pages != null) strings.pages(pages),
    ];
    final format = sharedFormat(files);
    final action = switch (primary) {
      BookPrimary.search => TitleAction.button(
        label: strings.bookSearchForIt,
        icon: Icons.search,
        onPressed: isStale || searching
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
      BookPrimary.downloading => TitleAction.status(
        label: ui.stateDownloading,
        icon: ItemState.downloading.stateIcon,
        tone: ItemState.downloading.tone(context),
      ),
      BookPrimary.onShelf => TitleAction.status(
        label: format == null
            ? strings.bookOnYourShelf
            : strings.bookOnYourShelfFormat(format),
        icon: ItemState.downloaded.stateIcon,
        tone: ItemState.downloaded.tone(context),
      ),
      BookPrimary.unreleased => TitleAction.status(
        label: switch (book.releaseDate) {
          final date? => strings.bookOutOn(
            formatMonthDay(context, DateTime(date.year, date.month, date.day)),
          ),
          null => ui.stateUnreleased,
        },
        icon: ItemState.unreleased.stateIcon,
        tone: ItemState.unreleased.tone(context),
      ),
      null => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BookCover(sources: sources, book: book),
        TitleHeader(
          compact: true,
          title: book.title,
          factLine: facts.isEmpty ? null : facts.join(strings.separator),
          chips: [
            if (author != null)
              _AuthorLink(
                name: book.parentTitle ?? strings.openAuthor,
                onTap: () =>
                    unawaited(context.push<void>(itemRoute(author).location)),
              ),
            if (primary == null || primary == BookPrimary.search)
              ItemStateLine(book.state),
          ],
          action: action,
        ),
      ],
    );
  }
}

class _AuthorLink extends StatelessWidget {
  const _AuthorLink({required this.name, required this.onTap});

  final String name;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      excludeSemantics: true,
      label: name,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.person_outline),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  name,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class BookCover extends StatelessWidget {
  const BookCover({required this.sources, required this.book, super.key});

  final ReadarrSources sources;

  final Book book;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = min(constraints.maxWidth * bookCoverShare, bookCoverMax);
      final picture = book.images
          .where((image) => image.type == MediaImageType.cover)
          .firstOrNull;
      final source = picture == null
          ? null
          : artworkImageOf(context, sources.artwork, picture);
      final pixels = (width * MediaQuery.devicePixelRatioOf(context)).ceil();
      return SizedBox(
        width: double.infinity,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (source != null)
              Positioned.fill(
                child: ExcludeSemantics(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Opacity(
                      opacity: 0.35,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: 24,
                          sigmaY: 24,
                          tileMode: TileMode.clamp,
                        ),
                        child: Image(
                          image: ResizeImage(
                            source,
                            width: pixels,
                            policy: ResizeImagePolicy.fit,
                          ),
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                          gaplessPlayback: true,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: _coverGap),
              child: Artwork(
                images: book.images,
                types: const [MediaImageType.cover],
                loader: sources.artwork,
                width: width,
                aspectRatio: 2 / 3,
                placeholder: Icons.menu_book_outlined,
              ),
            ),
          ],
        ),
      );
    },
  );
}
