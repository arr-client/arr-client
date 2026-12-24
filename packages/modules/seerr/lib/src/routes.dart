library;

import 'package:core/core.dart';

const discoverPattern = 'seerr/discover';

const titlePattern = 'seerr/titles/:mediaType/:tmdbId';

const requestPattern = 'seerr/titles/:mediaType/:tmdbId/request';

const seasonPattern = 'seerr/titles/:mediaType/:tmdbId/seasons/:season';

const personPattern = 'seerr/people/:personId';

const collectionPattern = 'seerr/collections/:collectionId';

const quotaPattern = 'seerr/quota';

const accountPattern = 'seerr/account';

const requestsPattern = 'seerr/requests';

const requestStateParameter = 'state';

const requestScopeParameter = 'scope';

const requestCountedParameter = 'counted';

const issuesPattern = 'seerr/issues';

const issueStateParameter = 'state';

const issuePattern = 'seerr/issues/:issueId';

const reportIssuePattern = 'seerr/titles/:mediaType/:tmdbId/issue';

ModuleRoute browseCategoryRoute(
  String instanceId,
  DiscoveryCategory category,
) => ModuleRoute(
  instanceId: instanceId,
  path: discoverPattern,
  query: {'category': category.name},
);

ModuleRoute facetRoute(
  String instanceId,
  DiscoveryMediaType type,
  DiscoveryFacet facet,
) => facetStartRoute(instanceId, type, facet);

ModuleRoute facetStartRoute(
  String instanceId,
  DiscoveryMediaType type,
  DiscoveryFacet facet,
) => ModuleRoute(
  instanceId: instanceId,
  path: discoverPattern,
  query: {
    'type': type.name,
    'facet': facet.kind.name,
    'id': '${facet.id}',
    'name': facet.name,
  },
);

String titlePath(String pattern, DiscoveryTitle title) => titleRefPath(
  pattern,
  DiscoveryRef(mediaType: title.mediaType, tmdbId: title.tmdbId),
);

String titleRefPath(String pattern, DiscoveryRef ref) => pattern
    .replaceFirst(':mediaType', ref.mediaType.name)
    .replaceFirst(':tmdbId', '${ref.tmdbId}');

String seasonPath(DiscoveryRef ref, int season) =>
    titleRefPath(seasonPattern, ref).replaceFirst(':season', '$season');

String personPath(int id) => personPattern.replaceFirst(':personId', '$id');

String collectionPath(int id) =>
    collectionPattern.replaceFirst(':collectionId', '$id');
