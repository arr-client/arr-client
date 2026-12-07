import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import '../models/file_change.dart';
import 'movie_detail_controller.dart';

const _keep = -1;

final movieFileChoicesProvider = FutureProvider.autoDispose
    .family<Result<FileChoices, ServiceFailure>, MovieDetailSource>(
      (ref, source) => source.files.choices(),
    );

class MovieFileEditPage extends ConsumerStatefulWidget {
  const MovieFileEditPage({required this.source, super.key});

  final MovieDetailSource source;

  @override
  ConsumerState<MovieFileEditPage> createState() => _MovieFileEditPageState();
}

class _MovieFileEditPageState extends ConsumerState<MovieFileEditPage> {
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
    final strings = RadarrLocalizations.of(context);
    final uiStrings = UiLocalizations.of(context);
    final read = ref.watch(movieFileChoicesProvider(widget.source));
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.movieFileChangeTitle),
        scrolledUnderElevation: 0,
      ),
      body: switch (read.value) {
        null => Center(
          child: CircularProgressIndicator(semanticsLabel: uiStrings.loading),
        ),
        Err(:final error) => StateMessage(
          icon: Icons.error_outline,
          message:
              '${strings.movieFileChoicesNotLoaded}\n'
              '${failureMessage(context, error)}',
          announce: true,
          action: FilledButton(
            onPressed: () =>
                ref.invalidate(movieFileChoicesProvider(widget.source)),
            child: Text(uiStrings.retry),
          ),
        ),
        Ok(:final value) => _form(context, strings, value),
      },
    );
  }

  Widget _form(
    BuildContext context,
    RadarrLocalizations strings,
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
            labelText: strings.movieFileQuality,
            border: const OutlineInputBorder(),
          ),
          items: [
            DropdownMenuItem(
              value: _keep,
              child: Text(strings.movieFileKeepQuality),
            ),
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
            labelText: strings.movieFileReleaseGroup,
            helperText: strings.movieFileReleaseGroupHint,
            helperMaxLines: 3,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.movieFileChangeLanguages),
          value: _changeLanguages,
          onChanged: (on) => setState(() => _changeLanguages = on),
        ),
        if (_changeLanguages) ...[
          if (_languageIds.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 20,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        strings.movieFileNoLanguageChosen,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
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
          child: Text(strings.movieFileReviewChanges),
        ),
      ],
    );
  }
}
