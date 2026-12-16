library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/radarr_localizations.dart';
import 'movie_detail_controller.dart';

typedef MovieNeighbours = ({Movie? previous, Movie? next});

const _noNeighbours = (previous: null, next: null);

MovieNeighbours movieNeighbours(List<LibraryItem> library, ItemRef current) {
  final movies = [...library.whereType<Movie>()];
  final order = List<int>.generate(movies.length, (index) => index)
    ..sort((a, b) {
      final byTitle = movies[a].sortTitle.toLowerCase().compareTo(
        movies[b].sortTitle.toLowerCase(),
      );
      return byTitle != 0 ? byTitle : a.compareTo(b);
    });
  final index = order.indexWhere((at) => movies[at].ref == current);
  if (index < 0) return _noNeighbours;
  return (
    previous: index > 0 ? movies[order[index - 1]] : null,
    next: index < order.length - 1 ? movies[order[index + 1]] : null,
  );
}

final movieNeighboursProvider = FutureProvider.autoDispose
    .family<MovieNeighbours, MovieDetailSource>((ref, source) async {
      final cached = await source.library.cachedList();
      return switch (cached) {
        Ok(value: Cached(:final value)) => movieNeighbours(value, source.item),
        _ => _noNeighbours,
      };
    });

class MovieSteps extends ConsumerWidget {
  const MovieSteps({required this.source, super.key});

  final MovieDetailSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neighbours =
        ref.watch(movieNeighboursProvider(source)).value ?? _noNeighbours;
    final previous = neighbours.previous;
    final next = neighbours.next;
    if (previous == null && next == null) return const SizedBox.shrink();
    final strings = RadarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (previous != null)
            _Step(
              icon: Icons.chevron_left,
              text: strings.previousMovie,
              spoken: strings.previousMovieTo(previous.title),
              location: source.library.detailRoute(previous.ref).location,
            ),
          if (next != null)
            _Step(
              icon: Icons.chevron_right,
              text: strings.nextMovie,
              spoken: strings.nextMovieTo(next.title),
              location: source.library.detailRoute(next.ref).location,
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
    required this.location,
    this.trailing = false,
  });

  final IconData icon;

  final String text;

  final String spoken;

  final String location;

  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(minimumSize: const Size(48, 48));
    void open() => context.pushReplacement(location);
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
