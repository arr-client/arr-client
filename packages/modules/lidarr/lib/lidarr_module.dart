library;

import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'src/adapters/activity.dart';
import 'src/adapters/album_editor.dart';
import 'src/adapters/files.dart';
import 'src/adapters/library.dart';
import 'src/adapters/lookup.dart';
import 'src/adapters/manage.dart';
import 'src/adapters/overview.dart';
import 'src/adapters/system.dart';
import 'src/api/lidarr_api.dart';
import 'src/screens/lidarr_screens.dart';
import 'src/screens/lidarr_sources.dart';

export 'src/l10n/generated/lidarr_localizations.dart' show LidarrLocalizations;

const _product = 'Lidarr';

const _firstWithLastSearchTime = '2.6.3.4389';

const _descriptor = ModuleDescriptor(
  displayName: _product,
  icon: IconData(0xf1fb, fontFamily: 'MaterialIcons'),
  accent: Color(0xFF0E9A5B),
  category: ModuleCategory.music,
  authKinds: [AuthKind.apiKey],
  apiKeyHeader: ApiKeyHeader('X-Api-Key'),
  defaultPort: 8686,
  apiKeyPlace: ApiKeyPlace.settingsGeneralSecurity,
  minimumVersion: '2.0.7',
  testedVersion: '3.1.6.5079',
);

final _versionPattern = RegExp(r'^\d{1,9}(\.\d{1,9})*$');

final class LidarrModule implements ServiceModule {
  final _sources = Expando<LidarrSources>();

  @override
  String get id => 'lidarr';

  @override
  ModuleDescriptor get descriptor => _descriptor;

  @override
  SessionHandler? get sessionHandler => null;

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) async {
    final answer = await context.http.send(
      ServiceRequest(HttpMethod.get, 'api/v1/system/status'),
    );
    return switch (answer) {
      Ok(:final value) => _readStatus(value),
      Err(:final error) => Err(_classify(error)),
    };
  }

  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => const {
    CapabilityKind.library,
    CapabilityKind.lookup,
    CapabilityKind.command,
    CapabilityKind.release,
    CapabilityKind.queue,
    CapabilityKind.history,
    CapabilityKind.calendar,
    CapabilityKind.wanted,
    CapabilityKind.health,
  };

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LibraryProvider) => LidarrLibraryAdapter(
        LidarrApi(context),
        context.cache,
      ),
      const (LookupProvider) => LidarrLookupAdapter(LidarrApi(context)),
      const (CommandProvider) => LidarrCommandAdapter(LidarrApi(context)),
      const (ReleaseProvider) => LidarrReleaseAdapter(LidarrApi(context)),
      const (QueueProvider) => LidarrQueueAdapter(LidarrApi(context)),
      const (HistoryProvider) => LidarrHistoryAdapter(LidarrApi(context)),
      const (CalendarProvider) => LidarrCalendarAdapter(LidarrApi(context)),
      const (WantedProvider) => LidarrWantedAdapter(
        LidarrApi(context),
        context.instance.id,
        reportsLastSearch: _reportsLastSearch(context.instance.detectedVersion),
      ),
      const (HealthProvider) => LidarrSystemAdapter(LidarrApi(context)),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => lidarrScreens(
    (context) => _sources[context.http] ??= LidarrSources(
      instanceId: context.instance.id,
      library: LidarrLibraryAdapter(LidarrApi(context), context.cache),
      history: LidarrHistoryAdapter(LidarrApi(context)),
      commands: LidarrCommandAdapter(LidarrApi(context)),
      editor: LidarrAlbumEditor(LidarrApi(context)),
      files: LidarrFiles(LidarrApi(context)),
      artwork: context.artwork,
      navigator: context.navigator,
      removals: context.cache.removals,
      albumsLayout: context.albumsLayout,
    ),
  );
}

ServiceFailure _classify(HttpError error) {
  final response = error.response;
  if (response != null &&
      response.statusCode == 400 &&
      response.text.contains('Invalid Hostname')) {
    return const HostRejected();
  }
  return switch (error.failure) {
    NotFound() => const WrongService(),
    final failure => failure,
  };
}

Result<ProbeResult, ServiceFailure> _readStatus(ServiceResponse response) {
  final text = response.text.trimLeft();
  if (text.startsWith('<')) return const Err(ProxyInterception());

  final Object? status;
  try {
    status = jsonDecode(text);
  } on FormatException {
    return const Err(MalformedResponse());
  }

  if (status is! Map<String, Object?> || status['appName'] != _product) {
    return const Err(WrongService());
  }
  final version = status['version'];
  if (version is! String || !_versionPattern.hasMatch(version)) {
    return const Err(MalformedResponse());
  }
  if (_compareVersions(version, _descriptor.minimumVersion) < 0) {
    return Err(
      UnsupportedVersion(version: version, minimum: _descriptor.minimumVersion),
    );
  }
  return Ok(
    ProbeResult(
      product: _product,
      version: version,
      newerThanTested: _compareVersions(version, _descriptor.testedVersion) > 0,
    ),
  );
}

bool _reportsLastSearch(String? version) =>
    version != null &&
    _versionPattern.hasMatch(version) &&
    _compareVersions(version, _firstWithLastSearchTime) >= 0;

int _compareVersions(String a, String b) {
  final left = a.split('.').map(int.parse).toList();
  final right = b.split('.').map(int.parse).toList();
  for (var i = 0; i < left.length || i < right.length; i++) {
    final order = (i < left.length ? left[i] : 0).compareTo(
      i < right.length ? right[i] : 0,
    );
    if (order != 0) return order;
  }
  return 0;
}
