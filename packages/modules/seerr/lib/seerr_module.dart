library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'src/adapters/board.dart';
import 'src/adapters/destinations.dart';
import 'src/adapters/discovery.dart';
import 'src/adapters/requests.dart';
import 'src/adapters/seasons.dart';
import 'src/api/probe.dart';
import 'src/api/refusals.dart';
import 'src/api/session_handler.dart';
import 'src/screens/request_lookup.dart';
import 'src/screens/seerr_screens.dart';
import 'src/screens/seerr_source.dart';

export 'src/l10n/generated/seerr_localizations.dart' show SeerrLocalizations;
export 'src/screens/title_watch.dart' show WatchHost, WhereToWatch;

const _product = 'Seerr';

String _minimumFor(String version) => seerrMinimum(version, '3.0');

const _descriptor = ModuleDescriptor(
  displayName: _product,
  icon: IconData(0xe05f, fontFamily: 'MaterialIcons'),
  accent: Color(0xFF7A5BC0),
  category: ModuleCategory.requests,
  authKinds: [
    AuthKind.userPassword,
    AuthKind.mediaServerAccount,
    AuthKind.quickConnect,
    AuthKind.apiKey,
  ],
  apiKeyHeader: ApiKeyHeader(
    'X-Api-Key',
    check: ApiKeyCheck(path: 'api/v1/auth/me', refuses: isNoPermission),
  ),
  defaultPort: 5055,
  apiKeyPlace: ApiKeyPlace.settingsGeneral,
  minimumVersion: '3.0',
  minimumForVersion: _minimumFor,
  testedVersion: '3.5.2',
);

final class SeerrModule implements ServiceModule {
  final _sources = Expando<SeerrSource>();

  final _sends = Expando<StreamController<RequestSend>>();

  final _boards = Expando<SeerrBoardFeed>();

  SeerrBoardFeed _board(InstanceContext context) =>
      _boards[context.http] ??= SeerrBoardFeed(context);

  SeerrRequestAdapter _requests(InstanceContext context) => SeerrRequestLookup(
    context,
    _board(context),
    sends: _sends[context.http] ??= StreamController<RequestSend>.broadcast(),
  );

  @override
  String get id => 'seerr';

  @override
  ModuleDescriptor get descriptor => _descriptor;

  @override
  SessionHandler? get sessionHandler => const SeerrSessionHandler();

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) => probeSeerr(
    context,
    product: _product,
    minimumVersion: _descriptor.minimumVersion,
    testedVersion: _descriptor.testedVersion,
  );

  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => const {
    CapabilityKind.discovery,
    CapabilityKind.request,
    CapabilityKind.health,
  };

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => SeerrDiscoveryAdapter(context),
      const (RequestProvider) => _requests(context),
      const (HealthProvider) => SeerrHealth(
        _board(context),
        context.instance.lastProbe?.product ?? _product,
      ),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => seerrScreens((context) {
    final discovery = SeerrDiscoveryAdapter(context);
    return _sources[context.http] ??= SeerrSource(
      instanceId: context.instance.id,
      discovery: discovery,
      titles: discovery,
      requests: _requests(context),
      seasons: SeerrSeasonAdapter(context),
      destinations: SeerrDestinationAdapter(context),
      artwork: context.artwork,
      logger: context.logger,
      layout: context.discoverLayout,
      saved: context.savedTitles,
      followed: context.followedPeople,
      watchRegion: context.watchRegion,
    );
  });
}
