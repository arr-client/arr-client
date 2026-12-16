library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import '../home/service_mark.dart';
import 'category_label.dart';

const _minCardWidth = 260.0;
const _gap = 12.0;

enum ServiceGroup {
  library([
    ModuleCategory.movies,
    ModuleCategory.series,
    ModuleCategory.music,
    ModuleCategory.books,
  ]),
  downloads([ModuleCategory.downloadClient]),
  requests([ModuleCategory.requests]),
  subtitles([ModuleCategory.subtitles]),
  indexers([ModuleCategory.indexers]);

  const ServiceGroup(this.categories);

  final List<ModuleCategory> categories;

  String label(AppLocalizations strings) => switch (this) {
    library => strings.pickerGroupLibrary,
    downloads => strings.pickerGroupDownloads,
    requests => strings.pickerGroupRequests,
    subtitles => strings.pickerGroupSubtitles,
    indexers => strings.pickerGroupIndexers,
  };
}

String servicePurpose(AppLocalizations strings, ModuleCategory category) =>
    switch (category) {
      ModuleCategory.movies => strings.pickerPurposeMovies,
      ModuleCategory.series => strings.pickerPurposeSeries,
      ModuleCategory.music => strings.pickerPurposeMusic,
      ModuleCategory.books => strings.pickerPurposeBooks,
      ModuleCategory.subtitles => strings.pickerPurposeSubtitles,
      ModuleCategory.indexers => strings.pickerPurposeIndexers,
      ModuleCategory.requests => strings.pickerPurposeRequests,
      ModuleCategory.downloadClient => strings.pickerPurposeDownloadClient,
    };

String serviceNeeds(AppLocalizations strings, ModuleDescriptor descriptor) {
  final kinds = descriptor.authKinds;
  final key = kinds.contains(AuthKind.apiKey);
  final signIn = kinds.any(
    (kind) => kind != AuthKind.apiKey && kind != AuthKind.none,
  );
  return switch ((key, signIn)) {
    (true, true) => strings.pickerNeedsKeyOrSignIn,
    (true, false) => strings.pickerNeedsApiKey,
    (false, true) => strings.pickerNeedsSignIn,
    (false, false) => strings.pickerNeedsAddress,
  };
}

double _scale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) / 10;

class ServiceChoices extends StatelessWidget {
  const ServiceChoices({
    required this.modules,
    required this.onChoose,
    this.compact = false,
    this.grouped = true,
    super.key,
  });

  final List<ServiceModule> modules;

  final void Function(ServiceModule module) onChoose;

  final bool compact;

  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = _scale(context);
        final columns = scale >= 1.5
            ? 1
            : ((constraints.maxWidth + _gap) / (_minCardWidth * scale + _gap))
                  .floor()
                  .clamp(1, 3);
        final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;
        Widget wrap(Iterable<ServiceModule> shown) => Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final module in shown)
              SizedBox(
                key: ValueKey('choice-${module.id}'),
                width: width,
                child: ServiceChoiceCard(
                  module: module,
                  compact: compact,
                  onTap: () => onChoose(module),
                ),
              ),
          ],
        );
        if (!grouped) return wrap(modules);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final group in ServiceGroup.values)
              if (modules
                      .where(
                        (module) => group.categories.contains(
                          module.descriptor.category,
                        ),
                      )
                      .toList()
                  case final inGroup when inGroup.isNotEmpty) ...[
                Semantics(
                  header: true,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 8),
                    child: Text(
                      group.label(strings),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ),
                wrap(inGroup),
              ],
          ],
        );
      },
    );
  }
}

class ServiceChoiceCard extends StatelessWidget {
  const ServiceChoiceCard({
    required this.module,
    required this.onTap,
    this.compact = false,
    super.key,
  });

  final ServiceModule module;

  final VoidCallback onTap;

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final descriptor = module.descriptor;
    final category = categoryLabel(strings, descriptor.category);
    final purpose = servicePurpose(strings, descriptor.category);
    final needs = serviceNeeds(strings, descriptor);
    final stacked = _scale(context) >= 2;
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(descriptor.displayName, style: theme.textTheme.titleMedium),
        Text(category, style: theme.textTheme.labelLarge),
        if (!compact) ...[
          const SizedBox(height: 4),
          Text(purpose, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(needs, style: theme.textTheme.bodyMedium),
        ],
      ],
    );
    final mark = ServiceMark(descriptor: descriptor);
    return Semantics(
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      label: compact
          ? strings.pickerChoiceCompactLabel(descriptor.displayName, category)
          : strings.pickerChoiceLabel(
              descriptor.displayName,
              category,
              purpose,
              needs,
            ),
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [mark, const SizedBox(height: 8), texts],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        mark,
                        const SizedBox(width: 12),
                        Expanded(child: texts),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
