library;

import 'dart:async';

import 'package:arr_client/app/navigation/locations.dart';
import 'package:arr_client/features/home/service_mark.dart';
import 'package:arr_client/features/onboarding/empty_home.dart';
import 'package:arr_client/features/onboarding/service_choices.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../../app/support.dart';

class _Module extends FakeModule {
  _Module(
    super.id,
    this.name,
    ModuleCategory category,
    this.color,
    this.kinds,
    this.glyph,
  ) : super(offers: {CapabilityKind.library}, category: category);

  final String name;
  final Color color;
  final List<AuthKind> kinds;
  final IconData glyph;

  @override
  ModuleDescriptor get descriptor => ModuleDescriptor(
    displayName: name,
    icon: glyph,
    accent: color,
    category: category,
    authKinds: kinds,
    apiKeyHeader: const ApiKeyHeader('X-Api-Key'),
    defaultPort: 80,
    minimumVersion: '1',
    testedVersion: '1',
  );
}

final _films = _Module(
  'films',
  'Filmbox',
  ModuleCategory.movies,
  const Color(0xFFE5A00D),
  const [AuthKind.apiKey],
  Icons.movie,
);
final _shows = _Module(
  'shows',
  'Showbox',
  ModuleCategory.series,
  const Color(0xFF35C5F4),
  const [AuthKind.apiKey],
  Icons.tv,
);
final _tunes = _Module(
  'tunes',
  'Tunebox',
  ModuleCategory.music,
  const Color(0xFF0B5F3C),
  const [AuthKind.apiKey],
  Icons.music_note,
);
final _pull = _Module(
  'pull',
  'Pullbox',
  ModuleCategory.downloadClient,
  const Color(0xFF2F67BA),
  const [AuthKind.apiKey, AuthKind.userPassword],
  Icons.download,
);
final _asks = _Module(
  'asks',
  'Askbox',
  ModuleCategory.requests,
  const Color(0xFF8B5CF6),
  const [AuthKind.userPassword],
  Icons.inbox,
);
final _subs = _Module(
  'subs',
  'Subbox',
  ModuleCategory.subtitles,
  const Color(0xFF8E24AA),
  const [AuthKind.apiKey],
  Icons.subtitles,
);
final _finds = _Module(
  'finds',
  'Findbox',
  ModuleCategory.indexers,
  const Color(0xFFEF6C00),
  const [AuthKind.none],
  Icons.search,
);

final _all = [_films, _shows, _tunes, _pull, _asks, _subs, _finds];

final strings = lookupAppLocalizations(const Locale('en'));

Future<TestApp> _open(
  WidgetTester tester, {
  Size size = const Size(400, 800),
  double scale = 1,
  bool trueBlack = false,
  List<_Module>? modules,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  if (trueBlack) {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }
  final app = await TestApp.start(tester, modules: modules ?? _all);
  if (trueBlack) await app.services.preferences.setTrueBlack(true);
  await app.pump(tester);
  return app;
}

void _expectTrueBlack(WidgetTester tester) {
  final scaffolds = find.byType(Scaffold);
  expect(scaffolds, findsWidgets);
  for (final element in scaffolds.evaluate()) {
    final scaffold = element.widget as Scaffold;
    expect(
      scaffold.backgroundColor ?? Theme.of(element).scaffoldBackgroundColor,
      const Color(0xFF000000),
    );
  }
}

Future<void> _picker(WidgetTester tester) async {
  unawaited(
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .push(addInstanceLocation),
  );
  await tester.pumpAndSettle();
}

Finder _card(String name) => find.widgetWithText(ServiceChoiceCard, name).last;

Finder _markIn(Finder card) =>
    find.descendant(of: card, matching: find.byType(ServiceMark));

void main() {
  testWidgets('shows each service as its mark, name, purpose and what the '
      'form asks for, under its group', (tester) async {
    final app = await _open(tester);
    await _picker(tester);

    for (final module in _all) {
      final descriptor = module.descriptor;
      final card = _card(descriptor.displayName);
      expect(card, findsOneWidget, reason: module.id);
      final mark = tester.widget<ServiceMark>(_markIn(card));
      expect(mark.descriptor?.displayName, descriptor.displayName);
      expect(mark.descriptor?.accent, descriptor.accent);
      final box = tester.widget<Container>(
        find.descendant(of: _markIn(card), matching: find.byType(Container)),
      );
      expect((box.decoration! as BoxDecoration).color, descriptor.accent);
      expect(
        find.descendant(of: card, matching: find.text(descriptor.displayName)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.text(servicePurpose(strings, descriptor.category)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.text(serviceNeeds(strings, descriptor)),
        ),
        findsOneWidget,
      );
    }
    final headings = [
      'Library',
      'Downloads',
      'Requests',
      'Subtitles',
      'Indexers',
    ];
    final tops = [
      for (final heading in headings)
        tester.getTopLeft(find.text(heading).first).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(
      tester.getTopLeft(find.text('Library')).dy,
      lessThan(tester.getTopLeft(_card('Filmbox')).dy),
    );
    expect(
      tester.getTopLeft(_card('Tunebox')).dy,
      lessThan(tester.getTopLeft(find.text('Downloads').first).dy),
    );
    expect(
      tester.getTopLeft(find.text('Downloads').first).dy,
      lessThan(tester.getTopLeft(_card('Pullbox')).dy),
    );
    await app.stop(tester);
  });

  test('says what the form asks for from the sign-in kinds', () {
    ModuleDescriptor with_(List<AuthKind> kinds) => ModuleDescriptor(
      displayName: 'x',
      icon: Icons.dns,
      category: ModuleCategory.movies,
      authKinds: kinds,
      defaultPort: 1,
      minimumVersion: '1',
      testedVersion: '1',
    );
    expect(
      serviceNeeds(strings, with_(const [AuthKind.apiKey])),
      'Asks for its address and API key.',
    );
    expect(
      serviceNeeds(strings, with_(const [AuthKind.userPassword])),
      'Asks for its address and a sign-in.',
    );
    expect(
      serviceNeeds(strings, with_(const [AuthKind.quickConnect])),
      'Asks for its address and a sign-in.',
    );
    expect(
      serviceNeeds(
        strings,
        with_(const [AuthKind.apiKey, AuthKind.userPassword]),
      ),
      'Asks for its address and an API key or a sign-in.',
    );
    expect(
      serviceNeeds(strings, with_(const [AuthKind.none])),
      'Asks for its address.',
    );
  });

  testWidgets('opens the form of the service that was tapped', (tester) async {
    for (final module in _all) {
      final app = await _open(tester);
      await _picker(tester);
      final card = _card(module.name);
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(AppBar, 'Add ${module.name}'),
        findsOneWidget,
        reason: module.id,
      );
      await app.stop(tester);
    }
  });

  testWidgets('opens the form of the tapped service from the empty Home', (
    tester,
  ) async {
    final app = await _open(tester);

    expect(find.text('Subbox'), findsOneWidget);
    expect(find.text('Library'), findsNothing);
    await tester.tap(_card('Subbox'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Add Subbox'), findsOneWidget);
    await app.stop(tester);
  });

  testWidgets('the first screen of the empty Home at 320x640 welcomes and '
      'shows the first row of logos with no Add service button', (
    tester,
  ) async {
    final app = await _open(tester, size: const Size(320, 640));

    expect(find.text(strings.emptyHomeTitle), findsOneWidget);
    expect(find.text(strings.emptyHomeLead), findsOneWidget);
    expect(find.text('Add service'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    final viewport = tester.getRect(find.byType(EmptyHome));
    for (final name in ['Filmbox', 'Showbox']) {
      final card = tester.getRect(_card(name));
      expect(card.top, greaterThanOrEqualTo(viewport.top), reason: name);
      expect(card.bottom, lessThanOrEqualTo(viewport.bottom), reason: name);
    }
    expect(
      tester.getTopLeft(find.text(strings.emptyHomeTitle)).dy,
      lessThan(tester.getTopLeft(find.text(strings.emptyHomeLead)).dy),
    );
    expect(
      tester.getBottomLeft(find.text(strings.emptyHomeLead)).dy,
      lessThan(tester.getTopLeft(_card('Filmbox')).dy),
    );
    await app.stop(tester);
  });

  testWidgets('the empty Home keeps installer words for the add form', (
    tester,
  ) async {
    final app = await _open(tester, size: const Size(320, 640));

    expect(find.textContaining('API key'), findsNothing);
    expect(find.textContaining('address'), findsNothing);
    expect(find.textContaining('sign-in'), findsNothing);
    expect(find.textContaining('No services yet'), findsNothing);
    await app.stop(tester);
  });

  testWidgets('the empty Home says its welcome in these words', (tester) async {
    final app = await _open(tester, size: const Size(320, 640));

    expect(find.text('Welcome'), findsOneWidget);
    expect(
      find.text(
        'See what is on tonight, find something new and request it. '
        'Choose a service to start.',
      ),
      findsOneWidget,
    );
    await app.stop(tester);
  });

  testWidgets('a logo on the empty Home goes to the add form of its own '
      'service', (tester) async {
    for (final module in [_films, _asks]) {
      final app = await _open(tester, size: const Size(320, 640));
      await tester.ensureVisible(_card(module.name));
      await tester.pumpAndSettle();
      await tester.tap(_card(module.name));
      await tester.pumpAndSettle();

      final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
      expect(
        router.routerDelegate.currentConfiguration.last.matchedLocation,
        addServiceFormLocation(module.id),
      );
      await app.stop(tester);
    }
  });

  testWidgets('the welcome heading is a heading for TalkBack', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = await _open(tester, size: const Size(320, 640));

    final data = tester
        .getSemantics(find.text(strings.emptyHomeTitle))
        .getSemanticsData();
    expect(data.flagsCollection.isHeader, isTrue);
    expect(data.label, strings.emptyHomeTitle);
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('at 300% text the empty Home scrolls, keeps the heading on top '
      'and opens the form of a logo reached by scrolling', (tester) async {
    final app = await _open(tester, size: const Size(320, 640), scale: 3);

    final scrollable = find
        .descendant(
          of: find.byType(EmptyHome),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));
    expect(find.text(strings.emptyHomeTitle), findsOneWidget);
    expect(find.text('Add service'), findsNothing);
    await tester.scrollUntilVisible(
      _card('Findbox'),
      100,
      scrollable: scrollable,
    );
    expect(position.pixels, greaterThan(0));
    await tester.tap(_card('Findbox'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Add Findbox'), findsOneWidget);
    await app.stop(tester);
  });

  for (final scale in [1.0, 1.5, 2.0, 2.5, 3.0]) {
    for (final mode in ['light', 'dark', 'true black']) {
      testWidgets('every logo on the empty Home is at least 48 dp at '
          '${scale * 100}% text in $mode', (tester) async {
        final app = await _open(
          tester,
          size: const Size(320, 640),
          scale: scale,
          trueBlack: mode == 'true black',
        );
        if (mode == 'dark') {
          tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          await tester.pumpAndSettle();
        }
        if (mode == 'true black') _expectTrueBlack(tester);

        final scrollable = find
            .descendant(
              of: find.byType(EmptyHome),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final module in _all) {
          await tester.scrollUntilVisible(
            _card(module.name),
            100,
            scrollable: scrollable,
          );
          final size = tester.getSize(_card(module.name));
          expect(size.height, greaterThanOrEqualTo(48), reason: module.id);
          expect(size.width, greaterThanOrEqualTo(48), reason: module.id);
          expect(
            tester.getRect(_card(module.name)).right,
            lessThanOrEqualTo(320),
            reason: module.id,
          );
        }
        expect(tester.takeException(), isNull);
        await app.stop(tester);
      });
    }
  }

  testWidgets('reads each card as one button with name, category and what it '
      'needs', (tester) async {
    final semantics = tester.ensureSemantics();
    final app = await _open(tester);
    await _picker(tester);

    for (final module in _all) {
      final descriptor = module.descriptor;
      final node = tester.getSemantics(_card(descriptor.displayName));
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue, reason: module.id);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(
        data.label,
        strings.pickerChoiceLabel(
          descriptor.displayName,
          descriptor.category.label,
          servicePurpose(strings, descriptor.category),
          serviceNeeds(strings, descriptor),
        ),
      );
    }
    semantics.dispose();
    await app.stop(tester);
  });

  testWidgets('every card is at least 48 dp high and wide', (tester) async {
    final app = await _open(tester, size: const Size(320, 640));
    await _picker(tester);

    for (final module in _all) {
      final size = tester.getSize(_card(module.name));
      expect(size.height, greaterThanOrEqualTo(48), reason: module.id);
      expect(size.width, greaterThanOrEqualTo(48), reason: module.id);
    }
    await app.stop(tester);
  });

  testWidgets('sits in columns by width and in one column from 150% text', (
    tester,
  ) async {
    var app = await _open(tester, size: const Size(900, 800));
    await _picker(tester);
    expect(
      tester.getTopLeft(_card('Filmbox')).dy,
      tester.getTopLeft(_card('Showbox')).dy,
    );
    expect(
      tester.getTopLeft(_card('Showbox')).dx,
      greaterThan(tester.getTopLeft(_card('Filmbox')).dx),
    );
    await app.stop(tester);

    app = await _open(tester, size: const Size(900, 800), scale: 1.5);
    await _picker(tester);
    expect(
      tester.getTopLeft(_card('Showbox')).dx,
      tester.getTopLeft(_card('Filmbox')).dx,
    );
    expect(
      tester.getTopLeft(_card('Showbox')).dy,
      greaterThan(tester.getTopLeft(_card('Filmbox')).dy),
    );
    await app.stop(tester);
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final trueBlack in [false, true]) {
      testWidgets(
        'the picker and the empty Home fit 320 dp at ${scale * 100}% text'
        '${trueBlack ? ', in true black' : ''}',
        (tester) async {
          final semantics = tester.ensureSemantics();
          final app = await _open(
            tester,
            size: const Size(320, 640),
            scale: scale,
            trueBlack: trueBlack,
          );

          if (trueBlack) _expectTrueBlack(tester);
          await expectAccessibleThroughout(
            tester,
            bothThemes: !trueBlack,
            pages: 80,
          );
          await _picker(tester);
          expect(find.text('Filmbox'), findsOneWidget);
          if (trueBlack) _expectTrueBlack(tester);
          await expectAccessibleThroughout(
            tester,
            bothThemes: !trueBlack,
            pages: 80,
          );
          semantics.dispose();
          await app.stop(tester);
        },
      );
    }
  }

  testWidgets('the Services list shows the mark of a service and a neutral '
      'one for a type the build lacks', (tester) async {
    final app = await _open(tester, modules: [_films, _shows]);
    await app.add(_films, 'Living room');
    final gone = await app.add(_shows, 'Gone');
    await app.services.database.customStatement(
      "UPDATE instances SET service_type = 'unknown' WHERE id = ?",
      [gone],
    );
    app.services.database.markTablesUpdated(app.services.database.allTables);
    await app.services.registry.refresh();
    await tester.pumpAndSettle();
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();

    final known = tester.widget<ServiceMark>(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Living room'),
        matching: find.byType(ServiceMark),
      ),
    );
    expect(known.descriptor?.displayName, 'Filmbox');
    expect(known.descriptor?.accent, _films.color);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Living room'),
        matching: find.text('Filmbox'),
      ),
      findsOneWidget,
    );
    final lacking = tester.widget<ServiceMark>(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Gone'),
        matching: find.byType(ServiceMark),
      ),
    );
    expect(lacking.descriptor, isNull);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Gone'),
        matching: find.text('Not supported by this version'),
      ),
      findsOneWidget,
    );
    await app.stop(tester);
  });
}
