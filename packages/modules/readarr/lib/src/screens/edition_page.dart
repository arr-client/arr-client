library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import 'labels.dart';

typedef EditionChoice = ({Edition edition, bool switchesEditions});

class EditionPage extends StatefulWidget {
  const EditionPage({
    required this.editions,
    required this.switchesEditions,
    super.key,
  });

  final List<Edition> editions;

  final bool switchesEditions;

  @override
  State<EditionPage> createState() => _EditionPageState();
}

class _EditionPageState extends State<EditionPage> {
  late final _current = widget.editions
      .where((edition) => edition.monitored)
      .firstOrNull
      ?.id;

  late var _chosen = _current;

  late var _switches = widget.switchesEditions;

  @override
  Widget build(BuildContext context) {
    final strings = ReadarrLocalizations.of(context);
    final picked = widget.editions
        .where((edition) => edition.id != null && edition.id == _chosen)
        .firstOrNull;
    final changed =
        picked != null &&
        (picked.id != _current || _switches != widget.switchesEditions);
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
              if (edition.id case final id?)
                RadioListTile<int>(
                  key: ValueKey(id),
                  value: id,
                  title: Text(editionName(strings, edition)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (editionFacts(strings, edition) case final facts
                          when facts.isNotEmpty)
                        Text(facts.join(strings.separator)),
                      for (final identifier in editionIdentifiers(
                        strings,
                        edition,
                      ))
                        Text(identifier),
                      if (id == _current)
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
            onPressed: !changed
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
