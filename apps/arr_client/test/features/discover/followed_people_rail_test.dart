library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:arr_client/features/discover/followed_people_rail.dart'
    show followedExtraLines;
import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../../text_fits.dart';
import '../home/support.dart' show ArtworkSpy;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 24, 12);

const _poster = 'https://images.invalid/followed.jpg';

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

int _realImages(WidgetTester tester) {
  var found = 0;
  for (final image in tester.widgetList<Image>(
    find.byType(Image, skipOffstage: false),
  )) {
    var provider = image.image;
    while (provider is ResizeImage) {
      provider = provider.imageProvider;
    }
    if (provider is! AssetImage && provider is! MemoryImage) found++;
  }
  return found;
}

void _expectWhole(Finder text) {
  expectTextFits(text);
  for (final element in text.evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: '"${paragraph.text.toPlainText()}" is cut off by a line limit',
    );
  }
}

DiscoveryTitle _film(
  int id,
  String name,
  DateTime? date, {
  Availability availability = Availability.unknown,
  String? poster,
  DiscoveryMediaType type = DiscoveryMediaType.movie,
}) => entry(
  id,
  name,
  type: type,
  year: date?.year,
  releaseDate: date,
  availability: availability,
  poster: poster,
);

final _soon = _film(11, 'Soon Film', DateTime(2027, 3, 12));

final _later = _film(
  12,
  'Later Show',
  DateTime(2027, 9),
  type: DiscoveryMediaType.series,
);

final _newest = _film(13, 'Newest Film', DateTime(2026, 6));

final _older = _film(14, 'Older Film', DateTime(2020));

final _undated = _film(15, 'Undated Film', null);

final _owned = _film(
  16,
  'Owned Film',
  DateTime(2026, 3),
  availability: Availability.available,
);

void _seed(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    entry(4, 'Plain Film', poster: 'plain'),
  ]);
}

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 1400),
  List<(int, String)> followed = const [],
  Map<int, List<DiscoveryTitle>> credits = const {},
  Set<int> failing = const {},
  Set<int> throwing = const {},
  List<HiddenTitle> hidden = const [],
  DateTime? now,
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  bool rtl = false,
  String? photo,
  List<Override> overrides = const [],
}) async {
  final home = await TabHarness.start(
    tester,
    size: size,
    seed: (seerr) {
      _seed(seerr);
      seerr.credits.addAll(credits);
      seerr.creditFailing.addAll(failing);
      seerr.creditThrowing.addAll(throwing);
    },
  );
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final profile = await home.app.activeProfile;
  await home.app.services.preferences.saveFollowedPeople(profile, [
    for (final (id, name) in followed)
      FollowedPerson(id: id, name: name, photo: photo),
  ]);
  if (hidden.isNotEmpty) {
    await home.app.services.preferences.saveHiddenTitles(profile, hidden);
  }
  await home.pump(
    tester,
    overrides: overrides,
    now: now ?? _noon,
    textScale: textScale,
    trueBlack: trueBlack,
    rtl: rtl,
  );
  return home;
}

Finder _holder(String title) => find
    .ancestor(
      of: find.text(title, skipOffstage: false),
      matching: find.byType(InkWell, skipOffstage: false),
    )
    .first;

Finder _railCards() => find.descendant(
  of: find.ancestor(
    of: find.text('From people you follow', skipOffstage: false),
    matching: find.byType(PosterRail, skipOffstage: false),
  ),
  matching: find.byType(PosterCard, skipOffstage: false),
);

Finder _inRail(String title) => find
    .descendant(
      of: _railCards(),
      matching: find.text(title, skipOffstage: false),
    )
    .first;

Finder _cardOf(String title) => find
    .ancestor(
      of: _inRail(title),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

List<String> _order(WidgetTester tester) => [
  for (final card in tester.widgetList<PosterCard>(_railCards())) card.title,
];

Future<void> _longPress(WidgetTester tester, Finder card) async {
  await tester.ensureVisible(card);
  await tester.pump();
  await tester.longPress(card);
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _toRail(WidgetTester tester) async {
  await tester.dragUntilVisible(
    find.text('From people you follow'),
    find
        .descendant(
          of: find.byType(DiscoverBrowse),
          matching: find.byType(Scrollable),
        )
        .first,
    const Offset(0, -200),
  );
  await tester.pump();
}

void main() {
  group('From people you follow', () {
    testWidgets('is left out when nobody is followed, with no empty box', (
      tester,
    ) async {
      final home = await _open(
        tester,
        credits: {
          1: [_soon],
        },
      );

      expect(find.text('From people you follow'), findsNothing);
      expect(find.textContaining('follow'), findsNothing);
      expect(home.seerr.creditAsks, isEmpty);
      expect(find.text('Trending'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('is left out when the people have no dated credit', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_undated],
        },
      );

      expect(home.seerr.creditAsks, [1]);
      expect(find.text('From people you follow'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('puts what is coming first, soonest first, then the newest', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_older, _later, _newest, _undated, _soon],
        },
      );

      expect(find.text('From people you follow'), findsOneWidget);
      expect(
        find.text(
          'Newest and upcoming titles. The list is kept on this device only.',
        ),
        findsOneWidget,
      );
      expect(_order(tester), [
        'Soon Film',
        'Later Show',
        'Newest Film',
        'Older Film',
      ]);
      expect(
        tester.getTopLeft(find.text('From people you follow')).dy,
        greaterThan(tester.getTopLeft(find.text('Trending').first).dy),
      );
      await home.stop(tester);
    });

    testWidgets('names the release day of what is coming and the year of '
        'what is out', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon, _newest],
        },
      );

      expect(
        find.descendant(
          of: _cardOf('Soon Film'),
          matching: find.textContaining('Movie · '),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _cardOf('Soon Film'),
          matching: find.text('Movie · 12 Mar 2027'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _cardOf('Newest Film'),
          matching: find.text('Movie · 2026'),
        ),
        findsOneWidget,
      );
      await home.stop(tester);
    });

    testWidgets(
      'marks what the library already holds with a word and an icon',
      (tester) async {
        final home = await _open(
          tester,
          followed: [(1, 'Ana Lee')],
          credits: {
            1: [_owned, _newest],
          },
        );

        final chip = tester.widget<PosterCard>(_cardOf('Owned Film')).chip;
        expect(chip?.label, 'Available');
        expect(chip?.icon, Icons.check_circle);
        expect(tester.widget<PosterCard>(_cardOf('Newest Film')).chip, isNull);
        await home.stop(tester);
      },
    );

    testWidgets('shows a title two followed people share once, and says so', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
        credits: {
          1: [_soon, _newest],
          2: [_soon, _older],
        },
      );

      expect(_order(tester), ['Soon Film', 'Newest Film', 'Older Film']);
      expect(
        find.descendant(
          of: _cardOf('Soon Film'),
          matching: find.textContaining('With 2 people you follow'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _cardOf('Newest Film'),
          matching: find.textContaining('With'),
        ),
        findsNothing,
      );
      await home.stop(tester);
    });

    testWidgets('counts one person once when their credit is listed twice', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon, _soon],
        },
      );

      expect(_order(tester), ['Soon Film']);
      expect(find.textContaining('With'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('keeps a film and a show with the same id apart', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
        credits: {
          1: [_film(30, 'Same Id Film', DateTime(2026, 5))],
          2: [
            _film(
              30,
              'Same Id Show',
              DateTime(2026, 4),
              type: DiscoveryMediaType.series,
            ),
          ],
        },
      );

      expect(_order(tester), ['Same Id Film', 'Same Id Show']);
      expect(find.textContaining('With'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('keeps the others when one person cannot be read', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen'), (3, 'Cy Dunn')],
        credits: {
          1: [_soon],
          3: [_newest],
        },
        failing: {2},
      );

      expect(home.seerr.creditAsks.toSet(), {1, 2, 3});
      expect(_order(tester), ['Soon Film', 'Newest Film']);
      expect(find.text('From people you follow'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('is left out when every person cannot be read', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
        credits: {
          1: [_soon],
        },
        failing: {1, 2},
      );

      expect(find.text('From people you follow'), findsNothing);
      expect(tester.takeException(), isNull);
      await home.stop(tester);
    });

    testWidgets('reads the credits of twelve people at most', (tester) async {
      final home = await _open(
        tester,
        followed: [for (var n = 1; n <= 15; n++) (n, 'Person $n')],
        credits: {
          for (var n = 1; n <= 15; n++)
            n: [_film(100 + n, 'Film $n', DateTime(2026, 1, n))],
        },
      );

      expect(home.seerr.creditAsks.toSet(), {for (var n = 1; n <= 12; n++) n});
      final profile = await home.app.activeProfile;
      expect(
        await home.app.services.preferences.followedPeople(profile),
        hasLength(15),
      );
      await home.stop(tester);
    });

    testWidgets('holds twenty posters at most', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
        credits: {
          1: [
            for (var n = 1; n <= 15; n++)
              _film(100 + n, 'Film $n', DateTime(2026, 1, n)),
          ],
          2: [
            for (var n = 1; n <= 15; n++)
              _film(200 + n, 'Other $n', DateTime(2025, 1, n)),
          ],
        },
      );

      final card = tester.widget<PosterRail>(
        find.ancestor(
          of: find.text('From people you follow'),
          matching: find.byType(PosterRail),
        ),
      );
      expect(card.itemCount, 20);
      await home.stop(tester);
    });

    testWidgets('is the list of the profile in use', (tester) async {
      final home = await TabHarness.start(
        tester,
        seed: (seerr) {
          _seed(seerr);
          seerr.credits[1] = [_soon];
        },
      );
      final other = await home.app.addProfile('Other');
      await home.app.services.preferences.saveFollowedPeople(other, [
        const FollowedPerson(id: 1, name: 'Ana Lee'),
      ]);
      await home.pump(tester, now: _noon);

      expect(find.text('From people you follow'), findsNothing);
      expect(home.seerr.creditAsks, isEmpty);
      await home.stop(tester);
    });

    testWidgets('shows a person followed from another screen at once', (
      tester,
    ) async {
      final home = await _open(
        tester,
        credits: {
          1: [_soon],
        },
      );
      expect(find.text('From people you follow'), findsNothing);

      final profile = await home.app.activeProfile;
      await home.app.services.preferences
          .followedPeopleScope(profile)
          .add(const FollowedPerson(id: 1, name: 'Ana Lee'));
      await settle(tester);

      expect(find.text('From people you follow'), findsOneWidget);
      expect(_order(tester), ['Soon Film']);

      await home.app.services.preferences
          .followedPeopleScope(profile)
          .remove(1);
      await settle(tester);

      expect(find.text('From people you follow'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('opens the title page from a poster', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon],
        },
      );

      await tester.ensureVisible(_cardOf('Soon Film'));
      await tester.pump();
      await tester.tap(_cardOf('Soon Film'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('item title-11'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('opens the quick sheet on a long press', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon],
        },
      );

      await _longPress(tester, _cardOf('Soon Film'));

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Soon Film'),
        ),
        findsWidgets,
      );
      await home.stop(tester);
    });

    testWidgets('is read only once the rail is scrolled to', (tester) async {
      final home = await _open(
        tester,
        size: const Size(400, 200),
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon],
        },
      );

      expect(home.seerr.creditAsks, isEmpty);
      await _toRail(tester);
      await settle(tester);
      expect(home.seerr.creditAsks, [1]);
      await home.stop(tester);
    });
  });

  group('artwork', () {
    testWidgets('off asks for no picture at all', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [
            _film(11, 'Soon Film', DateTime(2027, 3, 12), poster: 'followed'),
            _film(13, 'Newest Film', DateTime(2026, 6), poster: 'followed'),
          ],
        },
        overrides: [spy.override],
      );

      expect(_railCards(), findsNWidgets(2));
      expect(_realImages(tester), 0);
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      await home.stop(tester);
    });

    testWidgets('on does ask for the picture, so the check above can fail', (
      tester,
    ) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [
            _film(11, 'Soon Film', DateTime(2027, 3, 12), poster: 'followed'),
          ],
        },
        overrides: [spy.override],
      );

      expect(spy.asked, contains(Uri.parse(_poster)));
      expect(_realImages(tester), greaterThan(0));
      await home.stop(tester);
    });
  });

  group('artwork in rows', () {
    testWidgets('off asks for no picture at large text either', (tester) async {
      final counter = _CountingHttp();
      final previous = HttpOverrides.current;
      HttpOverrides.global = counter;
      addTearDown(() => HttpOverrides.global = previous);
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        artwork: false,
        textScale: 2,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [
            _film(11, 'Soon Film', DateTime(2027, 3, 12), poster: 'followed'),
            _film(13, 'Newest Film', DateTime(2026, 6), poster: 'followed'),
          ],
        },
        overrides: [spy.override],
      );

      expect(_holder('Soon Film'), findsOneWidget);
      expect(_realImages(tester), 0);
      expect(spy.served, isEmpty);
      expect(counter.clients, 0);
      await home.stop(tester);
    });

    testWidgets('on does ask for the picture at large text', (tester) async {
      final spy = ArtworkSpy();
      final home = await _open(
        tester,
        textScale: 2,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [
            _film(11, 'Soon Film', DateTime(2027, 3, 12), poster: 'followed'),
          ],
        },
        overrides: [spy.override],
      );

      expect(spy.asked, contains(Uri.parse(_poster)));
      expect(_realImages(tester), greaterThan(0));
      await home.stop(tester);
    });
  });

  group('reading again', () {
    testWidgets('a pull to refresh reads the credits again', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon],
        },
      );
      expect(home.seerr.creditAsks, [1]);

      home.seerr.credits[1] = [_soon, _newest];
      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();

      expect(home.seerr.creditAsks, [1, 1]);
      expect(_order(tester), ['Soon Film', 'Newest Film']);
      await home.stop(tester);
    });
  });

  group('edges', () {
    testWidgets('the first poster starts at the page margin', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon, _newest],
        },
      );

      final margin = pageMargin(tester.element(find.byType(DiscoverBrowse)));
      expect(tester.getTopLeft(_cardOf('Soon Film')).dx, closeTo(margin, 0.5));
      expect(
        tester.getTopLeft(find.text('From people you follow')).dx,
        closeTo(margin, 0.5),
      );
      await home.stop(tester);
    });

    testWidgets('right to left starts at the right page margin', (
      tester,
    ) async {
      final home = await _open(
        tester,
        rtl: true,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon, _newest],
        },
      );

      final margin = pageMargin(tester.element(find.byType(DiscoverBrowse)));
      expect(
        tester.getTopRight(_cardOf('Soon Film')).dx,
        closeTo(400 - margin, 0.5),
      );
      expect(
        tester.getTopLeft(_cardOf('Soon Film')).dx,
        greaterThan(tester.getTopLeft(_cardOf('Newest Film')).dx),
      );
      expect(tester.takeException(), isNull);
      await home.stop(tester);
    });
  });

  group('sizes', () {
    for (final scale in [1.0, 1.2, 1.25, 1.5, 2.0, 3.0]) {
      for (final mode in ['light and dark', 'true black']) {
        testWidgets('the rail at 320 dp and ${scale * 100}% text in $mode is '
            'accessible', (tester) async {
          final semantics = tester.ensureSemantics();
          final home = await _open(
            tester,
            size: const Size(320, 640),
            textScale: scale,
            trueBlack: mode == 'true black',
            followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
            credits: {
              1: [_soon, _owned, _newest],
              2: [_soon],
            },
          );

          expect(tester.takeException(), isNull);
          await _toRail(tester);
          expect(find.text('From people you follow'), findsOneWidget);
          _expectWhole(find.text('From people you follow'));
          _expectWhole(
            find.text(
              'Newest and upcoming titles. The list is kept on this device '
              'only.',
            ),
          );
          for (final title in ['Soon Film', 'Owned Film', 'Newest Film']) {
            await tester.ensureVisible(_holder(title));
            await tester.pump();
            _expectWhole(
              find.descendant(
                of: _holder(title),
                matching: find.byType(RichText),
              ),
            );
            expect(
              tester.getSize(_holder(title)).height,
              greaterThanOrEqualTo(48),
            );
          }
          expect(
            find.descendant(
              of: _holder('Soon Film'),
              matching: find.textContaining('With 2 people you follow'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: _holder('Owned Film'),
              matching: find.textContaining('Available'),
            ),
            findsOneWidget,
          );
          await expectAccessibleThroughout(
            tester,
            bothThemes: mode != 'true black',
          );
          expectColourNotAlone(tester);
          semantics.dispose();
          await home.stop(tester);
        });
      }
    }

    testWidgets('is a list of rows from 125% text and posters below it', (
      tester,
    ) async {
      final credits = {
        1: [_soon, _newest],
      };
      final small = await _open(
        tester,
        size: const Size(320, 640),
        textScale: 1.2,
        followed: [(1, 'Ana Lee')],
        credits: credits,
      );
      expect(find.byType(PosterCard, skipOffstage: false), findsWidgets);
      await small.stop(tester);

      final large = await _open(
        tester,
        size: const Size(320, 640),
        textScale: 1.25,
        followed: [(1, 'Ana Lee')],
        credits: credits,
      );
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('From people you follow', skipOffstage: false),
            matching: find.byType(Column, skipOffstage: false),
          ),
          matching: find.byType(PosterCard, skipOffstage: false),
        ),
        findsNothing,
      );
      await large.stop(tester);
    });

    testWidgets('the rows open the title and its quick sheet', (tester) async {
      final home = await _open(
        tester,
        size: const Size(400, 1400),
        textScale: 2,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon, _newest],
        },
      );

      await _longPress(tester, _holder('Newest Film'));
      expect(find.byType(BottomSheet), findsOneWidget);
      Navigator.of(tester.element(find.byType(BottomSheet))).pop();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BottomSheet), findsNothing);

      await tester.ensureVisible(_holder('Soon Film'));
      await tester.pump();
      await tester.tap(_holder('Soon Film'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('item title-11'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('the rows hold ten at most and read as one button each', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        size: const Size(400, 4000),
        textScale: 2,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [
            for (var n = 1; n <= 15; n++)
              _film(100 + n, 'Film $n', DateTime(2026, 1, n)),
          ],
        },
      );

      expect(
        find.textContaining('Film ', skipOffstage: false),
        findsNWidgets(10),
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Film 15, Movie · 2026, 1 of 10')),
        findsOneWidget,
      );
      semantics.dispose();
      await home.stop(tester);
    });
  });

  group('a reader that throws', () {
    testWidgets('is skipped and the others stay', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
        credits: {
          1: [_soon],
          2: [_newest],
        },
        throwing: {1},
      );

      expect(home.seerr.creditAsks.toSet(), {1, 2});
      expect(_order(tester), ['Newest Film']);
      expect(tester.takeException(), isNull);
      await home.stop(tester);
    });
  });

  group('the boundary between posters and rows', () {
    Finder posterRail() => find.ancestor(
      of: find.text('From people you follow', skipOffstage: false),
      matching: find.byType(PosterRail, skipOffstage: false),
    );

    for (final (scale, posters) in [
      (1.0, true),
      (1.24, true),
      (1.25, false),
      (1.3, false),
    ]) {
      testWidgets('at ${scale * 100}% text the rail is '
          '${posters ? 'posters' : 'rows'}', (tester) async {
        final home = await _open(
          tester,
          size: const Size(400, 1400),
          textScale: scale,
          followed: [(1, 'Ana Lee')],
          credits: {
            1: [_soon, _newest],
          },
        );

        expect(find.text('From people you follow'), findsOneWidget);
        expect(posterRail(), posters ? findsOneWidget : findsNothing);
        await home.stop(tester);
      });
    }
  });

  group('row margins', () {
    for (final width in [360.0, 600.0, 1000.0, 1200.0]) {
      for (final rtl in [false, true]) {
        testWidgets(
          'at ${width.toInt()} dp ${rtl ? 'right to left' : 'left to right'} '
          'the heading and the posters keep the page margin',
          (tester) async {
            final home = await _open(
              tester,
              size: Size(width, 1400),
              textScale: 2,
              rtl: rtl,
              followed: [(1, 'Ana Lee')],
              credits: {
                1: [_soon, _newest],
              },
            );

            final browse = tester.getRect(find.byType(DiscoverBrowse));
            final margin = pageMargin(
              tester.element(find.byType(DiscoverBrowse)),
            );
            final heading = find.text('From people you follow');
            final poster = find.descendant(
              of: _holder('Soon Film'),
              matching: find.byType(ArtworkPoster),
            );
            if (rtl) {
              expect(
                tester.getTopRight(heading).dx,
                closeTo(browse.right - margin, 0.5),
              );
              expect(
                tester.getTopRight(poster).dx,
                closeTo(browse.right - margin, 0.5),
              );
            } else {
              expect(
                tester.getTopLeft(heading).dx,
                closeTo(browse.left + margin, 0.5),
              );
              expect(
                tester.getTopLeft(poster).dx,
                closeTo(browse.left + margin, 0.5),
              );
            }
            await home.stop(tester);
          },
        );
      }
    }
  });

  group('row semantics', () {
    testWidgets('a row is one button that says the state and has the quick '
        'look action', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        textScale: 2,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
        credits: {
          1: [_owned, _soon],
          2: [_soon],
        },
      );

      final owned = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Owned Film')),
      );
      expect(
        owned,
        isSemantics(
          isButton: true,
          label: 'Owned Film, Available, Movie · 2026, 2 of 2',
          hasTapAction: true,
          hasLongPressAction: true,
        ),
      );
      final actions = {
        for (final id
            in owned.getSemanticsData().customSemanticsActionIds ??
                const <int>[])
          CustomSemanticsAction.getAction(id)!.label,
      };
      expect(actions, {'Quick look'});
      final soon = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Soon Film')),
      );
      expect(
        soon.label,
        'Soon Film, Movie · 12 Mar 2027, With 2 people you follow, 1 of 2',
      );
      semantics.dispose();
      await home.stop(tester);
    });

    testWidgets('a poster says the kind, the day and who shares it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
        credits: {
          1: [_soon, _newest],
          2: [_soon],
        },
      );

      expect(
        tester.widget<PosterCard>(_cardOf('Soon Film')).spokenReason,
        'Movie · 12 Mar 2027, With 2 people you follow',
      );
      expect(
        find.bySemanticsLabel(
          RegExp('^Soon Film.*Movie · 12 Mar 2027, With 2 people you follow'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      await home.stop(tester);
    });
  });

  group('the extra lines', () {
    test('a shared poster gets nine and one that is not gets three', () {
      expect(followedExtraLines(shared: true), 9);
      expect(followedExtraLines(shared: false), 3);
    });

    for (final scale in [1.0, 1.2]) {
      testWidgets('a rail with no shared title shows the whole line at '
          '${scale * 100}% text', (tester) async {
        final home = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          followed: [(1, 'Ana Lee')],
          credits: {
            1: [_soon, _newest],
          },
        );

        await _toRail(tester);
        for (final title in ['Soon Film', 'Newest Film']) {
          _expectWhole(
            find.descendant(
              of: _cardOf(title),
              matching: find.textContaining('Movie · '),
            ),
          );
        }
        expect(
          tester.widget<PosterCard>(_cardOf('Newest Film')).extraReasonLines,
          3,
        );
        await home.stop(tester);
      });
    }
  });

  group('coming back from a title', () {
    testWidgets('reads the credits again', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon],
        },
      );
      expect(home.seerr.creditAsks, [1]);

      await tester.ensureVisible(_cardOf('Soon Film'));
      await tester.pump();
      await tester.tap(_cardOf('Soon Film'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('item title-11'), findsOneWidget);
      home.seerr.credits[1] = [_soon, _newest];

      home.router.pop();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(home.seerr.creditAsks, [1, 1]);
      expect(_order(tester), ['Soon Film', 'Newest Film']);
      await home.stop(tester);
    });

    testWidgets('reads the credits again from a row too', (tester) async {
      final home = await _open(
        tester,
        textScale: 2,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon],
        },
      );

      await tester.ensureVisible(_holder('Soon Film'));
      await tester.pump();
      await tester.tap(_holder('Soon Film'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      home.router.pop();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(home.seerr.creditAsks, [1, 1]);
      await home.stop(tester);
    });
  });

  group('Not for me', () {
    HiddenTitle hide(DiscoveryTitle title) => HiddenTitle(
      serviceId: 's',
      mediaType: title.mediaType,
      tmdbId: title.tmdbId,
      title: title.title,
    );

    testWidgets('a hidden title is not on the rail and the rest stay', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon, _newest, _older],
        },
        hidden: [hide(_newest)],
      );

      expect(_order(tester), ['Soon Film', 'Older Film']);
      await home.stop(tester);
    });

    testWidgets('a hidden title shared by two people is gone for both', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee'), (2, 'Bo Chen')],
        credits: {
          1: [_soon, _newest],
          2: [_soon],
        },
        hidden: [hide(_soon)],
      );

      expect(_order(tester), ['Newest Film']);
      expect(find.textContaining('With 2'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('a film is hidden and a show with the same number is not', (
      tester,
    ) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [
            _film(30, 'Same Id Film', DateTime(2026, 5)),
            _film(
              30,
              'Same Id Show',
              DateTime(2026, 4),
              type: DiscoveryMediaType.series,
            ),
          ],
        },
        hidden: [
          const HiddenTitle(
            serviceId: 's',
            mediaType: DiscoveryMediaType.movie,
            tmdbId: 30,
            title: 'x',
          ),
        ],
      );

      expect(_order(tester), ['Same Id Show']);
      await home.stop(tester);
    });

    testWidgets('the rail is gone when everything is hidden, and comes back '
        'when the title is shown again', (tester) async {
      final home = await _open(
        tester,
        followed: [(1, 'Ana Lee')],
        credits: {
          1: [_soon],
        },
        hidden: [hide(_soon)],
      );
      expect(find.text('From people you follow'), findsNothing);

      final profile = await home.app.activeProfile;
      await home.app.services.preferences
          .hiddenTitlesScope(profile)
          .remove(DiscoveryMediaType.movie, 11);
      await settle(tester);

      expect(find.text('From people you follow'), findsOneWidget);
      expect(_order(tester), ['Soon Film']);
      expect(home.seerr.creditAsks, [1]);
      await home.stop(tester);
    });
  });
}
