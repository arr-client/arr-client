library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/readarr_localizations.dart';
import '../readarr_routes.dart';
import 'readarr_controllers.dart';

typedef AuthorNeighbours = ({Author? previous, Author? next});

const _noNeighbours = (previous: null, next: null);

AuthorNeighbours authorNeighbours(List<LibraryItem> library, ItemRef current) {
  final authors = [...library.whereType<Author>()];
  final order = List<int>.generate(authors.length, (index) => index)
    ..sort((a, b) {
      final byName = authors[a].sortTitle.toLowerCase().compareTo(
        authors[b].sortTitle.toLowerCase(),
      );
      return byName != 0 ? byName : a.compareTo(b);
    });
  final index = order.indexWhere((at) => authors[at].ref == current);
  if (index < 0) return _noNeighbours;
  return (
    previous: index > 0 ? authors[order[index - 1]] : null,
    next: index < order.length - 1 ? authors[order[index + 1]] : null,
  );
}

final authorNeighboursProvider = FutureProvider.autoDispose
    .family<AuthorNeighbours, ItemKey>((ref, key) async {
      final cached = await key.$1.library.cachedList();
      return switch (cached) {
        Ok(value: Cached(:final value)) => authorNeighbours(value, key.$2),
        _ => _noNeighbours,
      };
    });

class AuthorSteps extends ConsumerWidget {
  const AuthorSteps({required this.sourcesKey, super.key});

  final ItemKey sourcesKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final neighbours =
        ref.watch(authorNeighboursProvider(sourcesKey)).value ?? _noNeighbours;
    final previous = neighbours.previous;
    final next = neighbours.next;
    if (previous == null && next == null) return const SizedBox.shrink();
    final strings = ReadarrLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (previous != null)
            _Step(
              icon: Icons.chevron_left,
              text: strings.previousAuthor,
              spoken: strings.previousAuthorTo(previous.title),
              target: previous.ref,
            ),
          if (next != null)
            _Step(
              icon: Icons.chevron_right,
              text: strings.nextAuthor,
              spoken: strings.nextAuthorTo(next.title),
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
