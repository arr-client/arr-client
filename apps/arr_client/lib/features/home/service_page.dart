import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/destinations.dart';
import '../../app/navigation/locations.dart';
import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../import_existing/import_text.dart';
import '../server_commands/server_commands_page.dart';
import '../settings/instances/status.dart';
import 'active_downloads_section.dart';
import 'dashboard/book_dashboard.dart';
import 'dashboard/client_dashboard.dart';
import 'dashboard/indexer_dashboard.dart';
import 'dashboard/movie_dashboard.dart';
import 'dashboard/music_dashboard.dart';
import 'dashboard/request_dashboard.dart';
import 'dashboard/series_dashboard.dart';
import 'dashboard/subtitle_dashboard.dart';
import 'downloaded_today_section.dart';
import 'health_section.dart';
import 'home_data.dart';
import 'home_freshness.dart';
import 'recently_added_section.dart';
import 'refresh_home.dart';
import 'service_browse.dart';
import 'service_details.dart';
import 'service_library_shelf.dart';
import 'service_mark.dart';
import 'upcoming_section.dart';

class ServicePage extends ConsumerWidget {
  const ServicePage({required this.instanceId, super.key});

  final String instanceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context);
    final active = ref.watch(
      scopeProvider.select((scope) => scope?.instance(instanceId)),
    );
    if (active == null) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.navHome)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(strings.servicePageGone, textAlign: TextAlign.center),
          ),
        ),
      );
    }
    final hasDiscovery = ref.watch(
      scopeProvider.select(
        (scope) =>
            scope?.providers(CapabilityKind.discovery).isNotEmpty ?? false,
      ),
    );
    final instance = active.instance;
    final descriptor = active.module.descriptor;
    final offered = active.capabilities;
    final theme = Theme.of(context);
    final seriesBoard =
        descriptor.category == ModuleCategory.series &&
        offered.contains(CapabilityKind.calendar);
    final movieBoard =
        descriptor.category == ModuleCategory.movies &&
        offered.contains(CapabilityKind.calendar) &&
        offered.contains(CapabilityKind.library);
    final musicBoard =
        descriptor.category == ModuleCategory.music &&
        offered.contains(CapabilityKind.calendar) &&
        offered.contains(CapabilityKind.library);
    final bookBoard =
        descriptor.category == ModuleCategory.books &&
        offered.contains(CapabilityKind.calendar) &&
        offered.contains(CapabilityKind.library);
    final indexerBoard =
        descriptor.category == ModuleCategory.indexers &&
        offered.contains(CapabilityKind.indexerSearch);
    final subtitleBoard =
        descriptor.category == ModuleCategory.subtitles &&
        active.capability(CapabilityKind.subtitle) is SubtitleOverview;
    final clientBoard =
        descriptor.category == ModuleCategory.downloadClient &&
        active.capability(CapabilityKind.downloadProgress)
            is TorrentClientOverview;
    final requestBoard =
        descriptor.category == ModuleCategory.requests &&
        active.capability(CapabilityKind.request) is RequestOverview;
    final dashboard = seriesBoard || movieBoard || musicBoard || bookBoard;
    Future<void> refresh() => Future.wait([
      ref.read(healthProvider.notifier).reload(),
      if (dashboard && ref.read(libraryShelfProvider(instanceId).exists))
        ref.read(libraryShelfProvider(instanceId).notifier).reload(),
      seriesBoard
          ? refreshSeriesPage(context, ref, instanceId)
          : movieBoard || musicBoard || bookBoard
          ? refreshMoviePage(context, ref, instanceId)
          : refreshHome(ref),
    ]);

    final shortcuts = <(IconData, String, VoidCallback)>[
      if (offered.contains(CapabilityKind.library))
        (
          Icons.video_library_outlined,
          strings.navLibrary,
          () => context.go(destinationLocation(AppDestination.library)),
        ),
      if (offered.contains(CapabilityKind.calendar))
        (
          Icons.calendar_month_outlined,
          strings.moreCalendar,
          () => unawaited(context.push<void>(calendarLocation('agenda'))),
        ),
      if (offered.contains(CapabilityKind.wanted) && !dashboard)
        (
          Icons.search_off_outlined,
          strings.moreWanted,
          () => context.go(moreLocation(MoreEntry.wanted)),
        ),
      if (offered.contains(CapabilityKind.queue) && !dashboard)
        (
          Icons.downloading_outlined,
          strings.tabQueue,
          () => context.go(activityLocation(ActivityTab.queue.name)),
        ),
      if (offered.contains(CapabilityKind.history))
        (
          Icons.history,
          strings.tabHistory,
          () => context.go(activityLocation(ActivityTab.history.name)),
        ),
      if (offered.contains(CapabilityKind.lookup) ||
          offered.contains(CapabilityKind.discovery))
        (
          Icons.add_circle_outline,
          strings.servicePageSearchAdd,
          () => unawaited(context.push<void>(searchLocation)),
        ),
      if (seriesBoard && hasDiscovery)
        (
          Icons.explore_outlined,
          strings.discoverShows,
          () => unawaited(
            context.push<void>(serviceDiscoverLocation(instanceId)),
          ),
        ),
      if (movieBoard &&
          (hasDiscovery ||
              active.capability(CapabilityKind.lookup) is ImportListMovies))
        (
          Icons.explore_outlined,
          strings.discoverMovies,
          () => unawaited(
            context.push<void>(serviceDiscoverLocation(instanceId)),
          ),
        ),
      if (bookBoard)
        if (active.capability(CapabilityKind.library) is LibraryShelves)
          (
            Icons.explore_outlined,
            strings.bookDiscoverTitle,
            () => unawaited(
              context.push<void>(serviceDiscoverLocation(instanceId)),
            ),
          ),
      if (musicBoard)
        (
          Icons.explore_outlined,
          strings.musicDiscoverTitle,
          () => unawaited(
            context.push<void>(serviceDiscoverLocation(instanceId)),
          ),
        ),
      if (movieBoard)
        if (active.capability(CapabilityKind.library)
            case final MovieCollectionsEntry collections)
          (
            Icons.collections_bookmark_outlined,
            strings.serviceCollections,
            () => unawaited(
              context.push<void>(collections.collectionsRoute.location),
            ),
          ),
      if (offered.contains(CapabilityKind.library))
        if (active.capability(CapabilityKind.library)
            case final UnmappedFilesEntry unmapped)
          (
            Icons.find_in_page_outlined,
            strings.serviceUnmappedFiles,
            () => unawaited(
              context.push<void>(unmapped.unmappedFilesRoute.location),
            ),
          ),
      if (active.capability(CapabilityKind.lookup) case final ExistingImport _)
        if (descriptor.category == ModuleCategory.music)
          (
            Icons.drive_folder_upload_outlined,
            ImportText(strings, MediaKind.artist).link,
            () => unawaited(
              context.push<void>(instanceImportLocation(instanceId)),
            ),
          ),
      if ((dashboard ||
              descriptor.category == ModuleCategory.music ||
              descriptor.category == ModuleCategory.books) &&
          active.capability(CapabilityKind.lookup) is ImportLists)
        (
          Icons.list_alt_outlined,
          strings.importListsTitle,
          () => unawaited(
            context.push<void>(instanceImportListsLocation(instanceId)),
          ),
        ),
      if (offered.contains(CapabilityKind.discovery))
        (
          Icons.explore_outlined,
          strings.navDiscover,
          () => context.go(destinationLocation(AppDestination.discover)),
        ),
      if (offered.contains(CapabilityKind.subtitle))
        (
          Icons.subtitles_outlined,
          strings.moreSubtitles,
          () => context.go(moreLocation(MoreEntry.subtitles)),
        ),
      if (active.capability(CapabilityKind.subtitle)
          case final SubtitleOverview subtitles) ...[
        (
          Icons.search_off_outlined,
          strings.servicePageSubtitlesWanted,
          () => unawaited(
            context.push<void>(
              subtitles.tabRoute(SubtitleEntryTab.wanted).location,
            ),
          ),
        ),
        (
          Icons.history,
          strings.servicePageSubtitlesHistory,
          () => unawaited(
            context.push<void>(
              subtitles.tabRoute(SubtitleEntryTab.history).location,
            ),
          ),
        ),
        (
          Icons.video_library_outlined,
          strings.servicePageSubtitlesBrowse,
          () => unawaited(
            context.push<void>(
              subtitles.tabRoute(SubtitleEntryTab.browse).location,
            ),
          ),
        ),
        (
          Icons.dns_outlined,
          strings.servicePageSubtitleProviders,
          () => unawaited(
            context.push<void>(subtitles.providersRoute().location),
          ),
        ),
      ],
      if (active.capability(CapabilityKind.request)
          case final RequestProvider requests when requestBoard) ...[
        (
          Icons.inbox_outlined,
          strings.servicePageRequests,
          () =>
              unawaited(context.push<void>(requests.requestsRoute().location)),
        ),
        if (active.permissions.contains(ServicePermission.viewIssues))
          (
            Icons.report_problem_outlined,
            strings.servicePageIssues,
            () =>
                unawaited(context.push<void>(requests.issuesRoute().location)),
          ),
      ],
      if (active.capability(CapabilityKind.downloadProgress)
          case final TorrentBoardEntry torrents)
        (
          Icons.downloading_outlined,
          strings.servicePageTorrents,
          () => unawaited(context.push<void>(torrents.torrentsRoute.location)),
        ),
      if (offered.contains(CapabilityKind.indexerSearch))
        (
          Icons.travel_explore,
          strings.moreIndexerSearch,
          () => context.go(moreLocation(MoreEntry.indexerSearch)),
        ),
      if (offered.contains(CapabilityKind.command) &&
          active.capability(CapabilityKind.command) is LibraryCommands)
        (
          Icons.sync,
          strings.serverCommandsTitle,
          () => unawaited(
            openServerCommands(context, [
              (id: instance.id, name: instance.name),
            ]),
          ),
        ),
      if ((descriptor.category == ModuleCategory.movies ||
              descriptor.category == ModuleCategory.music ||
              descriptor.category == ModuleCategory.books) &&
          offered.contains(CapabilityKind.library))
        (
          Icons.insert_chart_outlined,
          strings.statsTitle,
          () => unawaited(
            context.push<void>(instanceStatisticsLocation(instanceId)),
          ),
        ),
      if (offered.contains(CapabilityKind.indexerSearch) &&
          active.capability(CapabilityKind.indexerSearch) is IndexerStatistics)
        (
          Icons.insert_chart_outlined,
          strings.statsTitle,
          () => unawaited(
            context.push<void>(instanceStatisticsLocation(instanceId)),
          ),
        ),
      if (!seriesBoard &&
          offered.contains(CapabilityKind.health) &&
          active.capability(CapabilityKind.health) is SystemReports)
        (
          Icons.monitor_heart_outlined,
          strings.sysTitle,
          () =>
              unawaited(context.push<void>(instanceStatusLocation(instanceId))),
        ),
      (
        Icons.settings_outlined,
        strings.servicePageEdit,
        () => unawaited(context.push<void>(editInstanceLocation(instanceId))),
      ),
    ];

    final discoverLabels = {
      strings.discoverShows,
      strings.discoverMovies,
      strings.bookDiscoverTitle,
      strings.musicDiscoverTitle,
    };
    ServiceChip? shortcut(bool Function(String label) match) =>
        shortcuts.where((entry) => match(entry.$2)).firstOrNull;
    final chips = <ServiceChip>[
      if (dashboard) ...[
        ?shortcut((label) => label == strings.navLibrary),
        ?shortcut((label) => label == strings.moreCalendar),
        ?shortcut(discoverLabels.contains),
        ?shortcut((label) => label == strings.servicePageSearchAdd),
        if (offered.contains(CapabilityKind.wanted))
          (
            Icons.search_off_outlined,
            strings.moreWanted,
            () => context.go(moreLocation(MoreEntry.wanted)),
          ),
        if (offered.contains(CapabilityKind.queue))
          (
            Icons.downloading_outlined,
            strings.navActivity,
            () => context.go(activityLocation(ActivityTab.queue.name)),
          ),
      ],
    ];
    final rest = [
      for (final entry in shortcuts)
        if (!chips.contains(entry)) entry,
    ];
    void openMore() => unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheet) => ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Semantics(
                header: true,
                child: Text(
                  strings.servicePageShortcuts,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            for (final (icon, label, onTap) in rest)
              ListTile(
                key: ValueKey(label),
                leading: Icon(icon),
                title: Text(label),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(sheet).pop();
                  onTap();
                },
              ),
          ],
        ),
      ),
    );
    final category = descriptor.category;
    Widget headerOf(double margin) => SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(margin, 16, margin, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ServiceMark(descriptor: descriptor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    descriptor.displayName,
                    style: theme.textTheme.titleMedium,
                  ),
                  InstanceStatus(instance: instance, module: active.module),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(instance.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.homeRefresh,
            onPressed: () => unawaited(refresh()),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final margin = screenMargin(constraints.maxWidth);
          return ListTileTheme.merge(
            contentPadding: EdgeInsets.symmetric(horizontal: margin),
            child: HomeFreshness(
              child: RefreshIndicator(
                onRefresh: refresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverSafeArea(
                      top: false,
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          if (dashboard) ...[
                            ServiceBrowse(
                              instanceId: instanceId,
                              category: category,
                              chips: chips,
                              onMore: rest.isEmpty ? null : openMore,
                            ),
                            ServiceDetails(
                              instanceId: instanceId,
                              slivers: [
                                headerOf(margin),
                                ServiceReadNotices(instanceId: instanceId),
                                if (seriesBoard) ...seriesDashboard(instanceId),
                                if (movieBoard)
                                  ...movieDashboard(context, instanceId),
                                if (musicBoard)
                                  ...musicDashboard(context, instanceId),
                                if (bookBoard)
                                  ...bookDashboard(context, instanceId),
                                HealthSection(instanceId: instanceId),
                              ],
                            ),
                          ] else ...[
                            headerOf(margin),
                            if (indexerBoard) ...indexerDashboard(instanceId),
                            if (subtitleBoard) ...subtitleDashboard(instanceId),
                            if (clientBoard) ...clientDashboard(instanceId),
                            if (requestBoard) ...requestDashboard(instanceId),
                            HealthSection(instanceId: instanceId),
                            SliverToBoxAdapter(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      margin,
                                      8,
                                      margin,
                                      4,
                                    ),
                                    child: Semantics(
                                      header: true,
                                      child: Text(
                                        strings.servicePageShortcuts,
                                        style: theme.textTheme.titleMedium,
                                      ),
                                    ),
                                  ),
                                  for (final (icon, label, onTap) in shortcuts)
                                    ListTile(
                                      key: ValueKey(label),
                                      leading: Icon(icon),
                                      title: Text(label),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: onTap,
                                    ),
                                ],
                              ),
                            ),
                          ],
                          if (!dashboard) ...[
                            UpcomingSection(instanceId: instanceId),
                            DownloadedTodaySection(instanceId: instanceId),
                            RecentlyAddedSection(instanceId: instanceId),
                            ActiveDownloadsSection(instanceId: instanceId),
                          ],
                        ],
                      ),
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
