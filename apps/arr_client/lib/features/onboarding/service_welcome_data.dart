library;

import 'package:core/core.dart';

import '../../src/l10n/generated/app_localizations.dart';

const welcomePosterLimit = 12;

sealed class WelcomeRead {
  const WelcomeRead();
}

final class WelcomeNoLibrary extends WelcomeRead {
  const WelcomeNoLibrary();
}

final class WelcomeReading extends WelcomeRead {
  const WelcomeReading();
}

final class WelcomeFailed extends WelcomeRead {
  const WelcomeFailed(this.failure);

  final ServiceFailure failure;
}

final class WelcomeLibrary extends WelcomeRead {
  const WelcomeLibrary({
    required this.kind,
    required this.count,
    required this.onTheWay,
    required this.posters,
  });

  final MediaKind kind;

  final int count;

  final int onTheWay;

  final List<LibraryItem> posters;
}

WelcomeRead welcomeRead({
  required bool scoped,
  required MediaKind? kind,
  required bool found,
  bool isLoading = false,
  ServiceFailure? failure,
  List<LibraryItem>? items,
}) {
  if (!scoped) return const WelcomeReading();
  if (kind == null) return const WelcomeNoLibrary();
  if (!found || isLoading) return const WelcomeReading();
  if (failure != null) return WelcomeFailed(failure);
  if (items == null) return const WelcomeReading();
  return WelcomeLibrary(
    kind: kind,
    count: items.length,
    onTheWay: items.where((item) => item.state == ItemState.downloading).length,
    posters: welcomePosters(items),
  );
}

List<LibraryItem> welcomePosters(List<LibraryItem> items) {
  final ordered = [...items]
    ..sort(
      (a, b) => a.sortTitle.toLowerCase().compareTo(b.sortTitle.toLowerCase()),
    );
  final withArt = [
    for (final item in ordered)
      if (item.images.isNotEmpty) item,
  ];
  final without = [
    for (final item in ordered)
      if (item.images.isEmpty) item,
  ];
  return [...withArt, ...without].take(welcomePosterLimit).toList();
}

bool welcomeSquare(MediaKind kind) =>
    kind == MediaKind.artist || kind == MediaKind.album;

String welcomeHeld(AppLocalizations strings, MediaKind kind, int count) =>
    switch (kind) {
      MediaKind.series => strings.serviceWelcomeSeries(count),
      MediaKind.movie => strings.serviceWelcomeMovies(count),
      MediaKind.artist => strings.serviceWelcomeArtists(count),
      MediaKind.author => strings.serviceWelcomeAuthors(count),
      MediaKind.book => strings.serviceWelcomeBooks(count),
      _ => strings.serviceWelcomeItems(count),
    };

String welcomeCounts(AppLocalizations strings, WelcomeLibrary library) {
  final held = welcomeHeld(strings, library.kind, library.count);
  return library.onTheWay > 0
      ? strings.serviceWelcomeCounts(
          held,
          strings.serviceWelcomeOnTheWay(library.onTheWay),
        )
      : held;
}
