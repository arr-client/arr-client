import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/sonarr_localizations.dart';
import '../models/series_file.dart';
import 'files_controller.dart';
import 'sonarr_sources.dart';

const _keep = -1;

class FileEditPage extends ConsumerStatefulWidget {
  const FileEditPage({required this.sources, required this.count, super.key});

  final SonarrSources sources;

  final int count;

  @override
  ConsumerState<FileEditPage> createState() => _FileEditPageState();
}

class _FileEditPageState extends ConsumerState<FileEditPage> {
  final _group = TextEditingController();
  var _qualityId = _keep;
  var _changeLanguages = false;
  final _languageIds = <int>{};

  @override
  void dispose() {
    _group.dispose();
    super.dispose();
  }

  FileChange _change(FileChoices choices) {
    final group = _group.text.trim();
    return FileChange(
      quality: _qualityId == _keep
          ? null
          : choices.qualities.firstWhere(
              (choice) => choice.quality.id == _qualityId,
            ),
      languages: _changeLanguages
          ? [
              for (final language in choices.languages)
                if (_languageIds.contains(language.id)) language,
            ]
          : null,
      releaseGroup: group.isEmpty ? null : group,
    );
  }

  bool _ready(FileChoices choices) {
    if (_changeLanguages && _languageIds.isEmpty) return false;
    return !_change(choices).isEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final strings = SonarrLocalizations.of(context);
    final uiStrings = UiLocalizations.of(context);
    final read = ref.watch(fileChoicesProvider(widget.sources));
    final view = viewOf(read);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.changeFilesTitle(widget.count)),
        scrolledUnderElevation: 0,
      ),
      body: switch (view) {
        ViewLoading() => Center(
          child: CircularProgressIndicator(semanticsLabel: uiStrings.loading),
        ),
        ViewError(:final failure) => StateMessage(
          icon: Icons.error_outline,
          message:
              '${strings.changesNotLoaded}\n'
              '${failureMessage(context, failure)}',
          announce: true,
          action: FilledButton(
            onPressed: () =>
                ref.invalidate(fileChoicesProvider(widget.sources)),
            child: Text(uiStrings.retry),
          ),
        ),
        ViewData(:final value) => _form(context, strings, value),
      },
    );
  }

  Widget _form(
    BuildContext context,
    SonarrLocalizations strings,
    FileChoices choices,
  ) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<int>(
          initialValue: _qualityId,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: strings.quality,
            border: const OutlineInputBorder(),
          ),
          items: [
            DropdownMenuItem(value: _keep, child: Text(strings.keepQuality)),
            for (final choice in choices.qualities)
              DropdownMenuItem(
                value: choice.quality.id,
                child: Text(choice.quality.name),
              ),
          ],
          onChanged: (id) => setState(() => _qualityId = id ?? _keep),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _group,
          decoration: InputDecoration(
            labelText: strings.releaseGroup,
            helperText: strings.releaseGroupHint,
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.changeLanguages),
          value: _changeLanguages,
          onChanged: (on) => setState(() => _changeLanguages = on),
        ),
        if (_changeLanguages) ...[
          if (_languageIds.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  strings.noLanguageChosen,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ),
          for (final language in choices.languages)
            CheckboxListTile(
              key: ValueKey(language.id),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(language.name),
              value: _languageIds.contains(language.id),
              onChanged: (on) => setState(() {
                if (on ?? false) {
                  _languageIds.add(language.id);
                } else {
                  _languageIds.remove(language.id);
                }
              }),
            ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _ready(choices)
              ? () => Navigator.of(context).pop(_change(choices))
              : null,
          child: Text(strings.reviewChanges),
        ),
      ],
    );
  }
}
