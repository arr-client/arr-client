import 'package:core/core.dart';

import '../src/l10n/generated/app_localizations.dart';

/// How a health problem reads to the user: [text] is the sentence and [key]
/// the server's localisation key when the server sent one instead of a
/// sentence and the app has no sentence for it (shown on a second line so the
/// user can search it).
typedef HealthWording = ({String text, String? key});

/// The server's own sentence, or, where it sent a localisation key (Radarr
/// 7.0 does for some checks), the app's sentence for a key it knows. A key it
/// does not know reads as a generic line naming the check, with the key kept.
HealthWording healthWording(AppLocalizations strings, HealthIssue issue) {
  final key = issue.messageKey;
  if (key == null) return (text: issue.message, key: null);
  final sentence = _sentences[key];
  if (sentence != null) return (text: sentence(strings), key: null);
  return (text: strings.healthUnknown(issue.source), key: key);
}

/// The wording as one text, for a notification.
String healthWordingText(HealthWording wording) =>
    [wording.text, ?wording.key].join('\n');

/// The sentences for the keys a server may send in place of its translation.
/// A server translates the keys its own en.json has, so only a key missing
/// there reaches the app. Checked 2026-12-04 against the en.json of Radarr,
/// Sonarr, Lidarr, Readarr and Prowlarr (develop), Radarr v5.6.0.8846 and
/// Sonarr v4.0.0.748; every key below is in at least one of them with this
/// meaning, and the sentences leave out the {placeholders}.
///
/// Radarr 7.0.3 leaks the first three (in Radarr 5.6.0.8846's en.json, not in
/// develop's). The rest are the same checks under the names other services
/// use, and Radarr's old names for system time and mount, kept in case a
/// server leaks them too.
final _sentences = <String, String Function(AppLocalizations)>{
  // Leaked by Radarr 7.0.3.
  'DownloadClientStatusCheckAllClientMessage': (s) =>
      s.healthKeyDownloadClientStatusCheckAllClient,
  'DownloadClientStatusCheckSingleClientMessage': (s) =>
      s.healthKeyDownloadClientStatusCheckSingleClient,
  'DownloadClientSortingCheckMessage': (s) => s.healthKeyDownloadClientSorting,
  // In Radarr 5.6.0.8846's en.json, not in Radarr develop's; in Lidarr's or
  // Readarr's.
  'SystemTimeCheckMessage': (s) => s.healthKeySystemTimeCheck,
  'SystemTimeHealthCheckMessage': (s) => s.healthKeySystemTimeCheck,
  'MountCheckMessage': (s) => s.healthKeyMountCheck,
  // Keys in the en.json of Radarr, Lidarr, Readarr, Sonarr or Prowlarr.
  'DownloadClientCheckNoneAvailableMessage': (s) =>
      s.healthKeyDownloadClientCheckNoneAvailable,
  'DownloadClientCheckUnableToCommunicateMessage': (s) =>
      s.healthKeyDownloadClientCheckUnableToCommunicate,
  'DownloadClientRemovesCompletedDownloadsHealthCheckMessage': (s) =>
      s.healthKeyDownloadClientRemovesCompletedDownloads,
  'DownloadClientRootFolderHealthCheckMessage': (s) =>
      s.healthKeyDownloadClientRootFolder,
  'ImportMechanismHealthCheckMessage': (s) => s.healthKeyImportMechanism,
  'IndexerStatusCheckAllClientMessage': (s) =>
      s.healthKeyIndexerStatusCheckAllClient,
  'IndexerStatusCheckSingleClientMessage': (s) =>
      s.healthKeyIndexerStatusCheckSingleClient,
  'IndexerLongTermStatusCheckAllClientMessage': (s) =>
      s.healthKeyIndexerLongTermStatusCheckAllClient,
  'IndexerLongTermStatusCheckSingleClientMessage': (s) =>
      s.healthKeyIndexerLongTermStatusCheckSingleClient,
  'IndexerRssHealthCheckNoAvailableIndexers': (s) =>
      s.healthKeyIndexerRssHealthCheckNoAvailableIndexers,
  'IndexerRssHealthCheckNoIndexers': (s) =>
      s.healthKeyIndexerRssHealthCheckNoIndexers,
  'IndexerSearchCheckNoAvailableIndexersMessage': (s) =>
      s.healthKeyIndexerSearchCheckNoAvailableIndexers,
  'IndexerSearchCheckNoAutomaticMessage': (s) =>
      s.healthKeyIndexerSearchCheckNoAutomatic,
  'IndexerSearchCheckNoInteractiveMessage': (s) =>
      s.healthKeyIndexerSearchCheckNoInteractive,
  'IndexerDownloadClientHealthCheckMessage': (s) =>
      s.healthKeyIndexerDownloadClient,
  'ImportListStatusCheckAllClientMessage': (s) =>
      s.healthKeyImportListStatusCheckAllClient,
  'ImportListStatusCheckSingleClientMessage': (s) =>
      s.healthKeyImportListStatusCheckSingleClient,
  'NotificationStatusAllClientHealthCheckMessage': (s) =>
      s.healthKeyNotificationStatusAllClient,
  'NotificationStatusSingleClientHealthCheckMessage': (s) =>
      s.healthKeyNotificationStatusSingleClient,
  'RootFolderCheckSingleMessage': (s) => s.healthKeyRootFolderCheckSingle,
  'RootFolderCheckMultipleMessage': (s) => s.healthKeyRootFolderCheckMultiple,
  'RootFolderMissingHealthCheckMessage': (s) => s.healthKeyRootFolderMissing,
  'RootFolderMultipleMissingHealthCheckMessage': (s) =>
      s.healthKeyRootFolderMultipleMissing,
  'MovieCollectionRootFolderMissingRootHealthCheckMessage': (s) =>
      s.healthKeyMovieCollectionRootFolderMissingRoot,
  'MovieCollectionFolderMultipleMissingRootsHealthCheckMessage': (s) =>
      s.healthKeyMovieCollectionFolderMultipleMissingRoots,
  'MountMovieHealthCheckMessage': (s) => s.healthKeyMountMovie,
  'NamingConfigMovieFolderFormatDeprecatedHealthCheckMessage': (s) =>
      s.healthKeyNamingConfigMovieFolderFormatDeprecated,
  'ProxyBadRequestHealthCheckMessage': (s) => s.healthKeyProxyBadRequest,
  'ProxyFailedToTestHealthCheckMessage': (s) => s.healthKeyProxyFailedToTest,
  'ProxyResolveIpHealthCheckMessage': (s) => s.healthKeyProxyResolveIp,
  'UpdateAvailableHealthCheckMessage': (s) => s.healthKeyUpdateAvailable,
  'AllowedHostsNotConfiguredHealthCheckMessage': (s) =>
      s.healthKeyAllowedHostsNotConfigured,
  'ApiKeyValidationHealthCheckMessage': (s) => s.healthKeyApiKeyValidation,
  'AppDataLocationHealthCheckMessage': (s) => s.healthKeyAppDataLocation,
};
