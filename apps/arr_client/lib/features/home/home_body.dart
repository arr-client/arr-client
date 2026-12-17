import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'home_overview.dart';
import 'service_tiles.dart';

final homeViewProvider = AsyncNotifierProvider<HomeViewNotifier, HomeView>(
  HomeViewNotifier.new,
);

class HomeViewNotifier extends AsyncNotifier<HomeView> {
  String? _profile;

  @override
  Future<HomeView> build() async {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    if (profile == null) return HomeView.services;
    final services = ref.read(appServicesProvider);
    try {
      return await services.preferences.homeView(profile);
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'The home view was not read (${error.runtimeType})',
      );
      return HomeView.services;
    }
  }

  Future<void> choose(HomeView view) async {
    state = AsyncData(view);
    final profile = _profile;
    if (profile == null) return;
    final services = ref.read(appServicesProvider);
    try {
      await services.preferences.saveHomeView(profile, view);
    } catch (error) {
      services.log.log(
        LogLevel.warning,
        'The home view was not saved (${error.runtimeType})',
      );
    }
  }
}

class HomeBody extends ConsumerWidget {
  const HomeBody({required this.instances, super.key});

  final List<Instance> instances;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final chosen = ref.watch(homeViewProvider);
    final view = chosen.value;
    if (view == null || chosen.isLoading) return const SizedBox.shrink();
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
                onSelectionChanged: (selection) => unawaited(
                  ref.read(homeViewProvider.notifier).choose(selection.first),
                ),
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
