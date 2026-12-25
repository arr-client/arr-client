import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../routes.dart';
import 'account_screen.dart';
import 'collection_screen.dart';
import 'discover_controller.dart';
import 'discover_screen.dart';
import 'manage/issue_screen.dart';
import 'manage/issues_screen.dart';
import 'manage/report_issue_screen.dart';
import 'manage/requests_screen.dart';
import 'person_screen.dart';
import 'quota_screen.dart';
import 'request_screen.dart';
import 'season_screen.dart';
import 'seerr_source.dart';
import 'title_screen.dart';

const _requestPermissions = {
  ServicePermission.requestMovies,
  ServicePermission.requestSeries,
  ServicePermission.request4kMovies,
  ServicePermission.request4kSeries,
};

List<ModuleScreen> seerrScreens(
  SeerrSource Function(InstanceContext instance) sourceOf,
) {
  DiscoveryRef? titleOf(Map<String, String> parameters) {
    final type = DiscoveryMediaType.values.asNameMap()[parameters['mediaType']];
    final id = int.tryParse(parameters['tmdbId'] ?? '');
    return type == null || id == null
        ? null
        : DiscoveryRef(mediaType: type, tmdbId: id);
  }

  FacetStart? startOf(Map<String, String> parameters) {
    final type = DiscoveryMediaType.values.asNameMap()[parameters['type']];
    final kind = DiscoveryFacetKind.values.asNameMap()[parameters['facet']];
    final id = int.tryParse(parameters['id'] ?? '');
    final name = serverText(parameters['name']);
    final fits = switch ((type, kind)) {
      (_, DiscoveryFacetKind.genre) => true,
      (DiscoveryMediaType.movie, DiscoveryFacetKind.studio) => true,
      (DiscoveryMediaType.series, DiscoveryFacetKind.network) => true,
      _ => false,
    };
    if (type == null || kind == null || id == null || id < 0 || !fits) {
      return null;
    }
    if (name == null) return null;
    return (
      mediaType: type,
      facet: DiscoveryFacet(
        kind: kind,
        id: id,
        name: name.runes.length > 60
            ? String.fromCharCodes(name.runes.take(60))
            : name,
      ),
    );
  }

  Widget gone() => Scaffold(appBar: AppBar(), body: ItemGoneView());

  return [
    ModuleScreen(
      path: discoverPattern,
      builder: (context, instance, parameters) {
        final probed = instance.instance.lastProbe?.permissions;
        final start = startOf(parameters);
        final category = DiscoveryCategory.values
            .asNameMap()[parameters['category']];
        return DiscoverScreen(
          key: ValueKey((start, category)),
          source: sourceOf(instance),
          start: start,
          category: category,
          name: instance.instance.name,
          offersQuota:
              probed == null || probed.any(_requestPermissions.contains),
        );
      },
    ),
    ModuleScreen(
      path: titlePattern,
      builder: (context, instance, parameters) => switch (titleOf(parameters)) {
        final wanted? => TitleScreen(
          key: ValueKey(wanted),
          source: sourceOf(instance),
          wanted: wanted,
        ),
        null => gone(),
      },
    ),
    ModuleScreen(
      path: personPattern,
      builder: (context, instance, parameters) =>
          switch (int.tryParse(parameters['personId'] ?? '')) {
            final id? => PersonScreen(
              key: ValueKey(id),
              source: sourceOf(instance),
              id: id,
            ),
            null => gone(),
          },
    ),
    ModuleScreen(
      path: collectionPattern,
      builder: (context, instance, parameters) =>
          switch (int.tryParse(parameters['collectionId'] ?? '')) {
            final id? => CollectionScreen(
              key: ValueKey(id),
              source: sourceOf(instance),
              id: id,
            ),
            null => gone(),
          },
    ),
    ModuleScreen(
      path: seasonPattern,
      builder: (context, instance, parameters) => switch ((
        titleOf(parameters),
        int.tryParse(parameters['season'] ?? ''),
      )) {
        (final wanted?, final number?)
            when wanted.mediaType == DiscoveryMediaType.series =>
          SeasonScreen(
            key: ValueKey((wanted, number)),
            source: sourceOf(instance),
            wanted: wanted,
            number: number,
          ),
        _ => gone(),
      },
    ),
    ModuleScreen(
      path: requestPattern,
      builder: (context, instance, parameters) => switch ((
        titleOf(parameters),
        bool.tryParse(parameters['is4k'] ?? ''),
      )) {
        (final wanted?, final is4k?) => RequestScreen(
          key: ValueKey((wanted, is4k)),
          source: sourceOf(instance),
          wanted: wanted,
          is4k: is4k,
        ),
        _ => gone(),
      },
    ),
    ModuleScreen(
      path: quotaPattern,
      builder: (context, instance, parameters) =>
          QuotaScreen(source: sourceOf(instance)),
    ),
    ModuleScreen(
      path: accountPattern,
      builder: (context, instance, parameters) => AccountScreen(
        source: sourceOf(instance),
        signIn: instance.instance.authKind,
      ),
    ),
    ModuleScreen(
      path: requestsPattern,
      builder: (context, instance, parameters) => RequestsScreen(
        source: sourceOf(instance),
        focus: int.tryParse(parameters['request'] ?? ''),
        opened: openedRequests(parameters),
        counted: int.tryParse(parameters[requestCountedParameter] ?? ''),
      ),
    ),
    ModuleScreen(
      path: issuesPattern,
      builder: (context, instance, parameters) => IssuesScreen(
        source: sourceOf(instance),
        openOnly: parameters[issueStateParameter] == 'open',
      ),
    ),
    ModuleScreen(
      path: issuePattern,
      builder: (context, instance, parameters) =>
          switch (int.tryParse(parameters['issueId'] ?? '')) {
            final id? => IssueScreen(
              key: ValueKey(id),
              source: sourceOf(instance),
              id: id,
            ),
            null => gone(),
          },
    ),
    ModuleScreen(
      path: reportIssuePattern,
      builder: (context, instance, parameters) => switch (titleOf(parameters)) {
        final wanted? => ReportIssueScreen(
          key: ValueKey(wanted),
          source: sourceOf(instance),
          wanted: wanted,
        ),
        null => gone(),
      },
    ),
  ];
}
