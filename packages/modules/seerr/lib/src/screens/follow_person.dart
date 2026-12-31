import 'dart:async';

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../adapters/extras.dart';
import '../l10n/generated/seerr_localizations.dart';
import 'seerr_source.dart';

const followButtonHeight = 48.0;

class FollowPerson extends StatefulWidget {
  const FollowPerson({required this.source, required this.detail, super.key});

  final SeerrSource source;

  final PersonDetail detail;

  @override
  State<FollowPerson> createState() => _FollowPersonState();
}

class _FollowPersonState extends State<FollowPerson> {
  List<FollowedPerson>? _followed;

  StreamSubscription<List<FollowedPerson>>? _changes;

  String? _line;

  var _failed = false;

  var _unread = false;

  @override
  void initState() {
    super.initState();
    final scope = widget.source.followed;
    if (scope == null) return;
    unawaited(_read(scope));
    _changes = scope.changes().listen((followed) {
      if (mounted) setState(() => _followed = followed);
    });
  }

  Future<void> _read(FollowedPeopleScope scope) async {
    try {
      final followed = await scope.read();
      if (mounted) setState(() => _followed = followed);
    } on Object {
      if (mounted) setState(() => _unread = true);
    }
  }

  @override
  void dispose() {
    unawaited(_changes?.cancel());
    super.dispose();
  }

  Future<void> _toggle(FollowedPeopleScope scope, bool following) async {
    final strings = SeerrLocalizations.of(context);
    final detail = widget.detail;
    try {
      if (following) {
        _followed = await scope.remove(detail.id);
        _line = strings.followDoneUnfollowed(detail.name);
      } else {
        _followed = await scope.add(
          FollowedPerson(
            id: detail.id,
            name: detail.name,
            photo: FollowedPerson.photoOf(detail.portrait),
          ),
        );
        _line = strings.followDoneFollowed(detail.name);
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
    final scope = widget.source.followed;
    final read = _followed;
    if (scope == null) return const SizedBox.shrink();
    if (read == null) {
      if (!_unread) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Semantics(
          container: true,
          liveRegion: true,
          child: Text(
            SeerrLocalizations.of(context).followNotRead,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }
    final detail = widget.detail;
    final following = isFollowed(read, detail.id);
    final strings = SeerrLocalizations.of(context);
    final theme = Theme.of(context);
    final line = _failed ? strings.followNotWritten : _line;
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(48, followButtonHeight)),
      tapTargetSize: MaterialTapTargetSize.padded,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            container: true,
            label: following
                ? strings.followingSpoken(detail.name)
                : strings.followSpoken(detail.name),
            button: true,
            excludeSemantics: true,
            onTap: () => unawaited(_toggle(scope, following)),
            child: following
                ? FilledButton.icon(
                    style: style,
                    onPressed: () => unawaited(_toggle(scope, following)),
                    icon: const Icon(Icons.check),
                    label: Text(strings.followingState),
                  )
                : OutlinedButton.icon(
                    style: style,
                    onPressed: () => unawaited(_toggle(scope, following)),
                    icon: const Icon(Icons.person_add_alt),
                    label: Text(strings.followAction),
                  ),
          ),
          const SizedBox(height: 4),
          Semantics(
            container: true,
            child: Text(strings.followNote, style: theme.textTheme.bodySmall),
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
