import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'home_overview.dart';
import 'service_tiles.dart';

enum HomeView { services, overview }

final homeViewProvider = NotifierProvider<HomeViewNotifier, HomeView>(
  HomeViewNotifier.new,
);

class HomeViewNotifier extends Notifier<HomeView> {
  @override
  HomeView build() => HomeView.services;

  void choose(HomeView view) => state = view;
}

class HomeBody extends ConsumerWidget {
  const HomeBody({required this.instances, super.key});

  final List<Instance> instances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final view = ref.watch(homeViewProvider);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              screenMargin(constraints.maxWidth),
              8,
              screenMargin(constraints.maxWidth),
              4,
            ),
            child: Semantics(
              container: true,
              label: strings.homeViewLabel,
              child: SegmentedButton<HomeView>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: HomeView.services,
                    icon: const Icon(Icons.apps),
                    label: Text(strings.homeViewServices),
                  ),
                  ButtonSegment(
                    value: HomeView.overview,
                    icon: const Icon(Icons.view_agenda_outlined),
                    label: Text(strings.homeViewOverview),
                  ),
                ],
                selected: {view},
                onSelectionChanged: (selection) =>
                    ref.read(homeViewProvider.notifier).choose(selection.first),
              ),
            ),
          ),
          Expanded(
            child: switch (view) {
              HomeView.services => ServiceTiles(instances: instances),
              HomeView.overview => HomeOverview(instances: instances),
            },
          ),
        ],
      ),
    );
  }
}
