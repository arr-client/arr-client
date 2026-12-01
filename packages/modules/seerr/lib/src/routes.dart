/// The paths of the Seerr screens, which the module's capabilities point to.
library;

import 'package:core/core.dart';

/// Discovery.
const discoverPattern = 'seerr/discover';

/// One title. `mediaType` is a [DiscoveryMediaType] name.
const titlePattern = 'seerr/titles/:mediaType/:tmdbId';

/// Requesting one title; the query `is4k` chooses the variant.
const requestPattern = 'seerr/titles/:mediaType/:tmdbId/request';

/// What the user may still request. Only the module's screens lead to it.
const quotaPattern = 'seerr/quota';

/// The list of requests.
const requestsPattern = 'seerr/requests';

/// The list of issues.
const issuesPattern = 'seerr/issues';

/// One issue with its conversation. Only the module's screens lead to it.
const issuePattern = 'seerr/issues/:issueId';

/// Reporting a problem with one title. Only the module's screens lead to it.
const reportIssuePattern = 'seerr/titles/:mediaType/:tmdbId/issue';

/// [pattern] filled in with [title].
String titlePath(String pattern, DiscoveryTitle title) => titleRefPath(
  pattern,
  DiscoveryRef(mediaType: title.mediaType, tmdbId: title.tmdbId),
);

/// [pattern] filled in with the title that [ref] names.
String titleRefPath(String pattern, DiscoveryRef ref) => pattern
    .replaceFirst(':mediaType', ref.mediaType.name)
    .replaceFirst(':tmdbId', '${ref.tmdbId}');
