library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'book_row_controller.dart';
import 'detail_parts.dart';
import 'page_facts.dart';
import 'readarr_sources.dart';

const _target = 48.0;

class BookRow extends ConsumerWidget {
  const BookRow({
    required this.sources,
    required this.book,
    required this.author,
    required this.authorName,
    required this.isStale,
    this.position,
    super.key,
  });

  final ReadarrSources sources;

  final Book book;

  final ItemRef author;

  final String authorName;

  final bool isStale;

  final String? position;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final key = (sources, book.ref, author);
    final state = ref.watch(bookRowProvider(key));
    final monitored = state.monitored ?? book.monitored;
    final released = book.releaseDate;
    final number = position;
    final canSearch = sources.commands.supports(
      CommandAction.search,
      MediaTarget(book.ref),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        semanticContainer: false,
        child: StateAccent(
          state: book.state,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              StateAccent.barWidth + 8,
              0,
              8,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Artwork(
                    images: book.images,
                    types: const [MediaImageType.cover],
                    loader: sources.artwork,
                    width: 40,
                    aspectRatio: 2 / 3,
                    placeholder: Icons.menu_book_outlined,
                  ),
                  title: Text(book.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (number != null)
                        Text(strings.seriesPosition(number))
                      else if (book.seriesTitle case final series?)
                        Text(series),
                      if (released != null)
                        Text(
                          strings.bookReleased(releaseDay(context, released)),
                        ),
                      ItemStateLine(book.state),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => unawaited(
                    context.push<void>(itemRoute(book.ref).location),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: MonitorToggle(
                        label: strings.bookMonitorSwitch(book.title),
                        value: monitored,
                        saving: state.saving,
                        onChanged: isStale
                            ? null
                            : (value) => unawaited(
                                setBookMonitored(
                                  context,
                                  ref,
                                  sources,
                                  book,
                                  author,
                                  monitored: value,
                                ),
                              ),
                      ),
                    ),
                    if (canSearch)
                      IconButton(
                        constraints: const BoxConstraints(
                          minWidth: _target,
                          minHeight: _target,
                        ),
                        tooltip: strings.bookSearchTooltip(book.title),
                        icon: const Icon(Icons.search),
                        onPressed: isStale || state.searching
                            ? null
                            : () => unawaited(
                                searchBook(
                                  context,
                                  ref,
                                  sources,
                                  book,
                                  author,
                                  authorName,
                                ),
                              ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> setBookMonitored(
  BuildContext context,
  WidgetRef ref,
  ReadarrSources sources,
  Book book,
  ItemRef author, {
  required bool monitored,
}) {
  final strings = ReadarrLocalizations.of(context);
  final provider = bookRowProvider((sources, book.ref, author));
  if (ref.read(provider).saving) return Future.value();
  final controller = ref.read(provider.notifier);
  return runAction<void>(
    context,
    action: () => controller.setMonitored(monitored),
    acceptedMessage: monitored
        ? strings.bookMonitorOnAccepted
        : strings.bookMonitorOffAccepted,
    onRefresh: () {},
    onGone: () {},
  );
}

Future<void> searchBook(
  BuildContext context,
  WidgetRef ref,
  ReadarrSources sources,
  Book book,
  ItemRef author,
  String authorName,
) async {
  final strings = ReadarrLocalizations.of(context);
  final controller = ref.read(
    bookRowProvider((sources, book.ref, author)).notifier,
  );
  if (!controller.beginSearch()) return;
  final confirmed = await showConfirmDialog(
    context,
    title: strings.searchBookTitle(book.title),
    target: strings.searchBookTarget(authorName, book.title),
    consequence: strings.searchBookConsequence,
    confirmLabel: strings.searchBookConfirm,
    destructive: false,
  );
  if (!confirmed || !context.mounted) {
    controller.endSearch();
    return;
  }
  await runAction<Command>(
    context,
    action: controller.search,
    acceptedMessage: commandAcceptedMessage(
      UiLocalizations.of(context),
      CommandAction.search,
    ),
    onRefresh: () {},
    onGone: () {},
  );
}
