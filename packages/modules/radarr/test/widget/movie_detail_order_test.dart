import 'dart:convert';
import 'dart:io';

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
  'movieFile': {
    ...((fixture('movie_1')! as Map<String, Object?>)['movieFile']!
        as Map<String, Object?>),
    'qualityCutoffNotMet': true,
  },
  'title': 'The Long Voyage Home',
  'overview': overview,
  'path': '/media/movies/voyage',
  'collection': {'title': 'Voyage Collection', 'tmdbId': 10194},
  'lastSearchTime': DateTime.now()
      .subtract(const Duration(hours: 3))
      .toUtc()
      .toIso8601String(),
};

final _collection = jsonDecode(
  File('test/fixtures/versions/7.0.3.10918/collection.json').readAsStringSync(),
);

const _credits = [
  {'personName': 'Ada Actor', 'type': 'cast', 'character': 'The Captain'},
  {'personName': 'Dee Director', 'type': 'crew', 'job': 'Director'},
];

FakeRadarr _server({String? overview = _synopsis}) => FakeRadarr()
  ..answers['api/v3/movie/1'] = jsonAnswer(_movie(overview: overview))
  ..answers['api/v3/credit'] = jsonAnswer(_credits)
  ..answers['api/v3/collection'] = jsonAnswer(_collection);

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

Finder _named(String name) =>
    name == 'Last searched' ? find.textContaining(name) : find.text(name);

bool _hasText(RenderObject node) {
  var found = node is RenderParagraph;
  node.visitChildren((child) {
    if (_hasText(child)) found = true;
  });
  return found;
}

void _expectContentFollows(Element slot) {
  RenderObject? child = slot.renderObject;
  while (child != null && child.parent is! RenderSliverMultiBoxAdaptor) {
    child = child.parent;
  }
  expect(child, isA<RenderBox>());
  final list = child!.parent! as RenderSliverMultiBoxAdaptor;
  var next = list.childAfter(child as RenderBox);
  while (next != null && next.size.height == 0) {
    next = list.childAfter(next);
  }
  if (next != null) expect(_hasText(next), isTrue);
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

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

void main() {
  const reading = [
    '<actions>',
    'Synopsis',
    _synopsis,
    'slot:watchProviders',
    'slot:trailer',
    'Cast',
    'Ada Actor',
    'Crew',
    'slot:moreLikeThis',
    'Collection',
    'Last searched',
    'Previous movie',
    'slot:downloadProgress',
    'slot:requestedInSeerr',
    'File',
    'slot:subtitles',
    'Details',
    'History',
    'Links',
  ];
  for (var i = 0; i < reading.length - 1; i++) {
    final above = reading[i];
    final below = reading[i + 1];
    testWidgets('$above comes above $below', (tester) async {
      await _open(tester);

      final upper = above == '<actions>'
          ? tester.getRect(find.byType(MovieActions)).bottom
          : _top(tester, _named(above));
      expect(upper, lessThanOrEqualTo(_top(tester, _named(below))));
      expect(_named(below), findsOneWidget);
    });
  }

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
      expect(element.size!.height, 0);
      Element? parent;
      element.visitAncestorElements((ancestor) {
        if (ancestor.renderObject == element.renderObject) return true;
        parent = ancestor;
        return false;
      });
      expect(parent!.size!.height, 0);
      _expectContentFollows(element);
    }
    expect(find.text('Synopsis'), findsOneWidget);
    expect(find.text('Cast'), findsOneWidget);
    expect(find.text('File'), findsOneWidget);
    expect(find.text('Links'), findsOneWidget);
  });

  testWidgets('the More button of a long synopsis is at least 48 dp', (
    tester,
  ) async {
    await _open(tester, server: _server(overview: _long));

    final more = find.widgetWithText(TextButton, 'More');
    expect(more, findsOneWidget);
    final size = tester.getSize(more);
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
  });

  testWidgets('a long synopsis expands and collapses', (tester) async {
    await _open(tester, server: _server(overview: _long));

    final text = find.text(_long);
    final collapsed = tester.getSize(text).height;
    final more = find.widgetWithText(TextButton, 'More');
    expect(more, findsOneWidget);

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
