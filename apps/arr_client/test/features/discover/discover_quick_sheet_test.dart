library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/discover/discover_quick_sheet.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart' show settle;
import '../home/support.dart' show ArtworkSpy;
import 'tab_support.dart';

final _noon = DateTime(2026, 12, 24, 12);

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
  }
}

bool _networkImage(Widget widget) =>
    widget is Image && widget.image is NetworkImage;

void _seed(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    entry(
      1,
      'Dune Night',
      availability: Availability.available,
      overview: 'A desert.',
    ),
    entry(
      2,
      'Half Show',
      type: DiscoveryMediaType.series,
      availability: Availability.partial,
    ),
    entry(3, 'Asked Film', requestStatus: RequestStatus.pending),
    entry(
      4,
      'Plain Film',
      rating: 7.4,
      overview:
          'A long synopsis that says what the film is about. It goes on for '
          'a good while so that two lines are not enough to hold all of it '
          'and the rest is cut off with an ellipsis at the end of the line.',
    ),
    entry(5, 'Plain Show', type: DiscoveryMediaType.series),
  ]);
}

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 1400),
  void Function(TabSeerr seerr)? seed,
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  List<Override> overrides = const [],
}) async {
  final home = await TabHarness.start(tester, size: size, seed: seed ?? _seed);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  await home.pump(
    tester,
    overrides: overrides,
    now: _noon,
    textScale: textScale,
    trueBlack: trueBlack,
  );
  return home;
}

Finder _card(String title) => find
    .ancestor(
      of: find.text(title, skipOffstage: false),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;

Future<void> _longPress(WidgetTester tester, String title) async {
  await tester.ensureVisible(_card(title));
  await tester.pump();
  await tester.longPress(_card(title));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _sheet() => find.byType(DiscoverQuickSheet);

Finder _inSheet(Finder finder) =>
    find.descendant(of: _sheet(), matching: finder);

Finder _request() => _inSheet(find.widgetWithText(FilledButton, 'Request'));

Finder _open_() => _inSheet(find.text('Open page'));

Finder _openButton() => find
    .ancestor(
      of: _open_(),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    )
    .first;

void main() {
  testWidgets('a long press opens a sheet with what the rail knows', (
    tester,
  ) async {
    final home = await _open(tester);

    await _longPress(tester, 'Plain Film');

    expect(_sheet(), findsOneWidget);
    expect(_inSheet(find.text('Plain Film')), findsWidgets);
    expect(_inSheet(find.textContaining('2024')), findsOneWidget);
    expect(_inSheet(find.text('7.4')), findsOneWidget);
    final overview = tester.widget<Text>(
      _inSheet(find.textContaining('A long synopsis')),
    );
    expect(overview.maxLines, 2);
    expect(_inSheet(find.byType(ArtworkPoster)), findsOneWidget);
    expect(_inSheet(find.text('Not requested yet')), findsOneWidget);
    expect(_request(), findsOneWidget);
    expect(_open_(), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the sheet says what a request does for this account', (
    tester,
  ) async {
    final home = await _open(tester);

    await _longPress(tester, 'Plain Film');
    expect(
      _inSheet(
        find.text(
          'Approved at once. Seerr passes it on to Radarr if one is set up.',
        ),
      ),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(_sheet(), findsNothing);

    await _longPress(tester, 'Plain Show');
    expect(
      _inSheet(
        find.text(
          'Approved at once. Seerr passes it on to Sonarr if one is set up.',
        ),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('an account that needs approval is told so', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.sessionUser = const SessionUser(
          id: 1,
          name: 'Me',
          permissions: {ServicePermission.requestMovies},
        );
      },
    );

    await _longPress(tester, 'Plain Film');

    expect(
      _inSheet(
        find.text(
          'Waits for a manager to approve it. '
          'Nothing is sent to Radarr or Sonarr until then.',
        ),
      ),
      findsOneWidget,
    );
    expect(_request(), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('an account that may not request is offered Open page only', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.sessionUser = const SessionUser(
          id: 1,
          name: 'Me',
          permissions: {},
        );
      },
    );

    await _longPress(tester, 'Plain Film');

    expect(
      _inSheet(find.textContaining('Your account may not request this')),
      findsOneWidget,
    );
    expect(_request(), findsNothing);
    expect(_open_(), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('with artwork off the sheet asks for no picture at all', (
    tester,
  ) async {
    final counter = _CountingHttp();
    final previous = HttpOverrides.current;
    HttpOverrides.global = counter;
    addTearDown(() => HttpOverrides.global = previous);
    final spy = ArtworkSpy();
    final home = await _open(
      tester,
      artwork: false,
      overrides: [spy.override],
      seed: (seerr) {
        seerr.pages[DiscoveryCategory.trending] = tabPage([
          entry(4, 'Plain Film', poster: 'plain'),
        ]);
      },
    );

    await _longPress(tester, 'Plain Film');

    expect(_sheet(), findsOneWidget);
    expect(_inSheet(find.byType(ArtworkPoster)), findsOneWidget);
    expect(_inSheet(find.byType(Image, skipOffstage: false)), findsNothing);
    expect(
      find.byWidgetPredicate(_networkImage, skipOffstage: false),
      findsNothing,
    );
    expect(spy.served, isEmpty);
    expect(counter.clients, 0);
    await home.stop(tester);
  });

  testWidgets('a blocklisted title says so and offers Open page only', (
    tester,
  ) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.pages[DiscoveryCategory.trending] = tabPage([
          entry(6, 'Blocked Film', availability: Availability.blocklisted),
        ]);
      },
    );

    await _longPress(tester, 'Blocked Film');

    expect(
      _inSheet(
        find.text(
          'Seerr blocks requests for this title. Open the page to see why.',
        ),
      ),
      findsOneWidget,
    );
    expect(
      _inSheet(find.textContaining('Your account may not request this')),
      findsNothing,
    );
    expect(_request(), findsNothing);
    expect(_open_(), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('an account that cannot be read says so and still lets the '
      'form decide', (tester) async {
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.sessionFailure = const Unreachable();
      },
    );

    await _longPress(tester, 'Plain Film');

    expect(
      _inSheet(find.textContaining('Could not read your account')),
      findsOneWidget,
    );
    expect(_request(), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('while the account is read the sheet says it is checking', (
    tester,
  ) async {
    final gate = Completer<void>();
    final home = await _open(
      tester,
      seed: (seerr) {
        _seed(seerr);
        seerr.sessionGate = gate;
      },
    );

    await _longPress(tester, 'Plain Film');
    expect(
      _inSheet(find.text('Checking what a request does for your account.')),
      findsOneWidget,
    );
    gate.complete();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      _inSheet(find.textContaining('Checking what a request')),
      findsNothing,
    );
    expect(_inSheet(find.textContaining('Approved at once')), findsOneWidget);
    await home.stop(tester);
  });

  for (final (name, state, words, sentence) in [
    (
      'Dune Night',
      Icons.check_circle,
      'Available',
      'Already available to watch. There is nothing to request.',
    ),
    (
      'Half Show',
      Icons.incomplete_circle,
      'Partly available',
      'Only part of it is available. Open the page to see what is missing.',
    ),
    (
      'Asked Film',
      Icons.hourglass_top,
      'Requested',
      'Already requested. Open the page to follow it.',
    ),
  ]) {
    testWidgets('$name offers Open page only and says its state in words', (
      tester,
    ) async {
      final home = await _open(tester);

      await _longPress(tester, name);

      expect(_request(), findsNothing);
      expect(_open_(), findsOneWidget);
      expect(_inSheet(find.text(words)), findsOneWidget);
      expect(_inSheet(find.byIcon(state)), findsOneWidget);
      expect(_inSheet(find.text(sentence)), findsOneWidget);
      expect(home.seerr.sessionReads, 0);
      await home.stop(tester);
    });
  }

  testWidgets('Open page opens the title page of its service', (tester) async {
    final home = await _open(tester);

    await _longPress(tester, 'Plain Film');
    await tester.tap(_open_());
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item title-4'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('Request runs the request form, then the chip comes from a '
      'fresh read', (tester) async {
    final home = await _open(tester);
    final before = home.seerr.count(DiscoveryCategory.trending);

    await _longPress(tester, 'Plain Film');
    await tester.tap(_request());
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item request-4'), findsOneWidget);
    expect(_sheet(), findsNothing);
    home.seerr.pages[DiscoveryCategory.trending] = tabPage([
      entry(4, 'Plain Film', requestStatus: RequestStatus.pending),
    ]);
    home.router.pop();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(home.seerr.count(DiscoveryCategory.trending), before + 1);
    expect(
      find.descendant(
        of: _card('Plain Film'),
        matching: find.text('Requested'),
      ),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('a request the server refused does not show Requested', (
    tester,
  ) async {
    final home = await _open(tester);

    await _longPress(tester, 'Plain Film');
    await tester.tap(_request());
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('item request-4'), findsOneWidget);
    final before = home.seerr.count(DiscoveryCategory.trending);
    final refused = await tester.runAsync(
      () => home.seerr.request(entry(4, 'Plain Film'), is4k: false),
    );
    expect(refused, isA<Err<MediaRequest, ServiceFailure>>());
    expect(
      (refused! as Err<MediaRequest, ServiceFailure>).error,
      isA<Forbidden>(),
    );
    expect(home.seerr.requestsMade, [4]);
    home.router.pop();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(home.seerr.count(DiscoveryCategory.trending), before + 1);
    expect(find.textContaining('Could not read'), findsNothing);
    expect(_card('Plain Film'), findsOneWidget);
    expect(
      find.descendant(
        of: _card('Plain Film'),
        matching: find.text('Requested'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: _card('Plain Film'),
        matching: find.byIcon(Icons.hourglass_top),
      ),
      findsNothing,
    );
    await home.stop(tester);
  });

  testWidgets('a tap on a poster still opens its page', (tester) async {
    final home = await _open(tester);

    await tester.ensureVisible(_card('Plain Film'));
    await tester.pump();
    await tester.tap(_card('Plain Film'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('item title-4'), findsOneWidget);
    expect(_sheet(), findsNothing);
    await home.stop(tester);
  });

  group('without a long press', () {
    testWidgets('the poster has a screen reader action that opens the sheet', (
      tester,
    ) async {
      final home = await _open(tester);

      final node = tester.getSemantics(
        find.bySemanticsLabel(RegExp('^Plain Film')),
      );
      final data = node.getSemanticsData();
      final labels = {
        for (final id in data.customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)!.label!: id,
      };
      expect(labels.keys, ['Request']);
      expect(data.hasAction(SemanticsAction.longPress), isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      tester.semantics.performAction(
        find.semantics.byPredicate(
          (node) =>
              node.label.startsWith('Plain Film') &&
              (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                  false),
        ),
        SemanticsAction.customAction,
        args: labels['Request'],
      );
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(_sheet(), findsOneWidget);
      expect(_request(), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('a title that cannot be requested is a quick look instead', (
      tester,
    ) async {
      final home = await _open(tester);

      final data = tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Dune Night')))
          .getSemanticsData();
      expect(
        [
          for (final id in data.customSemanticsActionIds ?? const <int>[])
            CustomSemanticsAction.getAction(id)!.label!,
        ],
        ['Quick look'],
      );
      await home.stop(tester);
    });
  });

  group('lazy', () {
    testWidgets('no account is read and no sheet is built until a long press', (
      tester,
    ) async {
      final home = await _open(tester);

      expect(find.byType(PosterCard), findsWidgets);
      expect(_sheet(), findsNothing);
      expect(home.seerr.sessionReads, 0);

      await _longPress(tester, 'Plain Film');
      expect(home.seerr.sessionReads, 1);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(_sheet(), findsNothing);
      await home.stop(tester);
    });

    testWidgets('a long rail builds the cards near the screen and no sheet', (
      tester,
    ) async {
      final home = await _open(
        tester,
        size: const Size(320, 700),
        seed: (seerr) {
          seerr.pages[DiscoveryCategory.trending] = tabPage([
            for (var n = 0; n < 40; n++) entry(100 + n, 'Long Show $n'),
          ]);
        },
      );

      final built = find.byType(PosterCard, skipOffstage: false);
      expect(built.evaluate().length, lessThan(15));
      expect(find.text('Long Show 39', skipOffstage: false), findsNothing);
      expect(_sheet(), findsNothing);
      expect(home.seerr.sessionReads, 0);
      await home.stop(tester);
    });
  });

  for (final scale in [1.0, 1.5, 2.0, 3.0]) {
    for (final mode in ['light and dark', 'true black']) {
      testWidgets('the sheet at 320 dp and ${scale * 100}% text in $mode is '
          'accessible', (tester) async {
        final semantics = tester.ensureSemantics();
        final home = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
          trueBlack: mode == 'true black',
        );

        await _longPress(tester, 'Plain Film');

        expect(tester.takeException(), isNull);
        expect(_request(), findsOneWidget);
        await expectAccessibleThroughout(
          tester,
          scrollable: _inSheet(find.byType(Scrollable)).first,
          bothThemes: mode != 'true black',
        );
        expectColourNotAlone(tester);
        for (final button in [_request(), _openButton()]) {
          expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        }
        semantics.dispose();
        await home.stop(tester);
      });
    }

    for (final name in ['Half Show', 'Plain Film']) {
      testWidgets('the sheet of $name at 320 dp and ${scale * 100}% text '
          'scrolls its last button onto the screen', (tester) async {
        final home = await _open(
          tester,
          size: const Size(320, 640),
          textScale: scale,
        );

        await _longPress(tester, name);

        expect(tester.takeException(), isNull);
        for (var drag = 0; drag < 30; drag++) {
          if (tester.getBottomLeft(_openButton()).dy <= 640) break;
          await tester.drag(
            _inSheet(find.byType(Scrollable)).first,
            const Offset(0, -100),
          );
          await tester.pump();
        }
        expect(_open_(), findsOneWidget);
        expect(tester.getBottomLeft(_openButton()).dy, lessThanOrEqualTo(640));
        expect(tester.getSize(_openButton()).height, greaterThanOrEqualTo(48));
        await home.stop(tester);
      });
    }
  }
}
