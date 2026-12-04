import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../widgets/app.dart';

const _phone = Size(400, 800);
const _tablet = Size(900, 700);

/// A list of two items, with a selection of its own, that opens each beside
/// itself where there is room and as a page otherwise.
class _List extends StatefulWidget {
  const _List();

  @override
  State<_List> createState() => _ListState();
}

class _ListState extends State<_List> {
  var _selecting = false;

  @override
  Widget build(BuildContext context) {
    final panes = ListDetail.of(context);
    _split = panes?.isSplit;
    return ListBack(
      active: _selecting,
      onBack: () => setState(() => _selecting = false),
      child: Material(
        child: ListView(
          children: [
            const TextField(decoration: InputDecoration(labelText: 'Filter')),
            TextButton(
              onPressed: () => setState(() => _selecting = true),
              child: Text(_selecting ? 'Selecting' : 'Select'),
            ),
            for (final id in [1, 2])
              ListTile(
                title: Text('Item $id'),
                selected: panes?.shown == id,
                onTap: () {
                  final item = PaneItem(id: id, builder: (_) => _Detail(id));
                  if (!panes!.show(item)) {
                    unawaited(
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => _Detail(id)),
                      ),
                    );
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Whether [_List] was last told that a detail is beside it.
bool? _split;

/// What [_Detail] screens were last told about being covered.
final _current = <int, bool>{};

class _Detail extends StatelessWidget {
  const _Detail(this.id);

  final int id;

  @override
  Widget build(BuildContext context) => RouteCurrentListener(
    onChanged: (current) => _current[id] = current,
    child: Scaffold(
      appBar: AppBar(
        title: Text('Detail $id'),
        actions: [
          PopupMenuButton<int>(
            tooltip: 'Menu',
            itemBuilder: (_) => [
              const PopupMenuItem(value: 1, child: Text('Entry')),
            ],
          ),
        ],
      ),
      body: const TextField(decoration: InputDecoration(labelText: 'Note')),
    ),
  );
}

void _size(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// What has the keyboard's focus.
Element? _focus() => FocusManager.instance.primaryFocus?.context as Element?;

/// What the system was last told about who handles back.
List<bool> _recordBackHandling(WidgetTester tester) {
  final told = <bool>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
        told.add(call.arguments as bool);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  // Only an app on screen tells it.
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  return told;
}

Future<void> _pump(
  WidgetTester tester, {
  Size size = _tablet,
  double textScale = 1,
  bool Function(Object id)? keeps,
  Object? resetOn,
}) async {
  _size(tester, size);
  await tester.pumpWidget(
    testApp(
      ListDetailLayout(
        keeps: keeps,
        resetOn: resetOn,
        placeholder: const Text('Nothing chosen'),
        list: const _List(),
      ),
      textScale: textScale,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

Future<void> _backGesture(WidgetTester tester) async {
  Future<void> send(String method, [Map<String, Object?>? arguments]) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/backgesture',
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(method, arguments),
      ),
      (_) {},
    );
    await tester.pump();
  }

  await send('startBackGesture', {
    'touchOffset': <double>[5, 300],
    'progress': 0.0,
    'swipeEdge': 0,
  });
  await send('updateBackGestureProgress', {
    'touchOffset': <double>[200, 300],
    'progress': 0.9,
    'swipeEdge': 0,
  });
  await send('commitBackGesture');
  await tester.pumpAndSettle();
}

void main() {
  setUp(_current.clear);

  testWidgets('shows the detail beside the list', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(find.text('Nothing chosen'), findsOneWidget);

    await _tap(tester, 'Item 1');

    expect(find.text('Detail 1'), findsOneWidget);
    expect(find.text('Nothing chosen'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Detail 1')).dx,
      greaterThan(tester.getTopRight(find.text('Item 1')).dx),
    );
    // A screen reader reaches both.
    expect(find.semantics.byLabel('Item 2'), findsOne);
    expect(find.semantics.byLabel('Detail 1'), findsOne);

    await _tap(tester, 'Item 2');
    expect(find.text('Detail 2'), findsOneWidget);
    expect(find.text('Detail 1'), findsNothing);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('narrower, an item opens as a page', (tester) async {
    await _pump(tester);
    expect(_split, isTrue);
    await _pump(tester, size: _phone);
    expect(_split, isFalse);
    expect(find.text('Nothing chosen'), findsNothing);

    await _tap(tester, 'Item 1');

    expect(find.text('Detail 1'), findsOneWidget);
    expect(find.text('Item 1'), findsNothing);
    await _back(tester);
    expect(find.text('Item 1'), findsOneWidget);
  });

  testWidgets('the app bar and back close the detail', (tester) async {
    await _pump(tester);
    await _tap(tester, 'Item 1');

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Nothing chosen'), findsOneWidget);

    await _tap(tester, 'Item 1');
    await _back(tester);
    expect(find.text('Nothing chosen'), findsOneWidget);
    expect(find.text('Item 1'), findsOneWidget);
  });

  testWidgets('turning the device keeps both', (tester) async {
    await _pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Filter'), 'abc');
    await _tap(tester, 'Item 1');
    await tester.enterText(find.widgetWithText(TextField, 'Note'), 'xyz');

    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();

    // The detail takes the list's place.
    expect(find.text('Detail 1'), findsOneWidget);
    expect(find.text('xyz'), findsOneWidget);
    expect(find.text('Item 1'), findsNothing);
    expect(tester.getSize(find.byType(AppBar)).width, _phone.width);

    tester.view.physicalSize = _tablet;
    await tester.pumpAndSettle();

    expect(find.text('abc'), findsOneWidget);
    expect(find.text('xyz'), findsOneWidget);

    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();
    await _back(tester);

    expect(find.text('abc'), findsOneWidget);
    expect(find.text('Detail 1'), findsNothing);
  });

  testWidgets('back leaves the selection before the detail', (tester) async {
    await _pump(tester);
    await _tap(tester, 'Item 1');
    await _tap(tester, 'Select');

    await _back(tester);

    expect(find.text('Select'), findsOneWidget);
    expect(find.text('Detail 1'), findsOneWidget);
    await _back(tester);
    expect(find.text('Detail 1'), findsNothing);
  });

  testWidgets('back from a detail in front leaves a hidden selection', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, 'Item 1');
    await _tap(tester, 'Select');
    tester.view.physicalSize = _phone;
    await tester.pumpAndSettle();

    await _back(tester);

    expect(find.text('Detail 1'), findsNothing);
    expect(find.text('Selecting'), findsOneWidget);
    await _back(tester);
    expect(find.text('Select'), findsOneWidget);
  });

  testWidgets('a page above covers the detail, which stays', (tester) async {
    final told = _recordBackHandling(tester);
    await _pump(tester);
    await _tap(tester, 'Item 1');
    expect(told.last, isTrue);
    expect(_current[1], isTrue);

    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .push(MaterialPageRoute<void>(builder: (_) => const _Detail(2))),
    );
    await tester.pumpAndSettle();
    expect(_current[1], isFalse);

    // A predictive back gesture pops the page, not what it covers.
    await _backGesture(tester);

    expect(find.text('Detail 2'), findsNothing);
    expect(find.text('Detail 1'), findsOneWidget);
    expect(_current[1], isTrue);
    // The next back is still the app's to handle.
    expect(told.last, isTrue);

    await _back(tester);
    expect(find.text('Detail 1'), findsNothing);
    expect(told.last, isFalse);
  });

  testWidgets('a back gesture closes the detail', (tester) async {
    await _pump(tester);
    await _tap(tester, 'Item 1');

    await _backGesture(tester);

    expect(find.text('Nothing chosen'), findsOneWidget);
  });

  testWidgets('Tab moves on with nothing chosen', (tester) async {
    await _pump(tester);

    final reached = <Element>{};
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      reached.add(_focus()!);
    }

    // The filter, the button and both items.
    expect(reached, hasLength(4));
  });

  testWidgets('Tab moves on after a detail that had the focus is closed', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, 'Item 1');
    await tester.tap(find.widgetWithText(TextField, 'Note'));
    await tester.pumpAndSettle();

    await _back(tester);

    final reached = <Element>{};
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      reached.add(_focus()!);
    }
    expect(reached, hasLength(4));
  });

  testWidgets('widening and choosing leave the focus where it is', (
    tester,
  ) async {
    await _pump(tester, size: _phone);
    await tester.tap(find.widgetWithText(TextField, 'Filter'));
    await tester.pumpAndSettle();
    final filter = _focus();
    expect(tester.testTextInput.isVisible, isTrue);

    tester.view.physicalSize = _tablet;
    await tester.pumpAndSettle();

    expect(find.text('Nothing chosen'), findsOneWidget);
    expect(_focus(), filter);
    expect(tester.testTextInput.isVisible, isTrue);
    await _tap(tester, 'Item 1');
    expect(_focus(), filter);
  });

  testWidgets('a menu of the detail takes the focus', (tester) async {
    await _pump(tester);
    await _tap(tester, 'Item 1');

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    // Chosen by keyboard, which closes it.
    expect(find.text('Entry'), findsNothing);
    expect(find.text('Detail 1'), findsOneWidget);
  });

  testWidgets('what can no longer be shown is closed', (tester) async {
    await _pump(tester, keeps: (_) => true);
    await _tap(tester, 'Item 1');

    await _pump(tester, keeps: (id) => id != 1);

    expect(find.text('Nothing chosen'), findsOneWidget);
  });

  testWidgets('a reset closes the detail', (tester) async {
    await _pump(tester, resetOn: 1);
    await _tap(tester, 'Item 1');
    await _pump(tester, resetOn: 1);
    expect(find.text('Detail 1'), findsOneWidget);

    await _pump(tester, resetOn: 2);

    expect(find.text('Nothing chosen'), findsOneWidget);
  });

  Future<void> say(WidgetTester tester) async {
    ScaffoldMessenger.of(tester.element(find.text('Detail 1')))
        .showSnackBar(const SnackBar(content: Text('About item 1')));
    await tester.pumpAndSettle();
    expect(find.text('About item 1'), findsOneWidget);
  }

  testWidgets('what the detail said goes when it is reset', (tester) async {
    await _pump(tester, resetOn: 1);
    await _tap(tester, 'Item 1');
    await say(tester);

    await _pump(tester, resetOn: 2);

    expect(find.text('About item 1'), findsNothing);
  });

  testWidgets('what the detail said goes when it can no longer be shown', (
    tester,
  ) async {
    await _pump(tester, keeps: (_) => true);
    await _tap(tester, 'Item 1');
    await say(tester);

    await _pump(tester, keeps: (id) => id != 1);

    expect(find.text('About item 1'), findsNothing);
  });

  testWidgets('600 dp beside a rail holds two panes at normal text', (
    tester,
  ) async {
    await _pump(tester, size: const Size(520, 400));
    expect(find.text('Nothing chosen'), findsOneWidget);

    await _pump(tester, size: const Size(519, 400));
    expect(find.text('Nothing chosen'), findsNothing);

    // Larger text needs more.
    await _pump(tester, size: const Size(700, 400), textScale: 2);
    expect(find.text('Nothing chosen'), findsNothing);
    await _pump(tester, size: const Size(800, 400), textScale: 2);
    expect(find.text('Nothing chosen'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
