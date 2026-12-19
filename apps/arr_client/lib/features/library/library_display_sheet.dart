library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_display_data.dart';
import 'library_toolbar.dart';

Future<void> showLibraryDisplay(
  BuildContext context,
  MediaKind kind,
  LibraryLayout layout,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => LibraryDisplaySheet(kind: kind, layout: layout),
);

extension LibraryDetailLook on LibraryDetail {
  String label(AppLocalizations strings) => switch (this) {
    LibraryDetail.title => strings.libraryDisplayTitle,
    LibraryDetail.monitored => strings.libraryDisplayMonitored,
    LibraryDetail.network => strings.libraryDisplayNetwork,
    LibraryDetail.qualityProfile => strings.libraryDisplayQualityProfile,
    LibraryDetail.previousAiring => strings.libraryDisplayPreviousAiring,
    LibraryDetail.added => strings.libraryDisplayAdded,
    LibraryDetail.seasons => strings.libraryDisplaySeasons,
    LibraryDetail.path => strings.libraryDisplayPath,
    LibraryDetail.size => strings.libraryDisplaySize,
    LibraryDetail.tags => strings.libraryDisplayTags,
    LibraryDetail.searchAction => strings.libraryDisplaySearchAction,
    LibraryDetail.progress => strings.libraryDisplayProgress,
    LibraryDetail.year => strings.libraryDisplayYear,
    LibraryDetail.runtime => strings.libraryDisplayRuntime,
    LibraryDetail.rating => strings.libraryDisplayRating,
    LibraryDetail.certification => strings.libraryDisplayCertification,
    LibraryDetail.inCinemas => strings.libraryDisplayInCinemas,
    LibraryDetail.digitalRelease => strings.libraryDisplayDigitalRelease,
    LibraryDetail.physicalRelease => strings.libraryDisplayPhysicalRelease,
    LibraryDetail.albums => strings.libraryDisplayAlbums,
    LibraryDetail.books => strings.libraryDisplayBooks,
    LibraryDetail.lastBook => strings.libraryDisplayLastBook,
    LibraryDetail.releaseDate => strings.libraryDisplayReleaseDate,
    LibraryDetail.next => strings.libraryDisplayNext,
  };
}

extension PosterSizeLook on PosterSize {
  String label(AppLocalizations strings) => switch (this) {
    PosterSize.small => strings.libraryPosterSmall,
    PosterSize.medium => strings.libraryPosterMedium,
    PosterSize.large => strings.libraryPosterLarge,
  };
}

class LibraryDisplaySheet extends ConsumerWidget {
  const LibraryDisplaySheet({
    required this.kind,
    required this.layout,
    super.key,
  });

  final MediaKind kind;
  final LibraryLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final displays = ref.watch(libraryDisplayProvider(kind));
    final notifier = ref.read(libraryDisplayProvider(kind).notifier);
    final display = displays.of(layout, kind: kind);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              strings.libraryDisplayOptionsFor(layout.label(strings)),
              style: theme.textTheme.titleLarge,
            ),
          ),
          if (LibraryDisplay.offersPosterSize(layout)) ...[
            const SizedBox(height: 16),
            Text(strings.libraryPosterSize, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final size in PosterSize.values)
                  WrappingChip.choice(
                    label: size.label(strings),
                    selected: display.posterSize == size,
                    onSelected: (_) =>
                        notifier.change(layout, display.withPosterSize(size)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          for (final detail in LibraryDisplay.offered(layout, kind: kind))
            if (detail != LibraryDetail.progress ||
                kind == MediaKind.series ||
                kind == MediaKind.artist ||
                kind == MediaKind.author)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(detail.label(strings)),
                value: display.shows(detail),
                onChanged: (on) =>
                    notifier.change(layout, display.withDetail(detail, on: on)),
              ),
          const SizedBox(height: 8),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            overflowSpacing: 8,
            overflowAlignment: OverflowBarAlignment.end,
            children: [
              TextButton(
                onPressed:
                    display == LibraryDisplay.defaultsFor(layout, kind: kind)
                    ? null
                    : () => notifier.reset(layout),
                child: Text(strings.libraryDisplayReset),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(strings.libraryDisplayDone),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
