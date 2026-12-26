library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';

enum BookAction { none, search, monitor }

@immutable
class BookRailItem {
  const BookRailItem({
    required this.book,
    required this.reason,
    this.action = BookAction.none,
  });

  final Book book;

  final String reason;

  final BookAction action;
}

typedef BookRailTap = void Function(Book book);

typedef BookRailAct = void Function(Book book, BookAction action);

PosterChip stateChip(BuildContext context, ItemState state) => PosterChip(
  icon: state.stateIcon,
  label: state.stateLabel(UiLocalizations.of(context)),
);

const _buttonHeight = 48.0;

class BookRail extends StatelessWidget {
  const BookRail({
    required this.title,
    required this.items,
    required this.artwork,
    required this.onOpen,
    required this.onAct,
    this.note,
    this.readAt,
    this.busy = const {},
    this.actionsOff = false,
    this.footer = const [],
    super.key,
  });

  final String title;

  final String? note;

  final List<BookRailItem> items;

  final ArtworkLoader? artwork;

  final BookRailTap onOpen;

  final BookRailAct onAct;

  final DateTime? readAt;

  final Set<ItemRef> busy;

  final bool actionsOff;

  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final cardHeight = PosterCard.heightFor(
      context,
      width: width,
      reason: true,
    );
    final acts = items.any((item) => item.action != BookAction.none);
    final height = cardHeight + (acts ? _buttonHeight : 0);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.posterRailLabel(title, items.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(title: title, note: note, readAt: readAt),
          const SizedBox(height: 8),
          SizedBox(
            height: height,
            child: FocusTraversalGroup(
              policy: ReadingOrderTraversalPolicy(),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemExtent: width + PosterCard.gap,
                padding: const EdgeInsetsDirectional.only(
                  start: PosterRail.margin,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: PosterCard.gap,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PosterCard(
                          key: ValueKey((item.book.ref, title)),
                          kind: MediaKind.book,
                          images: item.book.images,
                          artwork: artwork,
                          title: item.book.title,
                          width: width,
                          reason: item.reason,
                          chip: stateChip(context, item.book.state),
                          index: index,
                          count: items.length,
                          onTap: () => onOpen(item.book),
                        ),
                        if (item.action != BookAction.none)
                          _ActionButton(
                            book: item.book,
                            action: item.action,
                            busy: actionsOff || busy.contains(item.book.ref),
                            onAct: onAct,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          ...footer,
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, this.note, this.readAt});

  final String title;

  final String? note;

  final DateTime? readAt;

  @override
  Widget build(BuildContext context) {
    final text = note;
    final stamp = readAt;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: PosterRail.margin,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: CinemaText.railHeading(context)),
          ),
          if (stamp != null) ReadStamp(readAt: stamp),
          if (text != null) Text(text, style: CinemaText.reason(context)),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.book,
    required this.action,
    required this.busy,
    required this.onAct,
  });

  final Book book;

  final BookAction action;

  final bool busy;

  final BookRailAct onAct;

  @override
  Widget build(BuildContext context) {
    final l10n = UiLocalizations.of(context);
    final strings = AppLocalizations.of(context);
    final search = action == BookAction.search;
    final label = search ? l10n.rowActionSearch : l10n.rowActionMonitor;
    final spoken = search
        ? strings.wantedSearchItem(book.title)
        : strings.wantedMonitorItem(book.title);
    return SizedBox(
      height: _buttonHeight,
      child: TextButton(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, _buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: AlignmentDirectional.centerStart,
        ),
        onPressed: busy ? null : () => onAct(book, action),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(label, maxLines: 1, semanticsLabel: spoken),
        ),
      ),
    );
  }
}

class BookSkeletonRail extends StatelessWidget {
  const BookSkeletonRail({required this.title, required this.label, super.key});

  final String title;

  final String label;

  @override
  Widget build(BuildContext context) {
    final width = PosterCard.widthFor(MediaQuery.sizeOf(context).width);
    final height = width * 1.5;
    final tone = CinemaColors.of(context).raisedHigh;
    return Semantics(
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Heading(title: title),
            const SizedBox(height: 8),
            SizedBox(
              height: height,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                itemExtent: width + PosterCard.gap,
                padding: const EdgeInsetsDirectional.only(
                  start: PosterRail.margin,
                ),
                itemCount: 4,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: PosterCard.gap,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tone,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
