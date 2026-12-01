/// Seerr service module for arr-client, which also serves its predecessors
/// Overseerr and Jellyseerr.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'src/adapters/discovery.dart';
import 'src/adapters/requests.dart';
import 'src/adapters/seasons.dart';
import 'src/api/probe.dart';
import 'src/api/refusals.dart';
import 'src/api/session_handler.dart';
import 'src/screens/seerr_screens.dart';
import 'src/screens/seerr_source.dart';

// The app adds its delegate to the others, for the strings of the screens.
export 'src/l10n/generated/seerr_localizations.dart' show SeerrLocalizations;

const _product = 'Seerr';

const _descriptor = ModuleDescriptor(
  displayName: _product,
  // Material's `add_to_queue`; widgets.dart has no named icons.
  icon: IconData(0xe05f, fontFamily: 'MaterialIcons'),
  category: ModuleCategory.requests,
  authKinds: [
    AuthKind.userPassword,
    AuthKind.mediaServerAccount,
    AuthKind.apiKey,
  ],
  // A wrong key gets the 403 of a missing permission, and a refused delete a
  // 401, so the core asks `auth/me`, which needs only a good key.
  apiKeyHeader: ApiKeyHeader(
    'X-Api-Key',
    check: ApiKeyCheck(path: 'api/v1/auth/me', refuses: isNoPermission),
  ),
  defaultPort: 5055,
  minimumVersion: '3.0',
  testedVersion: '3.5.2',
);

/// The Seerr service.
final class SeerrModule implements ServiceModule {
  // One for each connection to an instance, which is its client: the app may
  // build the context anew while a screen is open, as after a rename. The
  // screens' state is kept under it.
  final _sources = Expando<SeerrSource>();

  // Likewise, so that a request sent from a screen is heard of by whoever
  // else asked the instance for its requests.
  final _sends = Expando<StreamController<RequestSend>>();

  SeerrRequestAdapter _requests(InstanceContext context) => SeerrRequestAdapter(
    context,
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

  // Every supported version and identity may browse and see requests; what else
  // it may do is in the session's permissions.
  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => const {CapabilityKind.discovery, CapabilityKind.request};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DiscoveryProvider) => SeerrDiscoveryAdapter(context),
      const (RequestProvider) => _requests(context),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => seerrScreens(
    (context) => _sources[context.http] ??= SeerrSource(
      instanceId: context.instance.id,
      discovery: SeerrDiscoveryAdapter(context),
      requests: _requests(context),
      seasons: SeerrSeasonAdapter(context),
      artwork: context.artwork,
      logger: context.logger,
    ),
  );
}
