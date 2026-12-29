import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:readarr/src/screens/readarr_actions.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

class _Server extends FakeReadarr {
  final files = Completer<void>();
  var holdFiles = false;
  var failFiles = false;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    if (request.method == HttpMethod.get && request.path == 'api/v1/bookfile') {
      if (holdFiles) await files.future;
      if (failFiles) return FakeReadarr.body('', status: 500);
    }
    return super.send(request);
  }
}

const _line = '1 file below the quality cutoff';

void main() {
  late _Server server;
  late Screens screens;

  setUp(() {
    server = _Server()..command = record(commandFixtures['BookSearch']!);
    screens = Screens(server: server);
  });

  Future<void> open(WidgetTester tester, {double textScale = 1}) =>
      screens.open(
        tester,
        const ModuleRoute(instanceId: instanceId, path: 'readarr/books/10'),
        textScale: textScale,
      );

  void size(WidgetTester tester, [Size size = const Size(400, 6000)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Finder button() => find.widgetWithText(TextButton, 'Search for upgrades');

  List<Map<String, Object?>> filesOf10() => [
    for (final file in server.bookFiles)
      if (file['bookId'] == 10) file,
  ];

  testWidgets('says how many files are below the cutoff, in orange with an '
      'icon, and keeps the state', (tester) async {
    size(tester);
    final handle = tester.ensureSemantics();
    await open(tester);

    expect(filesOf10().single['qualityCutoffNotMet'], isTrue);
    expect(find.text(_line), findsOneWidget);
    expect(find.byIcon(Icons.arrow_circle_up), findsOneWidget);
    expect(find.bySemanticsLabel(_line), findsOneWidget);
    final book = server.books.firstWhere((book) => book['id'] == 10);
    final author = server.authors.firstWhere(
      (author) => author['id'] == book['authorId'],
    );
    expect(
      find.bySemanticsLabel(
        'Search for upgrades, ${author['authorName']} - ${book['title']}',
      ),
      findsOneWidget,
    );
    final tone = ItemState.needsAttention.tone(
      tester.element(find.text(_line)),
    );
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(of: find.text(_line), matching: find.byType(DecoratedBox))
          .first,
    );
    expect((box.decoration as BoxDecoration).color, tone.container);
    handle.dispose();
  });

  testWidgets('counts the files below the cutoff', (tester) async {
    size(tester);
    final copy = {
      ...filesOf10().single,
      'id': 9999,
      'path': '/redacted/x.epub',
    };
    server.bookFiles.add(copy);
    await open(tester);

    expect(find.text('2 files below the quality cutoff'), findsOneWidget);
  });

  testWidgets('says nothing when every file reaches the cutoff', (
    tester,
  ) async {
    size(tester);
    filesOf10().single['qualityCutoffNotMet'] = false;
    await open(tester);

    expect(find.textContaining('below the quality cutoff'), findsNothing);
    expect(button(), findsNothing);
  });

  testWidgets('says nothing while the files are not read', (tester) async {
    size(tester);
    server.holdFiles = true;
    await screens.open(
      tester,
      const ModuleRoute(instanceId: instanceId, path: 'readarr/books/10'),
      settle: false,
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('below the quality cutoff'), findsNothing);
    expect(button(), findsNothing);
    server.files.complete();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text(_line), findsOneWidget);
  });

  testWidgets('says nothing when the files could not be read', (tester) async {
    size(tester);
    server.failFiles = true;
    await open(tester);

    expect(find.textContaining('below the quality cutoff'), findsNothing);
    expect(button(), findsNothing);
  });

  testWidgets('the button starts the book search, once', (tester) async {
    size(tester);
    await open(tester);

    await tester.tap(button());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(server.writes, hasLength(1));
    expect(sentBody(server.writes.single), {
      'name': 'BookSearch',
      'bookIds': [10],
    });
    expect(server.writes.single.path, 'api/v1/command');
  });

  testWidgets('claims nothing, and sends nothing, while offline', (
    tester,
  ) async {
    size(tester);
    await open(tester);
    await screens.back(tester);
    server.goOffline();
    await open(tester);

    final search = find.byType(TextButton).evaluate().isEmpty
        ? null
        : tester.widgetList<TextButton>(button()).firstOrNull;
    expect(search?.onPressed, isNull);
    expect(server.writes, isEmpty);
  });

  testWidgets('the book page builds its files lazily', (tester) async {
    size(tester, const Size(400, 500));
    final extra = [
      for (var i = 0; i < 12; i++)
        {
          ...filesOf10().single,
          'id': 9000 + i,
          'path': '/redacted/file-${i.toString().padLeft(2, '0')}.epub',
        },
    ];
    server.bookFiles.addAll(extra);
    await open(tester);

    final last = find.textContaining('file-11', skipOffstage: false);
    expect(last, findsNothing);
    final page = find
        .byWidgetPredicate(
          (widget) => widget is Scrollable && widget.axis == Axis.vertical,
        )
        .first;
    await tester.scrollUntilVisible(
      find.byType(BookUpgradeLine),
      200,
      scrollable: page,
    );
    expect(find.byType(BookUpgradeLine, skipOffstage: false), findsOneWidget);
    for (var i = 0; i < 80 && last.evaluate().isEmpty; i++) {
      await tester.drag(page, const Offset(0, -250));
      await tester.pumpAndSettle();
    }
    expect(last, findsOneWidget);
    expect(find.byType(BookUpgradeLine, skipOffstage: false), findsNothing);
  });

  for (final trueBlack in [false, true]) {
    testWidgets('the line is accessible at 320 dp and twice the text'
        '${trueBlack ? ', in true black' : ''}', (tester) async {
      size(tester, const Size(narrowWidth, 640));
      final handle = tester.ensureSemantics();
      if (trueBlack) {
        screens
          ..theme = ArrTheme.dark(trueBlack: true)
          ..darkTheme = ArrTheme.dark(trueBlack: true);
      }
      await open(tester, textScale: largestTextScale);

      await expectAccessibleThroughout(
        tester,
        scrollable: find.byType(Scrollable).first,
        bothThemes: !trueBlack,
        pages: 120,
      );
      await scrollTo(tester, find.text(_line));
      expect(find.text(_line), findsOneWidget);
      handle.dispose();
    });
  }

  for (var step = 0; step <= 8; step++) {
    final scale = 1 + step * 0.25;
    testWidgets('the line wraps and its button is 48 dp at ${scale}x text', (
      tester,
    ) async {
      size(tester, const Size(narrowWidth, 640));
      await open(tester, textScale: scale);

      await scrollTo(tester, find.text(_line));
      expect(
        tester.getSize(find.text(_line)).width,
        lessThanOrEqualTo(narrowWidth),
      );
      await scrollTo(tester, button());
      expect(tester.takeException(), isNull);
      expect(tester.getSize(button()).height, greaterThanOrEqualTo(48));
    });
  }

  testWidgets('the line is accessible at 300% text', (tester) async {
    size(tester, const Size(narrowWidth, 640));
    final handle = tester.ensureSemantics();
    await open(tester, textScale: 3);

    await expectAccessibleThroughout(
      tester,
      scrollable: find.byType(Scrollable).first,
      pages: 160,
    );
    handle.dispose();
  });
}
