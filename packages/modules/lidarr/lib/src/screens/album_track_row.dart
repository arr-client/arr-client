library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import 'labels.dart';
import 'track_file_card.dart';

class AlbumTrackRow extends StatefulWidget {
  const AlbumTrackRow({
    required this.track,
    required this.onChangeQuality,
    required this.onDelete,
    super.key,
  });

  final Track track;

  final void Function(Track track, MediaFile file)? onChangeQuality;

  final void Function(Track track, MediaFile file)? onDelete;

  @override
  State<AlbumTrackRow> createState() => _AlbumTrackRowState();
}

class _AlbumTrackRowState extends State<AlbumTrackRow>
    with AutomaticKeepAliveClientMixin {
  var _open = false;

  @override
  bool get wantKeepAlive => _open;

  void _toggle() {
    setState(() => _open = !_open);
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final strings = LidarrLocalizations.of(context);
    final ui = UiLocalizations.of(context);
    final theme = Theme.of(context);
    final track = widget.track;
    final file = track.file;
    final state = track.state;
    final word = state.stateLabel(ui);
    final duration = track.duration;
    final length = duration == null ? null : trackLength(strings, duration);
    final title = numberedTrack(strings, track);
    final label = length == null
        ? strings.albumTrackLabelNoLength(title, word)
        : strings.albumTrackLabel(title, length, word);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(child: Text(title, style: theme.textTheme.bodyLarge)),
            if (length != null) ...[
              const SizedBox(width: 12),
              Text(
                length,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(width: 12),
            Icon(state.stateIcon, size: 24, color: state.tone(context).accent),
            if (file != null) ...[
              const SizedBox(width: 4),
              Icon(
                _open ? Icons.expand_less : Icons.expand_more,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ),
    );
    final change = widget.onChangeQuality;
    final delete = widget.onDelete;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          excludeSemantics: true,
          label: label,
          button: file != null,
          expanded: file == null ? null : _open,
          hint: file == null ? null : strings.albumTrackFileHint,
          onTap: file == null ? null : _toggle,
          child: file == null ? row : InkWell(onTap: _toggle, child: row),
        ),
        if (_open && file != null)
          TrackFileCard(
            track: track,
            file: file,
            onChangeQuality: change == null ? null : () => change(track, file),
            onDelete: delete == null ? null : () => delete(track, file),
          ),
      ],
    );
  }
}
