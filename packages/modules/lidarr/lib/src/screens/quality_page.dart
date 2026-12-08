library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../models/quality_choice.dart';
import 'lidarr_sources.dart';

final qualityChoicesProvider = FutureProvider.autoDispose
    .family<Result<List<QualityChoice>, ServiceFailure>, LidarrSources>(
      (ref, sources) => sources.editor.qualities(),
    );

class QualityPage extends ConsumerStatefulWidget {
  const QualityPage({
    required this.sources,
    required this.current,
    super.key,
  });

  final LidarrSources sources;

  final Quality? current;

  @override
  ConsumerState<QualityPage> createState() => _QualityPageState();
}

class _QualityPageState extends ConsumerState<QualityPage> {
  int? _chosen;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final uiStrings = UiLocalizations.of(context);
    final read = ref.watch(qualityChoicesProvider(widget.sources));
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.changeQuality),
        scrolledUnderElevation: 0,
      ),
      body: switch (read.value) {
        null => Center(
          child: CircularProgressIndicator(semanticsLabel: uiStrings.loading),
        ),
        Err(:final error) => StateMessage(
          icon: Icons.error_outline,
          message:
              '${strings.qualitiesNotLoaded}\n'
              '${failureMessage(context, error)}',
          announce: true,
          action: FilledButton(
            onPressed: () =>
                ref.invalidate(qualityChoicesProvider(widget.sources)),
            child: Text(uiStrings.retry),
          ),
        ),
        Ok(:final value) => _form(strings, value),
      },
    );
  }

  Widget _form(LidarrLocalizations strings, List<QualityChoice> choices) {
    final current = widget.current;
    final held = choices.any((choice) => choice.quality.id == current?.id)
        ? current?.id
        : null;
    final chosen = _chosen ?? held;
    final picked = choices
        .where((choice) => choice.quality.id == chosen)
        .firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (current != null) ...[
          Text(strings.qualityNow(current.name)),
          const SizedBox(height: 16),
        ],
        DropdownButtonFormField<int>(
          initialValue: held,
          isExpanded: true,
          itemHeight: null,
          decoration: InputDecoration(
            labelText: strings.qualityFact,
            border: const OutlineInputBorder(),
          ),
          items: [
            for (final choice in choices)
              DropdownMenuItem(
                value: choice.quality.id,
                child: Text(choice.quality.name),
              ),
          ],
          onChanged: (id) => setState(() => _chosen = id),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: picked == null || picked.quality.id == current?.id
              ? null
              : () => Navigator.of(context).pop(picked),
          child: Text(strings.reviewChange),
        ),
      ],
    );
  }
}
