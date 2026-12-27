library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'service_choices.dart';

class EmptyHome extends ConsumerWidget {
  const EmptyHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final modules = ref.watch(appServicesProvider).modules.modules.toList();

    void choose(ServiceModule module) =>
        context.push<String>(addServiceFormLocation(module.id));

    return LayoutBuilder(
      builder: (context, constraints) {
        final margin = screenMargin(constraints.maxWidth);
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(margin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  strings.emptyHomeTitle,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 8),
              Text(strings.emptyHomeLead, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              ServiceChoices(
                modules: modules,
                onChoose: choose,
                compact: true,
                grouped: false,
              ),
            ],
          ),
        );
      },
    );
  }
}
