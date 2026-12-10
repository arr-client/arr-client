import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import 'bazarr_source.dart';
import 'profile_label.dart';
import 'read_controllers.dart';

class ProfileLine extends ConsumerWidget {
  const ProfileLine({required this.source, required this.title, super.key});

  final BazarrSource source;

  final SubtitleTitle? title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = this.title;
    if (title == null) return const SizedBox.shrink();
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    if (title.hasProfile == false) {
      final tone = ItemStateColors.ofContext(context).needsAttention;
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Material(
          color: tone.container,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Semantics(
            container: true,
            label: strings.profileNoneFact,
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.block, color: tone.accent),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        strings.profileNoneFact,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tone.onContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final fact = profileFactOf(
      strings,
      title,
      ref.watch(languageProfilesProvider(source)),
    );
    if (fact == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        container: true,
        label: fact,
        child: ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.translate,
                size: MediaQuery.textScalerOf(context).scale(18),
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Flexible(child: Text(fact)),
            ],
          ),
        ),
      ),
    );
  }
}
