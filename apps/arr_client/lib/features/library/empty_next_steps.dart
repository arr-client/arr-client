library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../import_existing/import_controller.dart';
import '../import_existing/import_text.dart';

bool discoverOffered(ProfileScope scope, ActiveInstance active) {
  final offered = active.capabilities;
  final withCalendar = offered.contains(CapabilityKind.calendar);
  final board = withCalendar && offered.contains(CapabilityKind.library);
  final hasDiscovery = scope.providers(CapabilityKind.discovery).isNotEmpty;
  return switch (active.module.descriptor.category) {
    ModuleCategory.series => withCalendar && hasDiscovery,
    ModuleCategory.movies =>
      board &&
          (hasDiscovery ||
              active.capability(CapabilityKind.lookup) is ImportListMovies),
    ModuleCategory.books =>
      board && active.capability(CapabilityKind.library) is LibraryShelves,
    ModuleCategory.music => board,
    _ => false,
  };
}

String _discoverLabel(AppLocalizations strings, ModuleCategory category) =>
    switch (category) {
      ModuleCategory.movies => strings.discoverMovies,
      ModuleCategory.books => strings.bookDiscoverTitle,
      ModuleCategory.music => strings.musicDiscoverTitle,
      _ => strings.discoverShows,
    };

bool addOffered(ProfileScope scope, Iterable<String> instanceIds) =>
    [for (final id in instanceIds) scope.instance(id)].any(
      (active) =>
          active != null &&
          (active.capabilities.contains(CapabilityKind.lookup) ||
              active.capabilities.contains(CapabilityKind.discovery)),
    );

EmptyAction? addStep(
  BuildContext context,
  ProfileScope? scope,
  Iterable<String> instanceIds,
  String label,
) {
  if (scope == null || !addOffered(scope, instanceIds)) return null;
  return EmptyAction(
    icon: Icons.add_circle_outline,
    label: label,
    onPressed: () => unawaited(context.push<void>(searchLocation)),
  );
}

EmptyAction? importStep(
  BuildContext context,
  ProfileScope? scope,
  Iterable<String> instanceIds,
) {
  if (scope == null) return null;
  for (final id in instanceIds) {
    if (importKind(scope, id) case final kind?) {
      return EmptyAction(
        icon: Icons.playlist_add_outlined,
        label: ImportText(AppLocalizations.of(context), kind).link,
        onPressed: () =>
            unawaited(context.push<void>(instanceImportLocation(id))),
      );
    }
  }
  return null;
}

EmptyAction? discoverStep(
  BuildContext context,
  ProfileScope? scope,
  Iterable<String> instanceIds,
) {
  if (scope == null) return null;
  for (final id in instanceIds) {
    final active = scope.instance(id);
    if (active == null || !discoverOffered(scope, active)) continue;
    return EmptyAction(
      icon: Icons.explore_outlined,
      label: _discoverLabel(
        AppLocalizations.of(context),
        active.module.descriptor.category,
      ),
      onPressed: () =>
          unawaited(context.push<void>(serviceDiscoverLocation(id))),
    );
  }
  return null;
}

List<EmptyAction> libraryNextSteps(
  BuildContext context,
  ProfileScope? scope,
  Iterable<String> instanceIds,
  MediaKind kind,
) {
  final strings = AppLocalizations.of(context);
  return [
    ?addStep(context, scope, instanceIds, strings.libraryAddAction(kind.name)),
    ?importStep(context, scope, instanceIds),
    ?discoverStep(context, scope, instanceIds),
  ];
}
