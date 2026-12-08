library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import 'labels.dart';

typedef EditionChoice = ({AlbumEdition edition, bool switchesEditions});

class EditionPage extends StatefulWidget {
  const EditionPage({required this.editions, super.key});

  final List<AlbumEdition> editions;

  @override
  State<EditionPage> createState() => _EditionPageState();
}

class _EditionPageState extends State<EditionPage> {
  late final _current = widget.editions
      .where((edition) => edition.monitored)
      .firstOrNull
      ?.id;

  late var _chosen = _current;

  var _switches = false;

  @override
  Widget build(BuildContext context) {
    final strings = LidarrLocalizations.of(context);
    final picked = widget.editions
        .where((edition) => edition.id == _chosen)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.changeEdition),
        scrolledUnderElevation: 0,
      ),
      body: RadioGroup<int>(
        groupValue: _chosen,
        onChanged: (id) => setState(() => _chosen = id),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            SwitchListTile(
              title: Text(strings.editionSwitching),
              subtitle: Text(strings.editionSwitchingHint),
              value: _switches,
              onChanged: (on) => setState(() => _switches = on),
            ),
            const Divider(),
            for (final edition in widget.editions)
              RadioListTile<int>(
                key: ValueKey(edition.id),
                value: edition.id,
                title: Text(editionName(strings, edition)),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(editionFacts(strings, edition)),
                    if (edition.id == _current)
                      StateChip(
                        tone: ItemState.downloaded.tone(context),
                        icon: Icons.check_circle,
                        text: strings.editionInUse,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: picked == null || picked.id == _current
                ? null
                : () => Navigator.of(context).pop<EditionChoice>((
                    edition: picked,
                    switchesEditions: _switches,
                  )),
            child: Text(strings.reviewChange),
          ),
        ),
      ),
    );
  }
}
