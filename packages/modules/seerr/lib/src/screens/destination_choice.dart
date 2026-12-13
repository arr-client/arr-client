library;

import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/destinations.dart';
import '../l10n/generated/seerr_localizations.dart';

DestinationServer? effectiveServer(
  List<DestinationServer> servers,
  int? chosen,
) {
  for (final server in servers) {
    if (server.id == chosen) return server;
  }
  for (final server in servers) {
    if (server.isDefault) return server;
  }
  return null;
}

DestinationProfile? effectiveProfile(DestinationServer? server, int? chosen) {
  for (final profile in server?.profiles ?? const <DestinationProfile>[]) {
    if (profile.id == chosen) return profile;
  }
  return null;
}

bool offersChoice(List<DestinationServer> servers) =>
    servers.length > 1 ||
    servers.length == 1 && servers.single.profiles.length > 1;

Destination? destinationOf(
  List<DestinationServer> servers, {
  required int? serverId,
  required int? profileId,
}) {
  final server = effectiveServer(servers, serverId);
  if (server == null) return null;
  final profile = effectiveProfile(server, profileId);
  if (profile == null && server.isDefault) return null;
  return Destination(serverId: server.id, profileId: profile?.id);
}

class DestinationChoice extends StatelessWidget {
  const DestinationChoice({
    required this.servers,
    required this.serverId,
    required this.profileId,
    required this.onServer,
    required this.onProfile,
    super.key,
  });

  final List<DestinationServer> servers;

  final int? serverId;

  final int? profileId;

  final ValueChanged<int> onServer;

  final ValueChanged<int?> onProfile;

  @override
  Widget build(BuildContext context) {
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final server = effectiveServer(servers, serverId);
    final profile = effectiveProfile(server, profileId);
    final defaultName = server?.defaultProfileName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            strings.destinationHeading,
            style: theme.textTheme.titleMedium,
          ),
        ),
        if (servers.length > 1) ...[
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text(
              strings.destinationServer,
              style: theme.textTheme.titleSmall,
            ),
          ),
          RadioGroup<int>(
            groupValue: server?.id,
            onChanged: (id) {
              if (id != null) onServer(id);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, option) in servers.indexed)
                  RadioListTile<int>(
                    key: ValueKey('server-${option.id}'),
                    contentPadding: EdgeInsets.zero,
                    value: option.id,
                    title: Text(
                      option.isDefault
                          ? strings.destinationServerDefault(
                              serverText(option.name) ??
                                  strings.destinationServerNumbered(index + 1),
                            )
                          : serverText(option.name) ??
                                strings.destinationServerNumbered(index + 1),
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (server != null && server.profiles.length > 1) ...[
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text(
              strings.destinationProfile,
              style: theme.textTheme.titleSmall,
            ),
          ),
          RadioGroup<int?>(
            groupValue: profile?.id,
            onChanged: onProfile,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RadioListTile<int?>(
                  key: const ValueKey('profile-default'),
                  contentPadding: EdgeInsets.zero,
                  value: null,
                  title: Text(switch (serverText(defaultName)) {
                    final name? => strings.destinationProfileDefaultNamed(name),
                    null => strings.destinationProfileDefault,
                  }),
                ),
                for (final (index, option) in server.profiles.indexed)
                  RadioListTile<int?>(
                    key: ValueKey('profile-${option.id}'),
                    contentPadding: EdgeInsets.zero,
                    value: option.id,
                    title: Text(
                      serverText(option.name) ??
                          strings.destinationProfileNumbered(index + 1),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(strings.destinationNote),
      ],
    );
  }
}
