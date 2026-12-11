library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'src/adapters/health.dart';
import 'src/adapters/probe.dart';
import 'src/adapters/progress.dart';
import 'src/adapters/system.dart';

import 'src/adapters/torrent_detail_reader.dart';
import 'src/adapters/torrent_feed.dart';
import 'src/api/qbittorrent_api.dart';
import 'src/api/session_handler.dart';
import 'src/l10n/texts.dart';
import 'src/screens/torrent_detail_screen.dart';
import 'src/screens/torrents_screen.dart';
import 'src/torrent_route.dart';
import 'src/torrents_route.dart';

export 'src/l10n/generated/qbittorrent_localizations.dart'
    show QbittorrentLocalizations;

const _product = 'qBittorrent';

const _descriptor = ModuleDescriptor(
  displayName: _product,
  icon: IconData(0xeff2, fontFamily: 'MaterialIcons'),
  accent: Color(0xFF2F67BA),
  category: ModuleCategory.downloadClient,
  authKinds: [AuthKind.apiKey, AuthKind.userPassword],
  apiKeyHeader: ApiKeyHeader(
    'Authorization',
    prefix: 'Bearer ',
    rejectionStatus: 403,
  ),
  defaultPort: 8080,
  minimumVersion: '4.4',
  testedVersion: '5.3.1',
  authNotes: [
    AuthNote(
      authKind: AuthKind.apiKey,
      onlyWithBasicAuth: true,
      text: apiKeyBasicAuthNote,
    ),
    AuthNote(
      authKind: AuthKind.userPassword,
      onlyWithBasicAuth: true,
      text: passwordBasicAuthNote,
    ),
  ],
);

final class QbittorrentModule implements ServiceModule {
  final _feeds = Expando<TorrentFeed>();

  final _systems = Expando<QbittorrentSystem>();

  final _readers = Expando<TorrentDetailReader>();

  @override
  String get id => 'qbittorrent';

  @override
  ModuleDescriptor get descriptor => _descriptor;

  @override
  SessionHandler? get sessionHandler => const QbittorrentSessionHandler();

  @override
  ServiceResult<ProbeResult> probe(InstanceContext context) => probeQbittorrent(
    context,
    product: _product,
    minimumVersion: _descriptor.minimumVersion,
    testedVersion: _descriptor.testedVersion,
  );

  @override
  Set<CapabilityKind> capabilitiesFor(
    ProbeResult probe,
    SessionInfo? session,
  ) => const {CapabilityKind.downloadProgress, CapabilityKind.health};

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (DownloadProgressProvider) => QbittorrentProgressAdapter(
        context,
        _feed(context),
      ),
      const (HealthProvider) => _systems[context.http] ??= QbittorrentSystem(
        QbittorrentApi(context),
        QbittorrentHealth(_feed(context)),
      ),
      _ => null,
    };
    return found as T?;
  }

  @override
  List<ModuleScreen> routes() => [
    ModuleScreen(
      path: torrentsPattern,
      builder: (context, instance, parameters) => TorrentsScreen(
        feed: _feed(instance),
        name: instance.instance.name,
        instanceId: instance.instance.id,
      ),
    ),
    ModuleScreen(
      path: torrentPattern,
      builder: (context, instance, parameters) => TorrentDetailScreen(
        reader: _reader(instance),
        feed: _feed(instance),
        hash: parameters[torrentHashParameter] ?? '',
      ),
    ),
  ];

  TorrentDetailReader _reader(InstanceContext context) =>
      _readers[context.http] ??= TorrentDetailReader(
        QbittorrentApi(context),
        context.logger,
      );

  TorrentFeed _feed(InstanceContext context) => _feeds[context.http] ??=
      TorrentFeed(QbittorrentApi(context), context.logger, context.cache);
}
