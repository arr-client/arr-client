import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_controller.dart';
import 'saved_filters_data.dart';

class SavedFilterRow extends ConsumerWidget {
  const SavedFilterRow({required this.kind, super.key});

  final MediaKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedFiltersProvider(kind));
    final filters = ref.watch(
      libraryProvider(kind).select((state) => state.view?.filters),
    );
    if (saved.isEmpty || filters == null) return const SizedBox.shrink();
    final controller = ref.read(libraryProvider(kind).notifier);
    final strings = AppLocalizations.of(context);
    final margin = screenMargin(MediaQuery.sizeOf(context).width);
    final height = math.max(
      48.0,
      MediaQuery.textScalerOf(context).scale(14) * 1.5 + 24,
    );
    return Semantics(
      container: true,
      label: strings.librarySavedFilters,
      child: SizedBox(
        height: height,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: margin),
          child: Row(
            children: [
              for (final (index, item) in saved.items.indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(
                      child: FilterChip(
                        avatar: const Icon(Icons.bookmark_outline),
                        label: Text(item.name),
                        tooltip: strings.libraryApplySavedFilter(item.name),
                        selected: item.isOn(filters),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onSelected: (_) =>
                            controller.setFilters(item.toggledOn(filters)),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
