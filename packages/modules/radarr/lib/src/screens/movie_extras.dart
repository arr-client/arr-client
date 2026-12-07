library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import '../models/collection_record.dart';
import 'movie_detail_controller.dart';
import 'movie_detail_sections.dart';

final extraFilesProvider = FutureProvider.autoDispose
    .family<Result<List<ExtraFile>, ServiceFailure>, MovieDetailSource>(
      (ref, source) => source.files.extraFiles(source.item),
    );

class MovieExtras extends ConsumerWidget {
  const MovieExtras({required this.source, required this.offline, super.key});

  final MovieDetailSource source;

  final bool offline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = RadarrLocalizations.of(context);
    final provider = extraFilesProvider(source);
    final read = ref.watch(provider);
    final result = read.value;
    switch (result) {
      case null:
        if (read.hasError || offline) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 24),
          child: LinearProgressIndicator(
            semanticsLabel: UiLocalizations.of(context).loading,
          ),
        );
      case Err(:final error):
        if (offline) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionHeading(strings.movieExtrasHeading),
            Text(strings.movieExtrasFailed),
            Text(failureMessage(context, error)),
            TextButton(
              onPressed: () => ref.invalidate(provider),
              child: Text(strings.movieRetryExtras),
            ),
          ],
        );
      case Ok(:final value):
        if (value.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeading(strings.movieExtrasHeading),
            for (final file in value) _ExtraRow(file: file),
          ],
        );
    }
  }
}

class _ExtraRow extends StatelessWidget {
  const _ExtraRow({required this.file});

  final ExtraFile file;

  @override
  Widget build(BuildContext context) {
    final strings = RadarrLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final extension = file.extension.replaceFirst('.', '').toUpperCase();
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                Icons.description_outlined,
                size: MediaQuery.textScalerOf(context).scale(20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(file.name, style: theme.textTheme.bodyLarge),
                  if (extension.isNotEmpty)
                    Text(strings.movieExtraKind(extension), style: quiet),
                  if (file.languages.isNotEmpty)
                    Text(
                      strings.movieExtraLanguages(file.languages.join(', ')),
                      style: quiet,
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
