import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'library_view_body.dart';

final booksSectionProvider = NotifierProvider<BooksSection, MediaKind>(
  BooksSection.new,
);

class BooksSection extends Notifier<MediaKind> {
  String? _profile;

  var _chosen = false;

  @override
  MediaKind build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    if (profile != _profile) _chosen = false;
    _profile = profile;
    if (profile != null && !_chosen) unawaited(_load(profile));
    return stateOrNull ?? MediaKind.author;
  }

  Future<void> _load(String profile) async {
    MediaKind saved;
    try {
      saved = await ref
          .read(appServicesProvider)
          .preferences
          .booksSection(profile);
    } catch (error) {
      _warn('The books section could not be read', error);
      return;
    }
    if (!ref.mounted || _profile != profile || _chosen) return;
    state = saved;
  }

  void follow(MediaKind kind) {
    if (kind != MediaKind.author && kind != MediaKind.book) return;
    _chosen = true;
    state = kind;
  }

  Future<void> choose(MediaKind kind) async {
    follow(kind);
    final profile = _profile;
    if (profile == null) return;
    try {
      await ref
          .read(appServicesProvider)
          .preferences
          .saveBooksSection(profile, kind);
    } catch (error) {
      _warn('The books section could not be saved', error);
    }
  }

  void _warn(String message, Object error) => ref
      .read(appServicesProvider)
      .log
      .log(LogLevel.warning, '$message (${error.runtimeType})');
}

class BooksLibrary extends ConsumerWidget {
  const BooksLibrary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(scopeProvider);
    final shelved =
        scope != null &&
        scope
            .providers(CapabilityKind.library)
            .any((entry) => entry.$2 is LibraryShelves);
    if (!shelved) return const LibraryViewBody(kind: MediaKind.author);
    final strings = AppLocalizations.of(context);
    final kind = ref.watch(booksSectionProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Padding(
            padding: EdgeInsets.symmetric(
              horizontal: screenMargin(constraints.maxWidth),
            ),
            child: Semantics(
              container: true,
              label: strings.booksSectionLabel,
              child: Wrap(
                spacing: 8,
                children: [
                  for (final (section, label, icon) in [
                    (
                      MediaKind.author,
                      strings.booksSectionAuthors,
                      Icons.person_outline,
                    ),
                    (
                      MediaKind.book,
                      strings.booksSectionBooks,
                      Icons.auto_stories_outlined,
                    ),
                  ])
                    WrappingChip.choice(
                      avatar: ExcludeSemantics(child: Icon(icon)),
                      label: label,
                      selected: kind == section,
                      onSelected: (_) => unawaited(
                        ref.read(booksSectionProvider.notifier).choose(section),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: LibraryViewBody(key: ValueKey(kind), kind: kind),
        ),
      ],
    );
  }
}
