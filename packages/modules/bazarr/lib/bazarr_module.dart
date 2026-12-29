library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'src/adapters/probe.dart';
import 'src/adapters/subtitles.dart';
import 'src/adapters/system.dart';
import 'src/api/bazarr_api.dart';
import 'src/screens/bazarr_screens.dart';
import 'src/screens/bazarr_source.dart';

export 'src/l10n/generated/bazarr_localizations.dart' show BazarrLocalizations;
export 'src/models/upload_rules.dart'
    show uploadExtensions, uploadMaxBytes, uploadMimeTypes;

final class BazarrModule implements ServiceModule {
  final _sources = Expando<BazarrSource>();

  @override
  String get id => 'bazarr';

  @override
  ModuleDescriptor get descriptor => const ModuleDescriptor(
    displayName: 'Bazarr',
    icon: IconData(0xf3fd, fontFamily: 'MaterialIcons'),
    accent: Color(0xFF6B7280),
    category: ModuleCategory.subtitles,
    authKinds: [AuthKind.apiKey],
    apiKeyHeader: ApiKeyHeader('X-API-KEY'),
    defaultPort: 6767,
    apiKeyPlace: ApiKeyPlace.settingsGeneralSecurity,
    minimumVersion: minimumVersion,
    testedVersion: testedVersion,
  );

  @override
  SessionHandler? get sessionHandler => null;

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) =>
      probeBazarr(context.http);

  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => const {CapabilityKind.subtitle, CapabilityKind.health};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (SubtitleProvider) => _provider(context),
      const (HealthProvider) => BazarrSystemAdapter(BazarrApi(context.http)),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => bazarrScreens(_source);

  BazarrSource _source(InstanceContext context) =>
      _sources[context.http] ??= BazarrSource(
        instanceId: context.instance.id,
        provider: _provider(context),
        api: BazarrApi(context.http),
        logger: context.logger,
        cache: context.cache,
        files: context.files,
        artwork: context.artwork,
      );

  BazarrSubtitleProvider _provider(InstanceContext context) =>
      BazarrSubtitleProvider(BazarrApi(context.http), context.instance.id);
}
