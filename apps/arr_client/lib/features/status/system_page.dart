library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';

EdgeInsetsGeometry pageMargin(BuildContext context) =>
    ListTileTheme.of(context).contentPadding ??
    const EdgeInsets.symmetric(horizontal: 16);

class SystemPage extends ConsumerWidget {
  const SystemPage({
    required this.instanceId,
    required this.title,
    required this.onRefresh,
    required this.slivers,
    super.key,
  });

  final String instanceId;
  final String title;
  final Future<void> Function(WidgetRef ref) onRefresh;
  final List<Widget> Function(BuildContext context, WidgetRef ref) slivers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.homeRefresh,
            onPressed: () => unawaited(onRefresh(ref)),
          ),
        ],
      ),
      body: active == null
          ? Center(child: Text(strings.servicePageGone))
          : LayoutBuilder(
              builder: (context, constraints) {
                final margin = screenMargin(constraints.maxWidth);
                return RefreshIndicator(
                  onRefresh: () => onRefresh(ref),
                  child: ListTileTheme.merge(
                    contentPadding: EdgeInsets.symmetric(horizontal: margin),
                    child: Builder(
                      builder: (context) => CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(margin, 16, margin, 0),
                            sliver: SliverToBoxAdapter(
                              child: Text(
                                active.instance.name,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ),
                          ...slivers(context, ref),
                          const SliverPadding(
                            padding: EdgeInsets.only(bottom: 24),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
