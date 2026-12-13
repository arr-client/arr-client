library;

import 'package:core/core.dart';

import '../api/seerr_api.dart';
import 'records.dart';

final class DestinationProfile {
  const DestinationProfile({required this.id, required this.name});

  final int id;

  final String name;
}

final class DestinationServer {
  const DestinationServer({
    required this.id,
    required this.name,
    required this.isDefault,
    required this.defaultProfileId,
    required this.profiles,
  });

  final int id;

  final String name;

  final bool isDefault;

  final int? defaultProfileId;

  final List<DestinationProfile> profiles;

  String? get defaultProfileName {
    for (final profile in profiles) {
      if (profile.id == defaultProfileId) return profile.name;
    }
    return null;
  }
}

final class Destination {
  const Destination({required this.serverId, this.profileId});

  final int serverId;

  final int? profileId;
}

typedef _Listed = ({
  int id,
  String name,
  bool isDefault,
  bool is4k,
  int? profileId,
});

final class SeerrDestinationAdapter {
  SeerrDestinationAdapter(InstanceContext context) : _api = SeerrApi(context);

  final SeerrApi _api;

  ServiceResult<List<DestinationServer>> servers(
    DiscoveryMediaType type, {
    required bool is4k,
  }) async {
    final service = switch (type) {
      DiscoveryMediaType.movie => 'radarr',
      DiscoveryMediaType.series => 'sonarr',
    };
    final List<_Listed> listed;
    switch (await readRecords(_api, 'service/$service', _listed)) {
      case Err(:final error):
        return Err(error);
      case Ok(:final value):
        listed = [
          for (final server in value)
            if (server.is4k == is4k) server,
        ];
    }
    final answers = await Future.wait([
      for (final server in listed) _profiles('service/$service/${server.id}'),
    ]);
    final servers = <DestinationServer>[];
    for (final (index, answer) in answers.indexed) {
      switch (answer) {
        case Err(:final error):
          return Err(error);
        case Ok(:final value):
          final server = listed[index];
          servers.add(
            DestinationServer(
              id: server.id,
              name: server.name,
              isDefault: server.isDefault,
              defaultProfileId: server.profileId,
              profiles: value,
            ),
          );
      }
    }
    return Ok(servers);
  }

  static _Listed _listed(JsonObject object) => (
    id: requireInt(object, 'id'),
    name: requireString(object, 'name'),
    isDefault: object['isDefault'] == true,
    is4k: object['is4k'] == true,
    profileId: switch (object['activeProfileId']) {
      final int id => id,
      _ => null,
    },
  );

  ServiceResult<List<DestinationProfile>> _profiles(String path) => readRecord(
    _api,
    path,
    (object) => [
      for (final profile in asObjects(object['profiles']))
        DestinationProfile(
          id: requireInt(profile, 'id'),
          name: requireString(profile, 'name'),
        ),
    ],
  );
}
