library;

import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'src/adapters/activity.dart';
import 'src/adapters/files.dart';
import 'src/adapters/library.dart';
import 'src/adapters/lookup.dart';
import 'src/adapters/manage.dart';
import 'src/adapters/overview.dart';
import 'src/adapters/system.dart';
import 'src/api/sonarr_api.dart';
import 'src/screens/sonarr_screens.dart';
import 'src/screens/sonarr_sources.dart';

export 'src/l10n/generated/sonarr_localizations.dart' show SonarrLocalizations;

const _product = 'Sonarr';

const _descriptor = ModuleDescriptor(
  displayName: _product,
  icon: IconData(0xf46b, fontFamily: 'MaterialIcons'),
  accent: Color(0xFF2E9FC9),
  category: ModuleCategory.series,
  authKinds: [AuthKind.apiKey],
  apiKeyHeader: ApiKeyHeader('X-Api-Key'),
  defaultPort: 8989,
  apiKeyPlace: ApiKeyPlace.settingsGeneralSecurity,
  minimumVersion: '4.0',
  testedVersion: '4.0.20.3014',
);

final _versionPattern = RegExp(r'^\d{1,9}(\.\d{1,9})*$');

final class SonarrModule implements ServiceModule {
  final _sources = Expando<SonarrSources>();

  @override
  String get id => 'sonarr';

  @override
  ModuleDescriptor get descriptor => _descriptor;

  @override
  SessionHandler? get sessionHandler => null;

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) async {
    final answer = await context.http.send(
      ServiceRequest(HttpMethod.get, 'api/v3/system/status'),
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
      const (LibraryProvider) => SonarrLibraryAdapter(
        SonarrApi(context),
        context.cache,
      ),
      const (LookupProvider) => SonarrLookupAdapter(SonarrApi(context)),
      const (CommandProvider) => SonarrCommandAdapter(SonarrApi(context)),
      const (ReleaseProvider) => SonarrReleaseAdapter(SonarrApi(context)),
      const (QueueProvider) => SonarrQueueAdapter(SonarrApi(context)),
      const (HistoryProvider) => SonarrHistoryAdapter(SonarrApi(context)),
      const (CalendarProvider) => SonarrCalendarAdapter(SonarrApi(context)),
      const (WantedProvider) => SonarrWantedAdapter(SonarrApi(context)),
      const (HealthProvider) => SonarrSystemAdapter(SonarrApi(context)),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => sonarrScreens(
    (context) => _sources[context.http] ??= SonarrSources(
      instanceId: context.instance.id,
      library: SonarrLibraryAdapter(SonarrApi(context), context.cache),
      history: SonarrHistoryAdapter(SonarrApi(context)),
      commands: SonarrCommandAdapter(SonarrApi(context)),
      files: SonarrFiles(SonarrApi(context)),
      artwork: context.artwork,
      navigator: context.navigator,
      version: context.instance.detectedVersion,
      removals: context.cache.removals,
      seen: context.seen,
      episodeColumns: context.episodeColumns,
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
