library;

import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:ui/ui.dart';

import 'src/adapters/activity.dart';
import 'src/adapters/collections.dart';
import 'src/adapters/files.dart';
import 'src/adapters/library.dart';
import 'src/adapters/lookup.dart';
import 'src/adapters/manage.dart';
import 'src/adapters/overview.dart';
import 'src/adapters/system.dart';
import 'src/api/radarr_api.dart';
import 'src/movie_route.dart';
import 'src/screens/collections_screen.dart';
import 'src/screens/movie_detail.dart';
import 'src/screens/movie_detail_controller.dart';

export 'src/l10n/generated/radarr_localizations.dart' show RadarrLocalizations;

const _product = 'Radarr';

const _minimumVersion = '5.6';
const _testedVersion = '7.0.3.10918';

final _versionPattern = RegExp(r'^\d{1,9}(\.\d{1,9})*$');

final class RadarrModule implements ServiceModule {
  @override
  String get id => 'radarr';

  @override
  ModuleDescriptor get descriptor => const ModuleDescriptor(
    displayName: _product,
    icon: IconData(0xf1f5, fontFamily: 'MaterialIcons'),
    accent: Color(0xFFE0A300),
    category: ModuleCategory.movies,
    authKinds: [AuthKind.apiKey],
    apiKeyHeader: ApiKeyHeader('X-Api-Key'),
    defaultPort: 7878,
    apiKeyPlace: ApiKeyPlace.settingsGeneralSecurity,
    minimumVersion: _minimumVersion,
    testedVersion: _testedVersion,
  );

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
    CapabilityKind.wanted,
    CapabilityKind.calendar,
    CapabilityKind.health,
  };

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LibraryProvider) => RadarrLibraryAdapter(
        RadarrApi(context),
        context,
      ),
      const (LookupProvider) => RadarrLookupAdapter(
        RadarrApi(context),
        context.instance.id,
      ),
      const (CommandProvider) => RadarrCommandAdapter(
        RadarrApi(context),
        context.instance.id,
      ),
      const (ReleaseProvider) => RadarrReleaseAdapter(
        RadarrApi(context),
        context.instance.id,
      ),
      const (QueueProvider) => RadarrQueueAdapter(RadarrApi(context)),
      const (HistoryProvider) => RadarrHistoryAdapter(RadarrApi(context)),
      const (CalendarProvider) => RadarrCalendarAdapter(
        RadarrApi(context),
        context.instance.id,
      ),
      const (WantedProvider) => RadarrWantedAdapter(
        RadarrApi(context),
        context.instance.id,
        version: context.instance.detectedVersion,
      ),
      const (HealthProvider) => RadarrSystemAdapter(RadarrApi(context)),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => const [
    ModuleScreen(path: movieDetailPattern, builder: _movieDetail),
    ModuleScreen(path: collectionsPath, builder: _collections),
  ];
}

Widget _collections(
  BuildContext context,
  InstanceContext instance,
  Map<String, String> parameters,
) {
  final api = RadarrApi(instance);
  return CollectionsScreen(
    instance: instance,
    collections: RadarrCollections(api),
    commands: RadarrCommandAdapter(api, instance.instance.id),
  );
}

Widget _movieDetail(
  BuildContext context,
  InstanceContext instance,
  Map<String, String> parameters,
) {
  final id = int.tryParse(parameters[movieIdParameter] ?? '');
  if (id == null) return ItemGoneView();
  final api = RadarrApi(instance);
  return MovieDetailScreen(
    source: MovieDetailSource(
      instance: instance,
      movieId: id,
      library: RadarrLibraryAdapter(api, instance),
      history: RadarrHistoryAdapter(api),
      commands: RadarrCommandAdapter(api, instance.instance.id),
      files: RadarrFiles(api, instance.instance.id),
      collections: RadarrCollections(api),
    ),
  );
}

ServiceFailure _classify(HttpError error) {
  if (error.response case final response?
      when response.statusCode == 400 &&
          response.text.contains('Invalid Hostname')) {
    return const HostRejected();
  }
  if (error.failure is NotFound) return const WrongService();
  return error.failure;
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
  if (_compareVersions(version, _minimumVersion) < 0) {
    return Err(UnsupportedVersion(version: version, minimum: _minimumVersion));
  }
  return Ok(
    ProbeResult(
      product: _product,
      version: version,
      newerThanTested: _compareVersions(version, _testedVersion) > 0,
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
