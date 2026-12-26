library;

import 'package:core/core.dart';

enum AppDestination { home, library, discover, activity, more }

enum LibraryTab { movies, series, music, books }

enum DiscoverTab { browse, requests, issues }

enum ActivityTab { queue, history }

enum MoreEntry {
  calendar,
  wanted,
  blocklist,
  subtitles,
  indexerSearch,
  services,
  settings,
}

const _aboutRequests = {
  ServicePermission.requestMovies,
  ServicePermission.requestSeries,
  ServicePermission.request4kMovies,
  ServicePermission.request4kSeries,
  ServicePermission.manageRequests,
};

const _aboutIssues = {
  ServicePermission.reportIssues,
  ServicePermission.viewIssues,
  ServicePermission.manageIssues,
};

bool offersTab(DiscoverTab tab, Set<ServicePermission> permissions) =>
    switch (tab) {
      DiscoverTab.browse => true,
      DiscoverTab.requests => permissions.any(_aboutRequests.contains),
      DiscoverTab.issues => permissions.any(_aboutIssues.contains),
    };

String? musicDiscoverInstanceId(ProfileScope? scope) {
  if (scope == null) return null;
  for (final (active, _) in scope.providers(CapabilityKind.library)) {
    if (active.module.descriptor.category == ModuleCategory.music) {
      return active.instance.id;
    }
  }
  return null;
}

String? seriesDiscoverInstanceId(ProfileScope? scope) {
  if (scope == null) return null;
  for (final (active, _) in scope.providers(CapabilityKind.library)) {
    if (active.module.descriptor.category == ModuleCategory.series) {
      return active.instance.id;
    }
  }
  return null;
}

String? movieImportListInstanceId(ProfileScope? scope) {
  if (scope == null) return null;
  for (final (active, _) in scope.providers(CapabilityKind.library)) {
    if (active.module.descriptor.category == ModuleCategory.movies &&
        active.capability(CapabilityKind.lookup) is ImportListMovies) {
      return active.instance.id;
    }
  }
  return null;
}

String? bookDiscoverInstanceId(ProfileScope? scope) {
  if (scope == null) return null;
  for (final (active, library) in scope.providers(CapabilityKind.library)) {
    if (active.module.descriptor.category == ModuleCategory.books &&
        library is LibraryShelves) {
      return active.instance.id;
    }
  }
  return null;
}

final class Navigation {
  factory Navigation.of(ProfileScope? scope) {
    final offered = scope?.capabilities ?? const <CapabilityKind>{};
    final kinds = <MediaKind>{
      if (scope != null)
        for (final (_, library) in scope.providers(CapabilityKind.library))
          library.itemKind,
    };
    final permissions = <ServicePermission>{
      if (scope != null)
        for (final (active, _) in scope.providers(CapabilityKind.request))
          ...active.permissions,
    };
    return Navigation._(
      libraryTabs: [
        if (kinds.contains(MediaKind.movie)) LibraryTab.movies,
        if (kinds.contains(MediaKind.series)) LibraryTab.series,
        if (kinds.contains(MediaKind.artist)) LibraryTab.music,
        if (kinds.contains(MediaKind.author)) LibraryTab.books,
      ],
      discoverTabs: [
        if (offered.contains(CapabilityKind.discovery) ||
            musicDiscoverInstanceId(scope) != null ||
            seriesDiscoverInstanceId(scope) != null ||
            movieImportListInstanceId(scope) != null ||
            bookDiscoverInstanceId(scope) != null) ...[
          DiscoverTab.browse,
          if (offersTab(DiscoverTab.requests, permissions))
            DiscoverTab.requests,
          if (offersTab(DiscoverTab.issues, permissions)) DiscoverTab.issues,
        ],
      ],
      activityTabs: [
        if (offered.contains(CapabilityKind.queue)) ...[
          ActivityTab.queue,
          if (offered.contains(CapabilityKind.history)) ActivityTab.history,
        ],
      ],
      moreEntries: [
        if (offered.contains(CapabilityKind.calendar)) MoreEntry.calendar,
        if (offered.contains(CapabilityKind.wanted)) MoreEntry.wanted,
        if (offered.contains(CapabilityKind.history)) MoreEntry.blocklist,
        if (offered.contains(CapabilityKind.subtitle)) MoreEntry.subtitles,
        if (offered.contains(CapabilityKind.indexerSearch))
          MoreEntry.indexerSearch,
        MoreEntry.services,
        MoreEntry.settings,
      ],
      canSearch:
          offered.contains(CapabilityKind.lookup) ||
          offered.contains(CapabilityKind.discovery),
    );
  }

  const Navigation._({
    required this.libraryTabs,
    required this.discoverTabs,
    required this.activityTabs,
    required this.moreEntries,
    required this.canSearch,
  });

  final List<LibraryTab> libraryTabs;
  final List<DiscoverTab> discoverTabs;
  final List<ActivityTab> activityTabs;
  final List<MoreEntry> moreEntries;

  final bool canSearch;

  List<AppDestination> get destinations => [
    AppDestination.home,
    if (libraryTabs.isNotEmpty) AppDestination.library,
    if (discoverTabs.isNotEmpty) AppDestination.discover,
    if (activityTabs.isNotEmpty) AppDestination.activity,
    AppDestination.more,
  ];
}
