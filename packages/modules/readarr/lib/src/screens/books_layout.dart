library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import 'readarr_sources.dart';

final booksLayoutProvider =
    NotifierProvider.family<
      BooksLayoutController,
      CoversLayout,
      ReadarrSources
    >(BooksLayoutController.new);

class BooksLayoutController extends Notifier<CoversLayout> {
  BooksLayoutController(this.sources);

  final ReadarrSources sources;

  var _chosen = false;

  @override
  CoversLayout build() {
    unawaited(_load());
    return CoversLayout.covers;
  }

  Future<void> _load() async {
    final scope = sources.booksLayout;
    if (scope == null) return;
    final CoversLayout saved;
    try {
      saved = await scope.read();
    } on Object {
      return;
    }
    if (ref.mounted && !_chosen) state = saved;
  }

  Future<void> choose(CoversLayout layout) async {
    _chosen = true;
    state = layout;
    try {
      await sources.booksLayout?.save(layout);
    } on Object {
      return;
    }
  }
}

class BooksLayoutToggle extends ConsumerWidget {
  const BooksLayoutToggle({required this.sources, super.key});

  final ReadarrSources sources;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ReadarrLocalizations.of(context);
    final layout = ref.watch(booksLayoutProvider(sources));
    final covers = layout == CoversLayout.covers;
    final next = covers ? CoversLayout.list : CoversLayout.covers;
    final tooltip = covers
        ? strings.booksShowListTooltip
        : strings.booksShowCoversTooltip;
    void choose() =>
        unawaited(ref.read(booksLayoutProvider(sources).notifier).choose(next));
    return Tooltip(
      message: tooltip,
      child: Semantics(
        label: tooltip,
        button: true,
        excludeSemantics: true,
        onTap: choose,
        child: TextButton.icon(
          key: const ValueKey('books-layout-toggle'),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: choose,
          icon: Icon(covers ? Icons.view_list_outlined : Icons.grid_view),
          label: Text(covers ? strings.booksShowList : strings.booksShowCovers),
        ),
      ),
    );
  }
}
