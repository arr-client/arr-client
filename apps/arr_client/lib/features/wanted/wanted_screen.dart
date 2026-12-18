import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'wanted_controller.dart';
import 'wanted_totals.dart';
import 'wanted_view.dart';

class WantedScreen extends ConsumerWidget {
  const WantedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final totals = {
      for (final kind in WantedKind.values)
        kind: switch (ref.watch(wantedProvider(kind))) {
          final lists? when lists.isNotEmpty => wantedTotalOfAll(lists),
          _ => null,
        },
    };
    return DefaultTabController(
      length: WantedKind.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(strings.moreWanted),
          actions: [
            Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: strings.wantedRefresh,
                onPressed: () {
                  final kind =
                      WantedKind.values[DefaultTabController.of(context).index];
                  unawaited(
                    ref.read(wantedProvider(kind).notifier).reloadBoth(),
                  );
                },
              ),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              _WantedTab(
                name: strings.wantedTabMissing,
                total: totals[WantedKind.missing],
              ),
              _WantedTab(
                name: strings.wantedTabCutoff,
                total: totals[WantedKind.cutoffUnmet],
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            for (final kind in WantedKind.values) WantedView(kind: kind),
          ],
        ),
      ),
    );
  }
}

class _WantedTab extends StatelessWidget {
  const _WantedTab({required this.name, required this.total});

  final String name;
  final WantedTotal? total;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final total = this.total;
    if (total == null) return Tab(text: name);
    final scaled = MediaQuery.textScalerOf(context).scale(16);
    return Tab(
      child: Semantics(
        label: total.saved
            ? strings.wantedTabCountSavedSpoken(name, total.count)
            : strings.wantedTabCountSpoken(name, total.count),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(strings.wantedTabCount(name, total.count)),
            if (total.saved) ...[
              const SizedBox(width: 4),
              Icon(Icons.history, size: scaled),
            ],
          ],
        ),
      ),
    );
  }
}
