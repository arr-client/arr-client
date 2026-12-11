import 'package:core/core.dart';

import '../src/l10n/generated/app_localizations.dart';

typedef HealthWording = ({String text, String? key});

HealthWording healthWording(AppLocalizations strings, HealthIssue issue) {
  final key = issue.messageKey;
  if (key == null) return (text: issue.message, key: null);
  final sentence = _sentences[key];
  if (sentence != null) return (text: sentence(strings), key: null);
  return (text: strings.healthUnknown(issue.source), key: key);
}

String healthWordingText(HealthWording wording) =>
    [wording.text, ?wording.key].join('\n');

final _sentences = <String, String Function(AppLocalizations)>{
  'DownloadClientStatusCheckAllClientMessage': (s) =>
      s.healthKeyDownloadClientStatusCheckAllClient,
  'DownloadClientStatusCheckSingleClientMessage': (s) =>
      s.healthKeyDownloadClientStatusCheckSingleClient,
  'DownloadClientSortingCheckMessage': (s) => s.healthKeyDownloadClientSorting,
  'SystemTimeCheckMessage': (s) => s.healthKeySystemTimeCheck,
  'SystemTimeHealthCheckMessage': (s) => s.healthKeySystemTimeCheck,
  'MountCheckMessage': (s) => s.healthKeyMountCheck,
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
  'TorrentClientDisconnectedMessage': (s) =>
      s.healthKeyTorrentClientDisconnected,
  'TorrentClientFirewalledMessage': (s) => s.healthKeyTorrentClientFirewalled,
  'TorrentClientDiskSpaceLowMessage': (s) =>
      s.healthKeyTorrentClientDiskSpaceLow,
};
