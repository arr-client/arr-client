library;

import 'package:core/core.dart';

import '../../src/l10n/generated/app_localizations.dart';

typedef SameServer = ({String name, String scheme, String host});

List<SameServer> sameServers(
  Iterable<Instance> saved, {
  required String serviceType,
}) {
  final seen = <String>{};
  final servers = <SameServer>[];
  for (final instance in saved) {
    if (instance.serviceType == serviceType) continue;
    final url = instance.url;
    if (url.host.isEmpty || !url.hasScheme) continue;
    final host = url.host.toLowerCase().replaceFirst(RegExp(r'\.+$'), '');
    final key = '${url.scheme.toLowerCase()}://$host';
    if (!seen.add(key)) continue;
    servers.add((name: instance.name, scheme: url.scheme, host: url.host));
  }
  return servers;
}

String sameServerAddress(SameServer server, ModuleDescriptor descriptor) => Uri(
  scheme: server.scheme,
  host: server.host,
  port: descriptor.defaultPort,
).toString();

String apiKeyHelper(AppLocalizations strings, ModuleDescriptor descriptor) =>
    switch (descriptor.apiKeyPlace) {
      ApiKeyPlace.settingsGeneralSecurity => strings.formApiKeyHelperSecurity(
        descriptor.displayName,
      ),
      ApiKeyPlace.settingsGeneral => strings.formApiKeyHelperGeneral(
        descriptor.displayName,
      ),
      null => strings.formApiKeyHelper(descriptor.displayName),
    };
