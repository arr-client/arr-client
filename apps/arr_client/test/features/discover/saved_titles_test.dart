library;

import 'dart:async';
import 'dart:io';

import 'package:arr_client/features/discover/discover_browse.dart';
import 'package:core/core.dart';
import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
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

const _poster = 'https://images.invalid/saved.jpg';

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

class _Writes extends QueryInterceptor {
  var failing = false;

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    if (failing && statement.contains('view_preferences')) {
      throw StateError('unwritable');
    }
    return executor.runInsert(statement, args);
  }
}

void _seed(TabSeerr seerr) {
  seerr.pages[DiscoveryCategory.trending] = tabPage([
    entry(4, 'Plain Film', poster: 'plain'),
    entry(5, 'Plain Show', type: DiscoveryMediaType.series),
    entry(6, 'Asked Film', requestStatus: RequestStatus.pending),
    entry(7, 'Dune Night', availability: Availability.available),
  ]);
}

SavedTitle _saved(
  String service,
  int id,
  String name, {
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  int? year = 2024,
  String? poster,
}) => SavedTitle(
  serviceId: service,
  mediaType: type,
  tmdbId: id,
  title: name,
  year: year,
  poster: poster,
);

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 1400),
  List<(int, String)> saved = const [],
  String? service,
  void Function(TabSeerr seerr)? seed,
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  String? poster,
  List<Override> overrides = const [],
}) async {
  final home = await TabHarness.start(tester, size: size, seed: seed ?? _seed);
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final profile = await home.app.activeProfile;
  await home.app.services.preferences.saveSavedTitles(profile, [
    for (final (id, name) in saved)
      _saved(service ?? home.instanceId, id, name, poster: poster),
  ]);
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

Finder _railCards() => find.descendant(
  of: find.ancestor(
    of: find.text('Saved for later', skipOffstage: false),
    matching: find.byType(PosterRail, skipOffstage: false),
  ),
  matching: find.byType(PosterCard, skipOffstage: false),
);

Finder _inRailAll(String title) => find.descendant(
  of: _railCards(),
  matching: find.text(title, skipOffstage: false),
);

Finder _inRail(String title) => _inRailAll(title).first;

Finder _railWord(String word) => find.descendant(
  of: _railCards(),
  matching: find.text(word, skipOffstage: false),
);

Future<void> _longPress(WidgetTester tester, Finder card) async {
  await tester.ensureVisible(card);
  await tester.pump();
  await tester.longPress(card);
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _sheetButton(String label) => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.widgetWithText(OutlinedButton, label),
);

Future<void> _closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _tapSheet(WidgetTester tester, String label) async {
  await tester.ensureVisible(_sheetButton(label));
  await tester.pump();
  await tester.tap(_sheetButton(label));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _pull(WidgetTester tester) async {
  unawaited(
    tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator)).show(),
  );
  await tester.pumpAndSettle();
}

Map<String, int> _actions(WidgetTester tester, String label) {
  final data = tester
      .getSemantics(find.bySemanticsLabel(RegExp('^$label')).first)
      .getSemanticsData();
  return {
    for (final id in data.customSemanticsActionIds ?? const <int>[])
      CustomSemanticsAction.getAction(id)!.label!: id,
  };
}

void main() {
  group('Saved for later', () {
    testWidgets('is left out when nothing is saved, with no invitation', (
      tester,
    ) async {
      final home = await _open(tester);

      expect(find.text('Saved for later'), findsNothing);
      expect(find.textContaining('saved'), findsNothing);
      expect(find.textContaining('Save'), findsNothing);
      expect(find.text('Trending'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('saving a series from the quick sheet keeps it as a series', (
      tester,
    ) async {
      final home = await _open(tester);

      await _longPress(tester, _card('Plain Show'));
      await _tapSheet(tester, 'Save for later');
      expect(_sheetButton('Remove from saved'), findsOneWidget);
      await _closeSheet(tester);

      final profile = await home.app.activeProfile;
      final kept = await home.app.services.preferences.savedTitles(profile);
      expect(kept.single.tmdbId, 5);
      expect(kept.single.mediaType, DiscoveryMediaType.series);
      await _longPress(tester, _inRail('Plain Show'));
      await _tapSheet(tester, 'Remove from saved');
      expect(await home.app.services.preferences.savedTitles(profile), isEmpty);
      await _closeSheet(tester);
      await home.stop(tester);
    });

    testWidgets('saving from the quick sheet puts a poster above the shelves '
        'and says so in a live region', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester);

      await _longPress(tester, _card('Plain Film'));
      expect(_sheetButton('Save for later'), findsOneWidget);
      expect(find.text('Remove from saved'), findsNothing);
      await _tapSheet(tester, 'Save for later');

      const line = 'Plain Film is saved for later. Kept on this device only.';
      expect(find.text(line), findsOneWidget);
      expect(
        tester.getSemantics(find.text(line)),
        isSemantics(label: line, isLiveRegion: true),
      );
      expect(_sheetButton('Remove from saved'), findsOneWidget);
      expect(_sheetButton('Save for later'), findsNothing);
      await _closeSheet(tester);

      expect(find.text('Saved for later'), findsOneWidget);
      expect(
        find.text(
          'Kept on this device only, for this profile. Never sent '
          'anywhere.',
        ),
        findsOneWidget,
      );
      expect(_inRail('Plain Film'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Saved for later')).dy,
        greaterThan(tester.getTopLeft(find.text('Trending').first).dy),
      );
      final profile = await home.app.activeProfile;
      final kept = await home.app.services.preferences.savedTitles(profile);
      expect(kept.single.tmdbId, 4);
      expect(kept.single.serviceId, home.instanceId);
      expect(kept.single.year, 2024);
      expect(kept.single.poster, 'https://images.invalid/plain.jpg');
      semantics.dispose();
      await home.stop(tester);
    });

    testWidgets('removing from the quick sheet takes the poster off the rail '
        'and says so', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester, saved: [(4, 'Plain Film')]);
      expect(_inRail('Plain Film'), findsOneWidget);

      await _longPress(tester, _inRail('Plain Film'));
      expect(_sheetButton('Remove from saved'), findsOneWidget);
      await _tapSheet(tester, 'Remove from saved');

      const line = 'Plain Film removed from saved.';
      expect(find.text(line), findsOneWidget);
      expect(
        tester.getSemantics(find.text(line)),
        isSemantics(label: line, isLiveRegion: true),
      );
      expect(_sheetButton('Save for later'), findsOneWidget);
      await _closeSheet(tester);

      expect(find.text('Saved for later'), findsNothing);
      expect(find.text(line), findsNothing);
      final profile = await home.app.activeProfile;
      expect(await home.app.services.preferences.savedTitles(profile), isEmpty);
      semantics.dispose();
      await home.stop(tester);
    });

    testWidgets('says so when the list cannot be written, and stays as it '
        'was', (tester) async {
      final semantics = tester.ensureSemantics();
      final writes = _Writes();
      final home = await TabHarness.start(
        tester,
        seed: _seed,
        database: NativeDatabase.memory().interceptWith(writes),
      );
      await home.pump(tester, now: _noon);

      writes.failing = true;
      await _longPress(tester, _card('Plain Film'));
      await _tapSheet(tester, 'Save for later');

      const line = 'Could not keep this on the device. Try again.';
      expect(find.text(line), findsOneWidget);
      expect(
        tester.getSemantics(find.text(line)),
        isSemantics(label: line, isLiveRegion: true),
      );
      expect(_sheetButton('Save for later'), findsOneWidget);
      await _closeSheet(tester);
      expect(find.text('Saved for later'), findsNothing);
      semantics.dispose();
      await home.stop(tester);
    });

    testWidgets('keeps the poster and says so when the screen reader action '
        'cannot write', (tester) async {
      final semantics = tester.ensureSemantics();
      final writes = _Writes();
      final home = await TabHarness.start(
        tester,
        seed: _seed,
        database: NativeDatabase.memory().interceptWith(writes),
      );
      final profile = await home.app.activeProfile;
      await home.app.services.preferences.saveSavedTitles(profile, [
        _saved(home.instanceId, 4, 'Plain Film'),
      ]);
      await home.pump(tester, now: _noon);
      final id = _actions(tester, 'Plain Film.*1 of 1')['Remove from saved'];

      writes.failing = true;
      tester.semantics.performAction(
        find.semantics.byPredicate(
          (node) =>
              node.label.startsWith('Plain Film') &&
              node.label.contains('1 of 1') &&
              (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                  false),
        ),
        SemanticsAction.customAction,
        args: id,
      );
      await settle(tester);

      const line = 'Could not keep this on the device. Try again.';
      expect(_inRail('Plain Film'), findsOneWidget);
      expect(
        tester.getSemantics(find.text(line)),
        isSemantics(label: line, isLiveRegion: true),
      );
      semantics.dispose();
      await home.stop(tester);
    });

    testWidgets('puts the newest first', (tester) async {
      final home = await _open(tester, saved: [(5, 'Plain Show')]);

      await _longPress(tester, _card('Plain Film'));
      await _tapSheet(tester, 'Save for later');
      await _closeSheet(tester);

      expect(
        tester.getTopLeft(_inRail('Plain Film')).dx,
        lessThan(tester.getTopLeft(_inRail('Plain Show')).dx),
      );
      await home.stop(tester);
    });

    testWidgets('offers no Save for a title already in the library, and a '
        'saved one that arrived there can still be removed', (tester) async {
      final home = await _open(tester);

      await _longPress(tester, _card('Dune Night'));
      expect(_sheetButton('Save for later'), findsNothing);
      expect(_sheetButton('Remove from saved'), findsNothing);
      await _closeSheet(tester);
      await home.stop(tester);

      final held = await _open(
        tester,
        saved: [(7, 'Dune Night')],
        seed: (seerr) {
          _seed(seerr);
          seerr.details[7] = entry(
            7,
            'Dune Night',
            availability: Availability.available,
          );
        },
      );
      expect(_inRail('Dune Night'), findsOneWidget);
      await _longPress(tester, _inRail('Dune Night'));
      expect(_sheetButton('Remove from saved'), findsOneWidget);
      await _closeSheet(tester);
      await held.stop(tester);
    });

    testWidgets('is hidden for a service that is gone and not for others', (
      tester,
    ) async {
      final home = await _open(
        tester,
        saved: [(4, 'Plain Film')],
        service: 'removed-service',
      );

      expect(find.text('Saved for later'), findsNothing);
      final profile = await home.app.activeProfile;
      expect(
        await home.app.services.preferences.savedTitles(profile),
        hasLength(1),
      );
      await home.stop(tester);
    });

    testWidgets('is the list of the profile in use', (tester) async {
      final home = await TabHarness.start(tester, seed: _seed);
      final other = await home.app.addProfile('Other');
      await home.app.services.preferences.saveSavedTitles(other, [
        _saved(home.instanceId, 4, 'Plain Film'),
      ]);
      await home.pump(tester, now: _noon);

      expect(find.text('Saved for later'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('is still there after the app is opened again', (tester) async {
      final home = await _open(tester);
      await _longPress(tester, _card('Plain Film'));
      await _tapSheet(tester, 'Save for later');
      await _closeSheet(tester);
      expect(_inRail('Plain Film'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await home.pump(tester, now: _noon);

      expect(find.text('Saved for later'), findsOneWidget);
      expect(_inRail('Plain Film'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('shows a title saved from another screen at once', (
      tester,
    ) async {
      final home = await _open(tester);
      expect(find.text('Saved for later'), findsNothing);

      final profile = await home.app.activeProfile;
      await home.app.services.preferences
          .savedTitlesScope(profile)
          .add(_saved(home.instanceId, 4, 'Plain Film'));
      await settle(tester);

      expect(find.text('Saved for later'), findsOneWidget);
      expect(_inRail('Plain Film'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('opens the normal title page on a tap', (tester) async {
      final home = await _open(tester, saved: [(4, 'Plain Film')]);

      await tester.tap(_inRail('Plain Film'));
      await settle(tester);

      await tester.pump(const Duration(milliseconds: 400));

      expect(find.textContaining('item title-4'), findsOneWidget);
      await home.stop(tester);
    });

    testWidgets('reads as title, kind and year, place, with a Remove action', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        saved: [(4, 'Plain Film'), (5, 'Plain Show')],
      );

      final node = tester
          .getSemantics(find.bySemanticsLabel(RegExp('^Plain Film.*1 of 2')))
          .getSemanticsData();
      expect(node.label, contains('Movie'));
      expect(node.label, contains('2024'));
      expect(node.label, contains('1 of 2'));
      expect(
        _actions(tester, 'Plain Film.*1 of 2').keys,
        contains('Remove from saved'),
      );
      semantics.dispose();
      await home.stop(tester);
    });

    testWidgets('can be removed by the screen reader action, and says so', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(
        tester,
        saved: [(4, 'Plain Film'), (5, 'Plain Show')],
      );
      final id = _actions(tester, 'Plain Film.*1 of 2')['Remove from saved'];

      tester.semantics.performAction(
        find.semantics.byPredicate(
          (node) =>
              node.label.startsWith('Plain Film') &&
              node.label.contains('1 of 2') &&
              (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
                  false),
        ),
        SemanticsAction.customAction,
        args: id,
      );
      await settle(tester);

      expect(_inRailAll('Plain Film'), findsNothing);
      expect(_inRail('Plain Show'), findsOneWidget);
      const line = 'Plain Film removed from saved.';
      expect(
        tester.getSemantics(find.text(line)),
        isSemantics(label: line, isLiveRegion: true),
      );
      final profile = await home.app.activeProfile;
      expect(
        [
          for (final t in await home.app.services.preferences.savedTitles(
            profile,
          ))
            t.tmdbId,
        ],
        [5],
      );
      await _pull(tester);
      expect(find.text(line), findsNothing);
      semantics.dispose();
      await home.stop(tester);
    });
  });

  group('standing', () {
    void seedDetails(TabSeerr seerr) {
      _seed(seerr);
      seerr.details[4] = entry(4, 'Plain Film');
      seerr.details[5] = entry(
        5,
        'Plain Show',
        type: DiscoveryMediaType.series,
        requestStatus: RequestStatus.pending,
      );
      seerr.details[6] = entry(
        6,
        'Asked Film',
        availability: Availability.available,
      );
      seerr.details[8] = entry(
        8,
        'Half Show',
        type: DiscoveryMediaType.series,
        availability: Availability.partial,
      );
    }

    testWidgets('shows what a saved title is today, in words', (tester) async {
      final home = await _open(
        tester,
        saved: [(4, 'Plain Film'), (5, 'Plain Show'), (6, 'Asked Film')],
        seed: seedDetails,
      );

      final rail = _railCards();
      expect(rail, findsNWidgets(3));
      expect(
        find.descendant(
          of: _inRailCard('Plain Film'),
          matching: find.text('Requested'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: _inRailCard('Plain Show'),
          matching: find.text('Requested'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _inRailCard('Asked Film'),
          matching: find.text('Available'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('atched'), findsNothing);
      expect(find.textContaining('Unwatched'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('shows a partly held show as partly available', (tester) async {
      final home = await _open(
        tester,
        saved: [(8, 'Half Show')],
        seed: seedDetails,
      );

      expect(
        find.descendant(
          of: _inRailCard('Half Show'),
          matching: find.text('Partly available'),
        ),
        findsOneWidget,
      );
      await home.stop(tester);
    });

    testWidgets('shows no chip and keeps the poster while it is read', (
      tester,
    ) async {
      final gate = Completer<void>();
      final home = await TabHarness.start(
        tester,
        seed: (seerr) {
          seedDetails(seerr);
          seerr.detailGate = gate;
        },
      );
      final profile = await home.app.activeProfile;
      await home.app.services.preferences.saveSavedTitles(profile, [
        _saved(
          home.instanceId,
          5,
          'Plain Show',
          type: DiscoveryMediaType.series,
        ),
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
      await home.pump(tester, now: _noon);

      expect(_inRail('Plain Show'), findsOneWidget);
      expect(_railWord('Requested'), findsNothing);
      gate.complete();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.descendant(
          of: _inRailCard('Plain Show'),
          matching: find.text('Requested'),
        ),
        findsOneWidget,
      );
      await home.stop(tester);
    });

    testWidgets('shows no chip and no error when it cannot be read', (
      tester,
    ) async {
      final home = await _open(
        tester,
        saved: [(4, 'Plain Film'), (5, 'Plain Show')],
        seed: (seerr) {
          seedDetails(seerr);
          seerr.detailFailure = const Unreachable();
        },
      );

      expect(_railCards(), findsNWidgets(2));
      expect(_railWord('Requested'), findsNothing);
      expect(find.textContaining('Retry'), findsNothing);
      expect(find.textContaining('Could not'), findsNothing);
      await home.stop(tester);
    });

    testWidgets('keeps the last standing when a later read fails', (
      tester,
    ) async {
      final home = await _open(
        tester,
        saved: [(5, 'Plain Show')],
        seed: seedDetails,
      );
      expect(
        find.descendant(
          of: _inRailCard('Plain Show'),
          matching: find.text('Requested'),
        ),
        findsOneWidget,
      );

      home.seerr.detailFailure = const Unreachable();
      await _pull(tester);

      expect(
        find.descendant(
          of: _inRailCard('Plain Show'),
          matching: find.text('Requested'),
        ),
        findsOneWidget,
      );
      await home.stop(tester);
    });

    testWidgets('keeps the chip while it is read again', (tester) async {
      final home = await _open(
        tester,
        saved: [(5, 'Plain Show')],
        seed: seedDetails,
      );
      expect(
        find.descendant(
          of: _inRailCard('Plain Show'),
          matching: find.text('Requested'),
        ),
        findsOneWidget,
      );

      final gate = Completer<void>();
      home.seerr.detailGate = gate;
      await _pull(tester);

      expect(
        find.descendant(
          of: _inRailCard('Plain Show'),
          matching: find.text('Requested'),
        ),
        findsOneWidget,
      );
      gate.complete();
      await settle(tester);
      await home.stop(tester);
    });

    testWidgets('is read again when the screen is pulled down', (tester) async {
      final home = await _open(
        tester,
        saved: [(4, 'Plain Film')],
        seed: seedDetails,
      );
      expect(_railWord('Requested'), findsNothing);
      final before = home.seerr.detailAsks.length;

      home.seerr.details[4] = entry(
        4,
        'Plain Film',
        requestStatus: RequestStatus.pending,
      );
      await _pull(tester);

      expect(home.seerr.detailAsks.length, greaterThan(before));
      expect(
        find.descendant(
          of: _inRailCard('Plain Film'),
          matching: find.text('Requested'),
        ),
        findsOneWidget,
      );
      await home.stop(tester);
    });

    testWidgets('is read only for the posters that are built', (tester) async {
      final home = await _open(
        tester,
        size: const Size(320, 700),
        saved: [for (var n = 0; n < 40; n++) (100 + n, 'Saved Show $n')],
        seed: seedDetails,
      );

      final built = _railCards().evaluate().length;
      expect(built, lessThan(15));
      final asked = home.seerr.detailAsks.map((ref) => ref.tmdbId).toSet();
      expect(asked.length, lessThan(10));
      expect(asked, isNot(contains(125)));
      expect(asked, isNot(contains(119)));
      expect(find.text('Saved Show 25', skipOffstage: false), findsNothing);
      expect(find.text('Saved Show 39', skipOffstage: false), findsNothing);
      final profile = await home.app.activeProfile;
      expect(
        await home.app.services.preferences.savedTitles(profile),
        hasLength(20),
      );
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
        saved: [(4, 'Plain Film'), (5, 'Plain Show')],
        poster: _poster,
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
        saved: [(4, 'Plain Film')],
        poster: _poster,
        overrides: [spy.override],
      );

      expect(spy.asked, contains(Uri.parse(_poster)));
      expect(_realImages(tester), greaterThan(0));
      await home.stop(tester);
    });
  });

  group('sizes', () {
    for (final scale in [1.0, 1.5, 2.0, 3.0]) {
      for (final mode in ['light and dark', 'true black']) {
        testWidgets('the rail at 320 dp and ${scale * 100}% text in $mode is '
            'accessible', (tester) async {
          final semantics = tester.ensureSemantics();
          final home = await _open(
            tester,
            size: const Size(320, 640),
            textScale: scale,
            trueBlack: mode == 'true black',
            saved: [(4, 'Plain Film'), (5, 'Plain Show')],
          );

          expect(tester.takeException(), isNull);
          await tester.dragUntilVisible(
            find.text('Saved for later'),
            find
                .descendant(
                  of: find.byType(DiscoverBrowse),
                  matching: find.byType(Scrollable),
                )
                .first,
            const Offset(0, -200),
          );
          await tester.pump();
          expect(find.text('Saved for later'), findsOneWidget);
          expectTextFits(find.text('Saved for later'));
          expectTextFits(
            find.text(
              'Kept on this device only, for this profile. Never sent '
              'anywhere.',
            ),
          );
          expectTextFits(_inRail('Plain Film'));
          await expectAccessibleThroughout(
            tester,
            bothThemes: mode != 'true black',
          );
          expectColourNotAlone(tester);
          semantics.dispose();
          await home.stop(tester);
        });

        testWidgets('the sheet at 320 dp and ${scale * 100}% text in $mode '
            'has a Save button of 48 dp that fits', (tester) async {
          final semantics = tester.ensureSemantics();
          final home = await _open(
            tester,
            size: const Size(320, 640),
            textScale: scale,
            trueBlack: mode == 'true black',
          );

          await _longPress(tester, _card('Plain Film'));
          await tester.ensureVisible(_sheetButton('Save for later'));
          await tester.pump();

          expect(tester.takeException(), isNull);
          final size = tester.getSize(_sheetButton('Save for later'));
          expect(size.height, greaterThanOrEqualTo(48));
          expect(size.width, greaterThanOrEqualTo(48));
          _expectWhole(
            find.descendant(
              of: _sheetButton('Save for later'),
              matching: find.text('Save for later'),
            ),
          );
          _expectWhole(
            find.text(
              'Kept on this device only, for this profile. Never sent '
              'anywhere.',
            ),
          );
          await _tapSheet(tester, 'Save for later');
          await tester.ensureVisible(find.textContaining('is saved for later'));
          _expectWhole(find.textContaining('is saved for later'));
          await expectAccessibleThroughout(
            tester,
            scrollable: find
                .descendant(
                  of: find.byType(BottomSheet),
                  matching: find.byType(Scrollable),
                )
                .first,
            bothThemes: mode != 'true black',
          );
          semantics.dispose();
          await home.stop(tester);
        });
      }
    }

    testWidgets('the Save button is 48 dp by 48 dp at the largest text', (
      tester,
    ) async {
      final home = await _open(tester, textScale: 1);

      await _longPress(tester, _card('Plain Film'));

      final size = tester.getSize(_sheetButton('Save for later'));
      expect(size.height, greaterThanOrEqualTo(48));
      final button = tester.widget<OutlinedButton>(
        _sheetButton('Save for later'),
      );
      expect(button.style?.tapTargetSize, MaterialTapTargetSize.padded);
      expect(button.style?.minimumSize?.resolve({}), const Size(48, 48));
      await home.stop(tester);
    });

    testWidgets('the Save button is named for its title', (tester) async {
      final semantics = tester.ensureSemantics();
      final home = await _open(tester);

      await _longPress(tester, _card('Plain Film'));

      expect(
        find.bySemanticsLabel('Save Plain Film for later'),
        findsOneWidget,
      );
      await _tapSheet(tester, 'Save for later');
      expect(
        find.bySemanticsLabel('Remove Plain Film from saved'),
        findsOneWidget,
      );
      semantics.dispose();
      await home.stop(tester);
    });
  });
}

Finder _inRailCard(String title) => find
    .ancestor(
      of: _inRail(title),
      matching: find.byType(PosterCard, skipOffstage: false),
    )
    .first;
