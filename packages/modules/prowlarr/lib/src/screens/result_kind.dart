library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/prowlarr_localizations.dart';

enum ResultKind { movies, tv, audio, books, other }

const _customCategoryFrom = 100000;

ResultKind? kindOf(Release release) {
  final categories = release.rawJson['categories'];
  if (categories is! List<Object?>) return null;
  var seen = false;
  for (final category in categories) {
    if (category case {'id': final int id}) {
      seen = true;
      final kind = _kindOfId(id);
      if (kind != null) return kind;
    }
  }
  return seen ? ResultKind.other : null;
}

ResultKind? _kindOfId(int id) {
  if (id >= _customCategoryFrom || id < 1000) return null;
  return switch (id ~/ 1000) {
    2 => ResultKind.movies,
    3 => ResultKind.audio,
    5 => ResultKind.tv,
    7 => ResultKind.books,
    1 || 4 || 6 || 8 => ResultKind.other,
    _ => null,
  };
}

Map<ResultKind, int> kindCounts(List<Release> releases) {
  final counts = <ResultKind, int>{};
  for (final release in releases) {
    if (kindOf(release) case final kind?) {
      counts[kind] = (counts[kind] ?? 0) + 1;
    }
  }
  return counts;
}

extension ResultKindLook on ResultKind {
  String word(ProwlarrLocalizations strings) => switch (this) {
    ResultKind.movies => strings.resultKindMovies,
    ResultKind.tv => strings.resultKindTv,
    ResultKind.audio => strings.resultKindAudio,
    ResultKind.books => strings.resultKindBooks,
    ResultKind.other => strings.resultKindOther,
  };

  IconData get icon => switch (this) {
    ResultKind.movies => Icons.movie_outlined,
    ResultKind.tv => Icons.tv,
    ResultKind.audio => Icons.music_note,
    ResultKind.books => Icons.menu_book_outlined,
    ResultKind.other => Icons.category_outlined,
  };
}

class ResultKindTile extends StatelessWidget {
  const ResultKindTile(this.kind, {super.key});

  final ResultKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                kind.icon,
                size: MediaQuery.textScalerOf(context).scale(16),
                color: colors.onSurface,
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                kind.word(ProwlarrLocalizations.of(context)),
                style: TextStyle(color: colors.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
