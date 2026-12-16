import '../artwork/artwork_loader.dart';
import '../cache/cache_scope.dart';
import '../instances/instance.dart';
import '../logging/logger.dart';
import '../network/service_http_client.dart';
import '../platform/file_chooser.dart';
import '../preferences/albums_layout.dart';
import '../preferences/episode_columns.dart';
import '../seen/seen_repository.dart';
import 'app_navigator.dart';
import 'session_authenticator.dart';

final class InstanceContext {
  const InstanceContext({
    required this.instance,
    required this.http,
    required this.artwork,
    required this.navigator,
    required this.cache,
    required this.logger,
    this.session,
    this.seen,
    this.episodeColumns,
    this.albumsLayout,
    this.files,
  });

  final Instance instance;

  final ServiceHttpClient http;

  final ArtworkLoader artwork;

  final AppNavigator navigator;

  final CacheScope cache;

  final Logger logger;

  final SessionAuthenticator? session;

  final SeenScope? seen;

  final EpisodeColumnsScope? episodeColumns;

  final AlbumsLayoutScope? albumsLayout;

  final FileChooser? files;
}
