import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/seerr_localizations.dart';
import 'seerr_source.dart';

const saveForLaterHeight = 48.0;

class SaveForLater extends StatefulWidget {
  const SaveForLater({required this.source, required this.title, super.key});

  final SeerrSource source;

  final DiscoveryTitle title;

  @override
  State<SaveForLater> createState() => _SaveForLaterState();
}

class _SaveForLaterState extends State<SaveForLater> {
  List<SavedTitle>? _saved;

  StreamSubscription<List<SavedTitle>>? _changes;

  String? _line;

  var _failed = false;

  @override
  void initState() {
    super.initState();
    final scope = widget.source.saved;
    if (scope == null) return;
    unawaited(_read(scope));
    _changes = scope.changes().listen((saved) {
      if (mounted) setState(() => _saved = saved);
    });
  }

  Future<void> _read(SavedTitlesScope scope) async {
    try {
      final saved = await scope.read();
      if (mounted) setState(() => _saved = saved);
    } on Object {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_changes?.cancel());
    super.dispose();
  }

  Future<void> _toggle(SavedTitlesScope scope, bool saved) async {
    final strings = SeerrLocalizations.of(context);
    final title = widget.title;
    try {
      if (saved) {
        _saved = await scope.remove(title.mediaType, title.tmdbId);
        _line = strings.savedDoneRemoved(title.title);
      } else {
        _saved = await scope.add(
          SavedTitle(
            serviceId: widget.source.instanceId,
            mediaType: title.mediaType,
            tmdbId: title.tmdbId,
            title: title.title,
            year: title.year,
            poster: SavedTitle.posterOf(title.poster),
          ),
        );
        _line = strings.savedDoneSaved(title.title);
      }
      _failed = false;
    } on Object {
      _failed = true;
      _line = null;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.source.saved;
    final read = _saved;
    final title = widget.title;
    if (scope == null || read == null) return const SizedBox.shrink();
    final saved = isSaved(read, title.mediaType, title.tmdbId);
    if (!saved && title.availability == Availability.available) {
      return const SizedBox.shrink();
    }
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final line = _failed ? strings.savedNotWritten : _line;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label: saved
                ? strings.savedRemoveSpoken(title.title)
                : strings.savedSaveSpoken(title.title),
            button: true,
            excludeSemantics: true,
            onTap: () => unawaited(_toggle(scope, saved)),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, saveForLaterHeight),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () => unawaited(_toggle(scope, saved)),
              icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
              label: Text(saved ? strings.savedRemove : strings.savedSave),
            ),
          ),
          const SizedBox(height: 4),
          Semantics(
            container: true,
            child: Text(strings.savedNote, style: theme.textTheme.bodySmall),
          ),
          if (line != null)
            Semantics(
              container: true,
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(line, style: theme.textTheme.bodyMedium),
              ),
            ),
        ],
      ),
    );
  }
}
