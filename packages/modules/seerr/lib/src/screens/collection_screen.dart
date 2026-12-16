import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'extras_controllers.dart';
import 'seerr_source.dart';
import 'title_extras.dart';
import 'title_line.dart';

class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({required this.source, required this.id, super.key});

  final SeerrSource source;

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = SeerrLocalizations.of(context);
    final key = (source, id);
    final state = ref.watch(collectionProvider(key));
    Future<void> refresh() =>
        ref.read(collectionProvider(key).notifier).refresh();
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (state) {
          ViewData(:final value) => plain(value.name),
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
            child: StateScaffold<TitleCollection>(
              state: state,
              onRetry: () => unawaited(refresh()),
              builder: (context, collection, {required isStale}) =>
                  _Collection(source: source, collection: collection),
            ),
          ),
        },
      ),
    );
  }
}

class _Collection extends StatelessWidget {
  const _Collection({required this.source, required this.collection});

  final SeerrSource source;

  final TitleCollection collection;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(screenMargin(constraints.maxWidth)),
        children: [
          Text(plain(collection.name), style: theme.textTheme.titleLarge),
          if (collection.overview case final overview?
              when overview.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(paragraphs(overview)),
          ],
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(
              strings.collectionParts,
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (collection.parts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(strings.collectionEmpty),
            ),
          for (final part in collection.parts)
            TitleLine(source: source, title: part),
        ],
      ),
    );
  }
}
