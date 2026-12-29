library;

import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:servarr/servarr.dart';

import 'src/adapters/history.dart';
import 'src/adapters/indexer_search.dart';
import 'src/adapters/setup.dart';
import 'src/adapters/system.dart';
import 'src/screens/indexer_screen.dart';
import 'src/screens/prowlarr_source.dart';
import 'src/search_route.dart';

export 'src/l10n/generated/prowlarr_localizations.dart'
    show ProwlarrLocalizations;

const _product = 'Prowlarr';

const _apiPath = 'api/v1';

const _minimumVersion = '1.17.2.4511';
const _testedVersion = '3.1.0.5799';

final _versionPattern = RegExp(r'^\d{1,9}(\.\d{1,9})*$');

final class ProwlarrModule implements ServiceModule {
  final _sources = Expando<ProwlarrSource>();

  @override
  String get id => 'prowlarr';

  @override
  ModuleDescriptor get descriptor => const ModuleDescriptor(
    displayName: _product,
    icon: IconData(0xf45f, fontFamily: 'MaterialIcons'),
    accent: Color(0xFFD9632B),
    category: ModuleCategory.indexers,
    authKinds: [AuthKind.apiKey],
    apiKeyHeader: ApiKeyHeader('X-Api-Key'),
    defaultPort: 9696,
    apiKeyPlace: ApiKeyPlace.settingsGeneralSecurity,
    minimumVersion: _minimumVersion,
    testedVersion: _testedVersion,
  );

  @override
  SessionHandler? get sessionHandler => null;

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) async {
    final answer = await context.http.send(
      ServiceRequest(HttpMethod.get, '$_apiPath/system/status'),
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
  ) => const {CapabilityKind.indexerSearch, CapabilityKind.health};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (IndexerSearchProvider) => ProwlarrIndexerSearchAdapter(
        _client(context),
        context.instance.id,
      ),
      const (HealthProvider) => ProwlarrSystemAdapter(_client(context)),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(path: searchPattern, builder: _search),
  ];

  Widget _search(
    BuildContext context,
    InstanceContext instance,
    Map<String, String> parameters,
  ) => IndexerScreen(
    source: _sources[instance.http] ??= ProwlarrSource(
      instanceId: instance.instance.id,
      provider: ProwlarrIndexerSearchAdapter(
        _client(instance),
        instance.instance.id,
      ),
      history: ProwlarrHistory(_client(instance)),
      setup: ProwlarrSetup(_client(instance)),
      logger: instance.logger,
      cache: instance.cache,
    ),
    name: instance.instance.name,
    onlyIndexer: int.tryParse(parameters[indexerParameter] ?? ''),
  );
}

ServarrClient _client(InstanceContext context) => ServarrClient(
  context.http,
  apiPath: _apiPath,
  includeUnknownParameter: '',
  refs: (_) => (item: null, parent: null),
);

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
