library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';

const _target = 48.0;

const _shownAtOnce = 6;

class ArtistLinks extends StatefulWidget {
  const ArtistLinks(this.links, {super.key});

  final List<ArtistLink> links;

  @override
  State<ArtistLinks> createState() => _ArtistLinksState();
}

class _ArtistLinksState extends State<ArtistLinks>
    with AutomaticKeepAliveClientMixin {
  var _expanded = false;

  @override
  bool get wantKeepAlive => _expanded;

  void _toggle() {
    setState(() => _expanded = !_expanded);
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final strings = LidarrLocalizations.of(context);
    final links = widget.links;
    final labels = _labels(strings, links);
    final buttons = Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (var i = 0; i < links.length; i++) _LinkButton(links[i], labels[i]),
      ],
    );
    if (links.length <= _shownAtOnce) return buttons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MergeSemantics(
          child: Semantics(
            expanded: _expanded,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                minimumSize: const Size(_target, _target),
              ),
              onPressed: _toggle,
              icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              label: Text(
                _expanded ? strings.linksHide : strings.linksShow(links.length),
              ),
            ),
          ),
        ),
        if (_expanded) buttons,
      ],
    );
  }
}

List<String> _labels(LidarrLocalizations strings, List<ArtistLink> links) {
  final named = _repeated([for (final link in links) link.name]);
  final sited = [
    for (final link in links)
      named.contains(link.name)
          ? strings.linkWithSite(
              link.name,
              link.url.host.replaceFirst(RegExp(r'^www\.'), ''),
            )
          : link.name,
  ];
  final alike = _repeated(sited);
  final numbers = <String, int>{};
  return [
    for (final label in sited)
      alike.contains(label)
          ? strings.linkNumbered(
              label,
              numbers.update(label, (n) => n + 1, ifAbsent: () => 1),
            )
          : label,
  ];
}

Set<String> _repeated(List<String> values) {
  final seen = <String>{};
  return {
    for (final value in values)
      if (!seen.add(value)) value,
  };
}

class _LinkButton extends StatelessWidget {
  const _LinkButton(this.link, this.label);

  final ArtistLink link;

  final String label;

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
      label: strings.linkOpen(label),
      excludeSemantics: true,
      onTap: open,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(_target, _target),
        ),
        onPressed: open,
        icon: const Icon(Icons.open_in_new),
        label: Text(label),
      ),
    );
  }
}
