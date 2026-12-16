import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/ui.dart';

import '../widgets/app.dart';

Future<void> _pump(WidgetTester tester, Widget body) =>
    tester.pumpWidget(testApp(body));

void _expectAlone(WidgetTester tester) =>
    expect(() => expectColourNotAlone(tester), throwsA(isA<TestFailure>()));

Future<void> _fails(Future<void> Function() check) async {
  var failed = false;
  try {
    await check();
  } on TestFailure {
    failed = true;
  }
  expect(failed, isTrue, reason: 'the check should have failed');
}

void main() {
  testWidgets('a labelled control of 48 dp with a word passes', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      Column(
        children: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {},
            icon: const Icon(Icons.refresh),
          ),
          const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.red),
              Text('Missing'),
            ],
          ),
        ],
      ),
    );

    await expectAccessible(tester);
    semantics.dispose();
  });

  group('colour as the only meaning', () {
    testWidgets('an icon coloured to mean something, alone, fails', (
      tester,
    ) async {
      await _pump(
        tester,
        const Center(child: Icon(Icons.error_outline, color: Colors.red)),
      );

      _expectAlone(tester);
    });

    testWidgets('colour given by the icon theme counts', (tester) async {
      await _pump(
        tester,
        const Center(
          child: IconTheme(
            data: IconThemeData(color: Colors.red),
            child: Icon(Icons.error_outline),
          ),
        ),
      );

      _expectAlone(tester);
    });

    testWidgets('a text in another row does not name it', (tester) async {
      await _pump(
        tester,
        const Column(
          children: [
            Row(children: [Icon(Icons.error_outline, color: Colors.red)]),
            Row(children: [Text('Something else')]),
          ],
        ),
      );

      _expectAlone(tester);
    });

    testWidgets('a text deep in a sibling does not name it', (tester) async {
      Widget deep(int levels) => levels == 0
          ? const Text('Far')
          : Padding(padding: const EdgeInsets.all(1), child: deep(levels - 1));
      await _pump(
        tester,
        Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            deep(12),
          ],
        ),
      );

      _expectAlone(tester);
    });

    testWidgets('the theme\'s own icon colour is not a meaning', (
      tester,
    ) async {
      await _pump(tester, const Center(child: Icon(Icons.error_outline)));

      expectColourNotAlone(tester);
    });

    testWidgets('a navigation bar names its icons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ArrTheme.light(),
          home: Scaffold(
            bottomNavigationBar: NavigationBar(
              selectedIndex: 0,
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
                NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
              ],
            ),
          ),
        ),
      );

      expectColourNotAlone(tester);
    });

    for (final (name, widget) in <(String, Widget)>[
      (
        'a text beside it',
        const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red),
            Expanded(child: Text('Missing')),
          ],
        ),
      ),
      (
        'a label around it',
        Semantics(
          label: 'Missing',
          child: const Icon(Icons.error_outline, color: Colors.red),
        ),
      ),
      (
        'decoration',
        const ExcludeSemantics(
          child: Icon(Icons.error_outline, color: Colors.red),
        ),
      ),
      (
        'a tile with a title',
        const ListTile(
          leading: Icon(Icons.error_outline, color: Colors.red),
          title: Text('Missing'),
        ),
      ),
      (
        'a label of its own',
        const Icon(Icons.error_outline, color: Colors.red, semanticLabel: 'x'),
      ),
    ]) {
      testWidgets('$name names it', (tester) async {
        await _pump(tester, widget);

        expectColourNotAlone(tester);
      });
    }
  });

  group('colour in a chip or a field needs a real label', () {
    const red = Icon(Icons.error_outline, color: Colors.red);

    for (final (name, bare, labelled) in <(String, Widget, Widget)>[
      (
        'a filter chip',
        FilterChip(label: red, onSelected: (_) {}),
        FilterChip(
          avatar: red,
          label: const Text('Missing'),
          onSelected: (_) {},
        ),
      ),
      (
        'a filter chip with an icon as its label',
        FilterChip(avatar: red, label: red, onSelected: (_) {}),
        FilterChip(
          avatar: red,
          label: const Text('Missing'),
          onSelected: (_) {},
        ),
      ),
      (
        'a choice chip',
        ChoiceChip(label: red, selected: false, onSelected: (_) {}),
        ChoiceChip(
          avatar: red,
          label: const Text('Missing'),
          selected: false,
          onSelected: (_) {},
        ),
      ),
      (
        'an action chip',
        ActionChip(label: red, onPressed: () {}),
        ActionChip(avatar: red, label: const Text('Missing'), onPressed: () {}),
      ),
      (
        'a chip',
        Chip(label: red),
        const Chip(avatar: red, label: Text('Missing')),
      ),
      (
        'a text field',
        const TextField(decoration: InputDecoration(suffixIcon: red)),
        const TextField(
          decoration: InputDecoration(suffixIcon: red, labelText: 'Missing'),
        ),
      ),
      (
        'a text field with only entered text',
        TextField(
          controller: TextEditingController(text: 'typed'),
          decoration: const InputDecoration(prefixIcon: red),
        ),
        const TextField(
          decoration: InputDecoration(prefixIcon: red, hintText: 'Search'),
        ),
      ),
    ]) {
      testWidgets('$name with no label fails', (tester) async {
        await _pump(tester, Center(child: bare));

        _expectAlone(tester);
      });

      testWidgets('$name with a label passes', (tester) async {
        await _pump(tester, Center(child: labelled));

        expectColourNotAlone(tester);
      });
    }

    testWidgets('an icon-only chip beside a labelled one fails', (
      tester,
    ) async {
      await _pump(
        tester,
        Wrap(
          children: [
            FilterChip(
              avatar: red,
              label: const Text('Missing'),
              onSelected: (_) {},
            ),
            FilterChip(avatar: red, label: red, onSelected: (_) {}),
          ],
        ),
      );

      _expectAlone(tester);
    });
  });

  group('what is out of sight', () {
    Widget list() => ListView(
      children: [
        const Text('Header'),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Semantics(
            container: true,
            label: 'Too small',
            button: true,
            child: GestureDetector(
              onTap: () {},
              child: const SizedBox(width: 20, height: 20),
            ),
          ),
        ),
        for (var i = 0; i < 60; i++) Text('Row $i'),
      ],
    );

    testWidgets('a bad control above the fold fails when scrolled past', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      await _pump(tester, list());

      await _fails(() => expectAccessible(tester));
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      await expectAccessible(tester);
      await tester.drag(find.byType(ListView), const Offset(0, 3000));
      await tester.pumpAndSettle();

      await _fails(() => expectAccessibleThroughout(tester));
      semantics.dispose();
    });

    testWidgets('a bad control below the fold fails too', (tester) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      await _pump(
        tester,
        ListView(
          children: [
            for (var i = 0; i < 60; i++) Text('Row $i'),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Semantics(
                container: true,
                label: 'Too small',
                button: true,
                child: GestureDetector(
                  onTap: () {},
                  child: const SizedBox(width: 20, height: 20),
                ),
              ),
            ),
            for (var i = 0; i < 3; i++) Text('After $i'),
          ],
        ),
      );

      await _fails(() => expectAccessibleThroughout(tester));
      semantics.dispose();
    });

    testWidgets('a screen of fine controls passes at every position', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      await _pump(
        tester,
        ListView(
          children: [
            for (var i = 0; i < 60; i++) ListTile(title: Text('Row $i')),
          ],
        ),
      );

      await expectAccessibleThroughout(tester);
      semantics.dispose();
    });
  });

  group('what Flutter\'s guideline looks away from', () {
    Widget row(double height) => Semantics(
      container: true,
      label: 'Edge to edge',
      button: true,
      child: GestureDetector(
        onTap: () {},
        child: SizedBox(height: height),
      ),
    );

    testWidgets('a row 20 dp high and as wide as the screen fails', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      await _pump(tester, ListView(children: [row(20)]));

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await _fails(() => expectAccessibleThroughout(tester));
      semantics.dispose();
    });

    testWidgets('a row of 56 dp passes', (tester) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      await _pump(tester, ListView(children: [row(56)]));

      await expectAccessibleThroughout(tester);
      semantics.dispose();
    });
  });

  group('a screen longer than the pages allow', () {
    Widget list() =>
        ListView(children: [for (var i = 0; i < 400; i++) Text('Row $i')]);

    testWidgets('fails instead of passing for what it did not reach', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      await _pump(tester, list());

      await _fails(() => expectAccessibleThroughout(tester, pages: 3));
      await _fails(() => scrollThrough(tester, pages: 3));
      semantics.dispose();
    });

    testWidgets('passes with pages enough', (tester) async {
      final semantics = tester.ensureSemantics();
      useScreenSize(tester, narrowWidth);
      await _pump(tester, list());

      await expectAccessibleThroughout(tester, pages: 400);
      semantics.dispose();
    });
  });

  group('a theme that does not follow the platform', () {
    testWidgets('fails, as there is no other theme to check', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: ArrTheme.light(),
          home: const Scaffold(body: Text('Only light')),
        ),
      );

      await _fails(() => expectAccessible(tester));
      await expectAccessible(tester, bothThemes: false);
      semantics.dispose();
    });

    testWidgets('fails when the theme mode is forced', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(),
          themeMode: ThemeMode.dark,
          home: const Scaffold(body: Text('Always dark')),
        ),
      );

      await _fails(() => expectAccessible(tester));
      semantics.dispose();
    });
  });

  group('the other theme', () {
    Widget app() => MaterialApp(
      theme: ArrTheme.light(),
      darkTheme: ArrTheme.dark(),
      home: Scaffold(
        body: Builder(
          builder: (context) => Text(
            'Dark on dark',
            style: TextStyle(
              color: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF222222)
                  : const Color(0xFF000000),
            ),
          ),
        ),
      ),
    );

    testWidgets('is checked, and its failure is found', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(app());

      await expectAccessible(tester, bothThemes: false);
      await _fails(() => expectAccessible(tester));
      semantics.dispose();
    });
  });

  group('true black', () {
    Widget app(Color Function(ColorScheme scheme) colour) => MaterialApp(
      theme: ArrTheme.light(),
      darkTheme: ArrTheme.dark(),
      home: Scaffold(
        body: Builder(
          builder: (context) => Text(
            'Grey on black',
            style: TextStyle(color: colour(Theme.of(context).colorScheme)),
          ),
        ),
      ),
    );

    Color onBlack(ColorScheme scheme) =>
        scheme.surface == const Color(0xFF000000)
        ? const Color(0xFF222222)
        : scheme.onSurface;

    testWidgets('is checked, and its failure is found', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(app(onBlack));

      await expectAccessible(tester, bothThemes: false);
      await _fails(() => expectAccessible(tester));
      semantics.dispose();
    });

    testWidgets('leaves the app in the theme it found', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(app((scheme) => scheme.onSurface));

      await expectAccessible(tester);

      final scaffold = find.byType(Scaffold).evaluate().first;
      expect(Theme.of(scaffold).brightness, Brightness.light);
      semantics.dispose();
    });
  });

  testWidgets('a small control without a label fails', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      Align(
        alignment: Alignment.topLeft,
        child: GestureDetector(
          onTap: () {},
          child: const SizedBox(width: 20, height: 20),
        ),
      ),
    );

    await _fails(() => expectAccessible(tester));
    semantics.dispose();
  });

  testWidgets('scrollThrough reaches the end and tolerates no scrolling', (
    tester,
  ) async {
    useScreenSize(tester, narrowWidth);
    await _pump(tester, const Text('fixed'));
    await scrollThrough(tester);

    await _pump(
      tester,
      ListView(children: [for (var i = 0; i < 50; i++) Text('Row $i')]),
    );
    await scrollThrough(tester);

    expect(find.text('Row 0'), findsOneWidget);
  });

  group('text contrast', () {
    const grey = Color(0xFFBBBBBB);

    Widget row(Color colour) => Semantics(
      container: true,
      child: MergeSemantics(
        child: Column(
          children: [
            const Text('A title'),
            Text('A reason it was rejected', style: TextStyle(color: colour)),
          ],
        ),
      ),
    );

    testWidgets('a light grey text in a row of merged semantics fails', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, row(grey));

      await _fails(() => expectAccessible(tester, bothThemes: false));
      semantics.dispose();
    });

    testWidgets('the same row in the colour of the theme passes', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, row(Colors.black87));

      await expectAccessible(tester, bothThemes: false);
      semantics.dispose();
    });

    testWidgets('large text may be lighter than normal text', (tester) async {
      final semantics = tester.ensureSemantics();
      const mid = Color(0xFF858585);
      await _pump(
        tester,
        const Column(
          children: [Text('Large', style: TextStyle(color: mid, fontSize: 24))],
        ),
      );
      await expectAccessible(tester, bothThemes: false);

      await _pump(
        tester,
        const Column(
          children: [Text('Small', style: TextStyle(color: mid, fontSize: 14))],
        ),
      );
      await _fails(() => expectAccessible(tester, bothThemes: false));
      semantics.dispose();
    });

    testWidgets('a grey text of a control that is switched off passes', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(
        tester,
        const Column(
          children: [
            SwitchListTile(
              value: true,
              onChanged: null,
              title: Text('Monitored'),
            ),
          ],
        ),
      );

      await expectAccessible(tester, bothThemes: false);
      semantics.dispose();
    });
  });
}
