import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../api/bazarr_api.dart';
import '../models/language_profile.dart';
import '../models/provider_status.dart';
import '../models/upload_rules.dart';

final class BazarrSource {
  BazarrSource({
    required this.instanceId,
    required this.provider,
    required this.api,
    required this.logger,
    required this.cache,
    this.files,
    this.artwork,
  });

  final String instanceId;

  final SubtitleProvider provider;

  final BazarrApi api;

  ServiceResult<List<ProviderStatus>> providerStatuses() =>
      guard(() => api.providerStatuses(readProviderStatuses));

  ServiceResult<List<LanguageProfile>> languageProfiles() =>
      guard(() => api.languageProfiles(readLanguageProfiles));

  ServiceResult<List<UploadLanguage>> enabledLanguages() =>
      guard(() => api.languages(readEnabledLanguages));

  final Logger logger;

  final CacheScope cache;

  final FileChooser? files;

  final ArtworkLoader? artwork;

  final postersRefused = ValueNotifier<bool>(false);

  ServiceResult<T> guard<T>(
    ServiceResult<T> Function() request, {
    ServiceFailure otherwise = const MalformedResponse(),
  }) async {
    try {
      return await request();
    } catch (error) {
      logger.log(
        LogLevel.error,
        'A Bazarr request failed (${error.runtimeType})',
      );
      return Err(otherwise);
    }
  }
}
