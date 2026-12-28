import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radarr/radarr_module.dart';
import 'package:radarr/src/screens/movie_actions.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';
import 'package:ui/ui.dart';

import '../contract/library_support.dart';

class _NoArtwork implements ArtworkLoader {
  @override
  ImageProvider<Object>? image(MediaImage image) => null;
}

const _synopsis = 'A crew far from port.';

const _long =
    'A crew far from port finds a map that was never meant to be read, and '
    'every harbour they reach asks for a different price. The longer they '
    'sail the more the map seems to know about them, until the captain has '
    'to decide whether to follow it home or burn it at sea.';

Map<String, Object?> _movie({String? overview = _synopsis}) => {
  ...fixture('movie_1')! as Map<String, Object?>,
  'title': 'The Long Voyage Home',
  'overview': overview,
  'path': '/media/movies/voyage',
};

const _credits = [
  {'personName': 'Ada Actor', 'type': 'cast', 'character': 'The Captain'},
  {'personName': 'Dee Director', 'type': 'crew', 'job': 'Director'},
];

FakeRadarr _server({String? overview = _synopsis}) => FakeRadarr()
  ..answers['api/v3/movie/1'] = jsonAnswer(_movie(overview: overview))
  ..answers['api/v3/credit'] = jsonAnswer(_credits);

Widget _marker(BuildContext context, DetailSlot slot) => SizedBox(
  height: 48,
  child: Semantics(header: true, child: Text('slot:${slot.name.name}')),
);

Future<void> _open(
  WidgetTester tester, {
  FakeRadarr? server,
  double width = 400,
  double textScale = 1,
  ThemeData? theme,
  bool slots = true,
}) async {
  useScreenSize(tester, width, 40000);
  final harness = Harness(server ?? _server());
  await succeed(harness.library.list());
  final base = harness.context;
  final instance = InstanceContext(
    instance: base.instance,
    http: base.http,
    artwork: _NoArtwork(),
    navigator: base.navigator,
    cache: base.cache,
    logger: base.logger,
  );
  final screen = RadarrModule().routes().first;
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      child: MaterialApp(
        theme: theme ?? ArrTheme.light(),
        localizationsDelegates: const [
          RadarrLocalizations.delegate,
          ...uiLocalizationsDelegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: slots
              ? DetailSlotScope(builder: _marker, child: child!)
              : child!,
        ),
        home: Builder(
          builder: (context) =>
              screen.builder(context, instance, {'movieId': '1'}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

List<String> _headings(WidgetTester tester) {
  final found = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isHeader && data.label.isNotEmpty) {
      found.add(data.label);
    }
    node
        .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
        .forEach(visit);
  }

  visit(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
  return found;
}

void main() {
  testWidgets('the page reads synopsis, where to watch, cast, then the rest', (
    tester,
  ) async {
    await _open(tester);

    final order = [
      _top(tester, find.byType(MovieActions)),
      _top(tester, find.text('Synopsis')),
      _top(tester, find.text(_synopsis)),
      _top(tester, find.text('slot:watchProviders')),
      _top(tester, find.text('slot:trailer')),
      _top(tester, find.text('Cast')),
      _top(tester, find.text('Ada Actor')),
      _top(tester, find.text('Crew')),
      _top(tester, find.text('slot:moreLikeThis')),
      _top(tester, find.text('slot:downloadProgress')),
      _top(tester, find.text('slot:requestedInSeerr')),
      _top(tester, find.text('File')),
      _top(tester, find.text('slot:subtitles')),
      _top(tester, find.text('Details')),
      _top(tester, find.text('History')),
      _top(tester, find.text('Links')),
    ];
    expect([...order]..sort(), order);
    expect(order.toSet(), hasLength(order.length));
  });

  testWidgets('the synopsis is the first thing after the primary action', (
    tester,
  ) async {
    await _open(tester);

    final actions = tester.getRect(find.byType(MovieActions));
    final synopsis = tester.getTopLeft(find.text('Synopsis')).dy;
    expect(synopsis, greaterThanOrEqualTo(actions.bottom));
    for (final later in [
      'slot:watchProviders',
      'Cast',
      'slot:moreLikeThis',
      'File',
      'Details',
      'History',
    ]) {
      expect(
        tester.getTopLeft(find.text(later)).dy,
        greaterThan(synopsis),
        reason: later,
      );
    }
    expect(find.text('Previous movie'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Previous movie')).dy,
      greaterThan(tester.getTopLeft(find.text('Ada Actor')).dy),
    );
  });

  testWidgets('a movie without a synopsis has no empty Synopsis heading', (
    tester,
  ) async {
    await _open(tester, server: _server(overview: null));

    expect(find.text('Synopsis'), findsNothing);
    expect(find.text('Cast'), findsOneWidget);
    expect(find.text('slot:watchProviders'), findsOneWidget);
  });

  testWidgets('without slots the page has no gap where they would be', (
    tester,
  ) async {
    await _open(tester, slots: false);

    expect(find.byType(DetailSlot), findsWidgets);
    for (final element in find.byType(DetailSlot).evaluate()) {
      expect(tester.getSize(find.byWidget(element.widget)).height, 0);
    }
    expect(find.text('Synopsis'), findsOneWidget);
    expect(find.text('Cast'), findsOneWidget);
    expect(find.text('File'), findsOneWidget);
    expect(find.text('Links'), findsOneWidget);
  });

  testWidgets('a long synopsis expands and collapses behind a 48 dp button', (
    tester,
  ) async {
    await _open(tester, server: _server(overview: _long));

    final text = find.text(_long);
    final collapsed = tester.getSize(text).height;
    final more = find.widgetWithText(TextButton, 'More');
    expect(more, findsOneWidget);
    final size = tester.getSize(more);
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));

    await tester.tap(more);
    await tester.pumpAndSettle();

    expect(tester.getSize(text).height, greaterThan(collapsed));
    expect(find.widgetWithText(TextButton, 'Less'), findsOneWidget);
    expect(find.text('More'), findsNothing);
    final paragraph = tester.renderObject<RenderParagraph>(text);
    expect(paragraph.didExceedMaxLines, isFalse);

    await tester.tap(find.widgetWithText(TextButton, 'Less'));
    await tester.pumpAndSettle();
    expect(tester.getSize(text).height, collapsed);
  });

  testWidgets('a short synopsis offers no More button', (tester) async {
    await _open(tester);

    expect(find.text('More'), findsNothing);
    expect(find.text('Less'), findsNothing);
  });

  testWidgets('the screen reader meets the headings in reading order', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _open(tester);

    final headings = _headings(tester);
    const expected = [
      'Synopsis',
      'slot:watchProviders',
      'slot:trailer',
      'Cast',
      'Crew',
      'slot:moreLikeThis',
      'slot:downloadProgress',
      'slot:requestedInSeerr',
      'File',
      'slot:subtitles',
      'Details',
      'History',
    ];
    expect(headings.where(expected.contains).toList(), expected);
    handle.dispose();
  });

  group('large text', () {
    for (final (name, theme) in [
      ('light', ArrTheme.light()),
      ('dark', ArrTheme.dark()),
      ('true black', ArrTheme.dark(trueBlack: true)),
    ]) {
      for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
        testWidgets('fits 320 dp at ${scale * 100}% text in $name', (
          tester,
        ) async {
          await _open(
            tester,
            server: _server(overview: _long),
            width: narrowWidth,
            textScale: scale,
            theme: theme,
          );
          if (find.text('More').evaluate().isNotEmpty) {
            await tester.tap(find.text('More'));
            await tester.pumpAndSettle();
          }

          expect(tester.takeException(), isNull);
          for (final label in [
            'Synopsis',
            _long,
            'Cast',
            'Ada Actor',
            'File',
            'Details',
            'History',
          ]) {
            final finder = find.text(label);
            expectTextFits(finder);
            for (final element in finder.evaluate()) {
              final paragraph = element.renderObject! as RenderParagraph;
              expect(
                paragraph.didExceedMaxLines,
                isFalse,
                reason: '"$label" is cut off',
              );
            }
          }
        });
      }
    }
  });
}
