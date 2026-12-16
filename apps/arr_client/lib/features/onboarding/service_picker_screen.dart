library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'service_choices.dart';

class ServicePickerScreen extends ConsumerWidget {
  const ServicePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final modules = ref.watch(appServicesProvider).modules.modules;

    Future<void> add(ServiceModule module) async {
      final saved = await context.push<String>(
        addServiceFormLocation(module.id),
      );
      if (saved == null || !context.mounted) return;
      context.canPop() ? context.pop(saved) : context.go('/');
    }

    return Scaffold(
      appBar: AppBar(title: Text(strings.addService)),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final margin = screenMargin(constraints.maxWidth);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(margin, 0, margin, 24),
            child: ServiceChoices(
              modules: modules.toList(),
              onChoose: (module) => unawaited(add(module)),
            ),
          );
        },
      ),
    );
  }
}
