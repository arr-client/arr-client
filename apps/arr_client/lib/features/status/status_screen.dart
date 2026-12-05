library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'about_block.dart';
import 'disk_block.dart';
import 'health_block.dart';
import 'more_block.dart';
import 'roots_block.dart';
import 'status_data.dart';
import 'tasks_block.dart';

class StatusScreen extends ConsumerWidget {
  const StatusScreen({required this.instanceId, super.key});

  final String instanceId;

  Future<void> _refresh(WidgetRef ref) => Future.wait([
    ref.read(statusAboutProvider(instanceId).notifier).reload(),
    ref.read(statusHealthProvider(instanceId).notifier).reload(),
    ref.read(statusDiskProvider(instanceId).notifier).reload(),
    ref.read(statusRootsProvider(instanceId).notifier).reload(),
    ref.read(statusTasksProvider(instanceId).notifier).reload(),
  ]);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.sysTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.homeRefresh,
            onPressed: () => unawaited(_refresh(ref)),
          ),
        ],
      ),
      body: active == null
          ? Center(child: Text(strings.servicePageGone))
          : LayoutBuilder(
              builder: (context, constraints) {
                final margin = screenMargin(constraints.maxWidth);
                return RefreshIndicator(
                  onRefresh: () => _refresh(ref),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 16, bottom: 24),
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: margin),
                        child: Text(
                          active.instance.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      ListTileTheme.merge(
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: margin,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            HealthBlock(instanceId: instanceId),
                            DiskBlock(instanceId: instanceId),
                            RootsBlock(instanceId: instanceId),
                            TasksBlock(instanceId: instanceId),
                            AboutBlock(instanceId: instanceId),
                            MoreBlock(instanceId: instanceId),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
