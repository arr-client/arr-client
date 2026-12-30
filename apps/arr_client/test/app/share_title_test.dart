import 'dart:io';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/app/navigation/shared_link.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import 'support.dart';

ShareTitle _discovery(DiscoveryMediaType type, int tmdb) =>
    ShareTitle.ofDiscovery(
      DiscoveryTitle(
        tmdbId: tmdb,
        mediaType: type,
        title: 'The Matrix',
        availability: Availability.unknown,
        availability4k: Availability.unknown,
        year: 1999,
      ),
    );

ShareTitle _series({int? tmdb, int? tvdb}) => ShareTitle.ofSeries(
  Series(
    ref: const ItemRef(instanceId: 'i', kind: MediaKind.series, remoteId: 1),
    title: 'Breaking Bad',
    sortTitle: 'breaking bad',
    monitored: true,
    state: ItemState.missing,
    year: 2008,
    ids: SeriesIds(tmdb: tmdb, tvdb: tvdb),
  ),
);

Future<String> _text(WidgetTester tester, ShareTitle shared) async {
  late String text;
  await tester.pumpWidget(
    Localizations(
      locale: const Locale('en'),
      delegates: uiLocalizationsDelegates,
      child: Builder(
        builder: (context) {
          text = shared.text(UiLocalizations.of(context));
          return const SizedBox();
        },
      ),
    ),
  );
  return text;
}

void main() {
  test(
    'the Dart channel and method are the ones the Android activity serves',
    () {
      final kotlin = File(
        'android/app/src/main/kotlin/io/github/arrclient/app/MainActivity.kt',
      ).readAsStringSync();

      expect(kotlin, contains('"${SystemTextSharer.channel.name}"'));
      expect(kotlin, contains('"shareText"'));
    },
  );

  testWidgets('the app hands its own sharer to every title page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await TestApp.start(tester);
    await app.pump(tester);

    final context = tester.element(find.byType(Scaffold).first);

    expect(TextSharerScope.of(context), same(app.sharer));
    await app.stop(tester);
  });

  testWidgets('a shared film or show opens Search on its TMDB id', (
    tester,
  ) async {
    expect(
      sharedLocation(
        await _text(tester, _discovery(DiscoveryMediaType.movie, 603)),
      ),
      searchTermLocation('tmdb:603', kind: MediaKind.movie),
    );
    expect(
      sharedLocation(
        await _text(tester, _discovery(DiscoveryMediaType.series, 1396)),
      ),
      searchTermLocation('tmdb:1396', kind: MediaKind.series),
    );
    expect(
      sharedLocation(await _text(tester, _series(tmdb: 1396))),
      searchTermLocation('tmdb:1396', kind: MediaKind.series),
    );
    expect(
      sharedLocation(await _text(tester, _series(tvdb: 81189))),
      searchTermLocation('tvdb:81189', kind: MediaKind.series),
    );
  });

  testWidgets('a share without a link opens Search on the name', (
    tester,
  ) async {
    expect(
      sharedLocation(
        await _text(
          tester,
          const ShareTitle(
            title: 'The Matrix',
            kind: ShareKind.film,
            year: 1999,
          ),
        ),
      ),
      searchTermLocation('The Matrix (1999)'),
    );
  });

  testWidgets('a shared album or book is read as its words, without the link', (
    tester,
  ) async {
    expect(
      sharedLocation(
        await _text(
          tester,
          ShareTitle(
            title: 'Mezzanine',
            kind: ShareKind.album,
            year: 1998,
            link: Uri.https(
              'musicbrainz.org',
              '/release-group/1e2e5a30-ca7a-3a9b-a1bf-9a1ae1c1a1a1',
            ),
          ),
        ),
      ),
      searchTermLocation('Mezzanine (1998) - an album'),
    );
  });

  testWidgets('the longest share is within what a received share reads', (
    tester,
  ) async {
    final longest = ShareTitle.ofDiscovery(
      DiscoveryTitle(
        tmdbId: 999999999,
        mediaType: DiscoveryMediaType.movie,
        title: 'x' * 1000,
        availability: Availability.unknown,
        availability4k: Availability.unknown,
        year: 1999,
      ),
    );
    final text = await _text(tester, longest);

    expect(text.length, lessThan(sharedTextLimit));
    expect(shareTitleLimit, sharedTermLimit);
    expect(
      sharedLocation(text),
      searchTermLocation('tmdb:999999999', kind: MediaKind.movie),
    );
  });
}
