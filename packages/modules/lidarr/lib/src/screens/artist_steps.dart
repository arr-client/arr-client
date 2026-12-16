library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../lidarr_routes.dart';
import 'lidarr_controllers.dart';

typedef ArtistNeighbours = ({Artist? previous, Artist? next});

const _noNeighbours = (previous: null, next: null);

ArtistNeighbours artistNeighbours(List<LibraryItem> library, ItemRef current) {
  final ordered = [...library.whereType<Artist>()]
    ..sort((a, b) {
      final byName = a.sortTitle.toLowerCase().compareTo(
        b.sortTitle.toLowerCase(),
      );
      return byName != 0 ? byName : a.ref.remoteId.compareTo(b.ref.remoteId);
    });
  final index = ordered.indexWhere((artist) => artist.ref == current);
  if (index < 0) return _noNeighbours;
  return (
    previous: index > 0 ? ordered[index - 1] : null,
    next: index < ordered.length - 1 ? ordered[index + 1] : null,
  );
}

final artistNeighboursProvider = FutureProvider.autoDispose
    .family<ArtistNeighbours, ItemKey>((ref, key) async {
      final cached = await key.$1.library.cachedList();
      return switch (cached) {
        Ok(value: Cached(:final value)) => artistNeighbours(value, key.$2),
        _ => _noNeighbours,
      };
    });

class ArtistSteps extends ConsumerWidget {
  const ArtistSteps({required this.sourcesKey, super.key});

  final ItemKey sourcesKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neighbours =
        ref.watch(artistNeighboursProvider(sourcesKey)).value ?? _noNeighbours;
    final previous = neighbours.previous;
    final next = neighbours.next;
    if (previous == null && next == null) return const SizedBox.shrink();
    final strings = LidarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (previous != null)
            _Step(
              icon: Icons.chevron_left,
              text: strings.previousArtist,
              spoken: strings.previousArtistTo(previous.title),
              target: previous.ref,
            ),
          if (next != null)
            _Step(
              icon: Icons.chevron_right,
              text: strings.nextArtist,
              spoken: strings.nextArtistTo(next.title),
              target: next.ref,
              trailing: true,
            ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.text,
    required this.spoken,
    required this.target,
    this.trailing = false,
  });

  final IconData icon;

  final String text;

  final String spoken;

  final ItemRef target;

  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(minimumSize: const Size(48, 48));
    void open() => context.pushReplacement(itemRoute(target).location);
    final label = Flexible(child: Text(text));
    return Semantics(
      container: true,
      button: true,
      label: spoken,
      excludeSemantics: true,
      onTap: open,
      child: OutlinedButton(
        style: style,
        onPressed: open,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: trailing ? [label, Icon(icon)] : [Icon(icon), label],
        ),
      ),
    );
  }
}
