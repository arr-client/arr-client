library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';

const _target = 48.0;

class ArtistLinks extends StatelessWidget {
  const ArtistLinks(this.links, {super.key});

  final List<ArtistLink> links;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [for (final link in links) _LinkButton(link)],
  );
}

class _LinkButton extends StatelessWidget {
  const _LinkButton(this.link);

  final ArtistLink link;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    void open() => unawaited(
      openExternalPage(
        context,
        link.url,
        failedMessage: strings.linkFailed('${link.url}'),
      ),
    );
    return Semantics(
      button: true,
      label: strings.linkOpen(link.name),
      excludeSemantics: true,
      onTap: open,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(_target, _target),
        ),
        onPressed: open,
        icon: const Icon(Icons.open_in_new),
        label: Text(link.name),
      ),
    );
  }
}
