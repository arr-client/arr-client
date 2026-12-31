library;

import 'package:core/core.dart';

import 'destinations.dart';

String destinationLocation(AppDestination destination) => switch (destination) {
  AppDestination.home => '/',
  AppDestination.library => '/library',
  AppDestination.discover => '/discover',
  AppDestination.activity => '/activity',
  AppDestination.more => '/more',
};

const servicePagePath = 'service/:instanceId';

String serviceLocation(String instanceId) =>
    '${destinationLocation(AppDestination.home)}service/${Uri.encodeComponent(instanceId)}';

const serviceDiscoverPath = 'discover';

String serviceDiscoverLocation(String instanceId) =>
    '${serviceLocation(instanceId)}/$serviceDiscoverPath';

const serviceDiscoverGenrePath = 'genre';

String serviceDiscoverGenreLocation(String instanceId, String genre) =>
    '${serviceDiscoverLocation(instanceId)}/$serviceDiscoverGenrePath'
    '?name=${Uri.encodeQueryComponent(genre)}';

const serviceDiscoverFacetPath = 'library-facet';

String serviceDiscoverFacetLocation(
  String instanceId,
  String kind,
  String name,
) => Uri(
  path: '${serviceDiscoverLocation(instanceId)}/$serviceDiscoverFacetPath',
  queryParameters: {'kind': kind, 'name': name},
).toString();

String morePath(MoreEntry entry) => switch (entry) {
  MoreEntry.calendar => 'calendar',
  MoreEntry.wanted => 'wanted',
  MoreEntry.blocklist => 'blocklist',
  MoreEntry.subtitles => 'subtitles',
  MoreEntry.indexerSearch => 'indexer-search',
  MoreEntry.services => 'services',
  MoreEntry.settings => 'settings',
};

String moreLocation(MoreEntry entry) =>
    '${destinationLocation(AppDestination.more)}/${morePath(entry)}';

String activityLocation(String tab) => Uri(
  path: destinationLocation(AppDestination.activity),
  queryParameters: {'tab': tab, 'at': '${_activityVisits++}'},
).toString();

var _activityVisits = 0;

String tonightLocation() => Uri(
  path: destinationLocation(AppDestination.home),
  queryParameters: {'tonight': '1', 'at': '${_tonightVisits++}'},
).toString();

var _tonightVisits = 0;

const notificationSettingsPath = 'notifications';
const diagnosticLogPath = 'diagnostic-log';
const followedPeoplePath = 'people-you-follow';
const aboutPath = 'about';
const serviceHealthPath = 'service-health';

const licensesPath = 'licenses';
const backupPath = 'backup';

const suggestionsSettingsPath = 'suggestions';

final suggestionsSettingsLocation =
    '${moreLocation(MoreEntry.settings)}/$suggestionsSettingsPath';

final notificationSettingsLocation =
    '${moreLocation(MoreEntry.settings)}/$notificationSettingsPath';

final diagnosticLogLocation =
    '${moreLocation(MoreEntry.settings)}/$diagnosticLogPath';

final followedPeopleLocation =
    '${moreLocation(MoreEntry.settings)}/$followedPeoplePath';

final backupLocation = '${moreLocation(MoreEntry.settings)}/$backupPath';

final serviceHealthLocation =
    '${moreLocation(MoreEntry.settings)}/$serviceHealthPath';

final aboutLocation = '${moreLocation(MoreEntry.settings)}/$aboutPath';

final licensesLocation = '$aboutLocation/$licensesPath';

const calendarPath = '/calendar';

String calendarLocation(String tab) =>
    Uri(path: calendarPath, queryParameters: {'tab': tab}).toString();

const explorePath = '/explore';

String exploreGenreLocation(String genre) =>
    Uri(path: explorePath, queryParameters: {'genre': genre}).toString();

String exploreLengthLocation(String length) =>
    Uri(path: explorePath, queryParameters: {'length': length}).toString();

const searchLocation = '/search';

String searchTermLocation(String term, {MediaKind? kind}) => Uri(
  path: searchLocation,
  queryParameters: {'term': term, if (kind != null) 'kind': kind.name},
).toString();

const addLocation = '/add';

const addInstanceLocation = '/services/add';

const editInstancePath = '/services/:instanceId/edit';

String editInstanceLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/edit').toString();

const serviceWelcomePath = '/services/:instanceId/welcome';

String serviceWelcomeLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/welcome').toString();

const instanceLinksPath = '/services/:instanceId/links';

String instanceLinksLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/links').toString();

const instanceStatisticsPath = '/services/:instanceId/statistics';

String instanceStatisticsLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/statistics').toString();

const instanceStatusPath = '/services/:instanceId/status';

const instanceTasksPath = '/services/:instanceId/status/tasks';

const instanceUpdatesPath = '/services/:instanceId/status/updates';

const instanceEventsPath = '/services/:instanceId/status/events';

String instanceStatusLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/status').toString();

const instanceImportListsPath = '/services/:instanceId/import-lists';

String instanceImportListsLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/import-lists').toString();

const instanceImportPath = '/services/:instanceId/import';

String instanceImportLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/import').toString();

String instanceTasksLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/status/tasks').toString();

String instanceUpdatesLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/status/updates').toString();

String instanceEventsLocation(String instanceId) =>
    Uri(path: '/services/$instanceId/status/events').toString();

String addServiceFormLocation(String serviceType) =>
    '$addInstanceLocation/$serviceType';

const itemPlaceholderPath = 'item';

String itemPlaceholderLocation(String instanceId, String title) => Uri(
  path: '/instances/$instanceId/$itemPlaceholderPath',
  queryParameters: {'title': title},
).toString();

const profilesLocation = '/profiles';

enum InstanceFlow { releases, edit, delete, history }

String instanceFlowLocation(String instanceId, InstanceFlow flow) =>
    Uri(path: '/instances/$instanceId/${flow.name}').toString();

String itemFlowLocation(ItemRef ref, InstanceFlow flow) => Uri(
  path: instanceFlowLocation(ref.instanceId, flow),
  queryParameters: _itemQuery(ref),
).toString();

String itemHistoryLocation(ItemRef ref) =>
    itemFlowLocation(ref, InstanceFlow.history);

String releasesLocation(MediaTarget target) => Uri(
  path: instanceFlowLocation(target.item.instanceId, InstanceFlow.releases),
  queryParameters: {
    ..._itemQuery(target.item),
    if (target.seasonNumber case final number?) 'season': '$number',
  },
).toString();

MediaTarget? releaseTarget(String instanceId, Map<String, String> query) {
  final item = itemQueryRef(instanceId, query);
  if (item == null) return null;
  final season = query['season'];
  if (season == null) return MediaTarget(item);
  final number = int.tryParse(season);
  return number == null ? null : MediaTarget(item, seasonNumber: number);
}

Map<String, String> _itemQuery(ItemRef ref) => {
  'kind': ref.kind.name,
  'item': '${ref.remoteId}',
};

ItemRef? itemQueryRef(String instanceId, Map<String, String> query) {
  final kind = MediaKind.values.asNameMap()[query['kind']];
  final id = int.tryParse(query['item'] ?? '');
  return kind == null || id == null
      ? null
      : ItemRef(instanceId: instanceId, kind: kind, remoteId: id);
}

String queueEntryLocation(String instanceId, int queueId) =>
    Uri(path: '/instances/$instanceId/queue/$queueId').toString();

String queueImportLocation(String instanceId, int queueId) =>
    '${queueEntryLocation(instanceId, queueId)}/import';
