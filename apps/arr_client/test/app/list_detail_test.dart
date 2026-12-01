/// List and detail beside each other on a wide screen
/// (contracts/navigation.md, spec story 13, scenario 4).
library;

import 'package:arr_client/app/background/notification_target.dart';
import 'package:arr_client/features/activity/queue/queue_details_screen.dart';
import 'package:arr_client/features/library/library_tiles.dart';
import 'package:arr_client/features/library/manage/selection_bar.dart';
import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/activity/queue/support.dart';
import 'background/support.dart';
import 'fake_library.dart';
import 'navigation_test.dart' show usePhone;
import 'support.dart';

const _phone = Size(400, 800);
const _tablet = Size(1000, 700);

/// A film as the library lists it.
Movie _film(String instanceId, int id) => Movie(
  ref: ItemRef(instanceId: instanceId, kind: MediaKind.movie, remoteId: id),
  title: 'Film $id',
  sortTitle: 'film $id',
  monitored: true,
  state: ItemState.downloaded,
);

/// A service whose instances have a queue and, each its own, a library.
class _Module extends QueueModule {
  _Module() : super(library: FakeLibrary());

  /// By the instance's name.
  final libraries = <String, FakeLibrary>{};

  FakeLibrary libraryOf(String name) =>
      libraries.putIfAbsent(name, FakeLibrary.new);

  @override
  T? capability<T extends Capability>(InstanceContext context) =>
      T == LibraryProvider
      ? libraryOf(context.instance.name) as T
      : super.capability<T>(context);
}

late TestApp _app;
late FakeNotifications _notifications;
late _Module _module;
late String _id;

/// Saves a service called [name] with two films.
Future<String> _add(String name) async {
  final id = await _app.add(_module, name);
  _module.libraryOf(name)
    ..items = [_film(id, 1), _film(id, 2)]
    ..route = (ref) => ModuleRoute(
      instanceId: ref.instanceId,
      path: 'films/items/${ref.remoteId}',
      query: const {'from': 'list'},
    );
  return id;
}

/// Starts an app with one service that has two films and one queue entry.
Future<void> _start(WidgetTester tester, [Size size = _tablet]) async {
  usePhone(tester, size);
  _notifications = FakeNotifications();
  _module = _Module();
  _app = await TestApp.start(
    tester,
    modules: [_module],
    notifications: _notifications,
  );
  _id = await _add('Films');
  _module.of('Films').items = [entry(5, 'Queued.Release')];
  await _app.pump(tester);
}

/// What the screen of film [id] shows.
Finder _screenOf(int id) => find.text('Films item $id list');

Future<void> _choose(WidgetTester tester, String destination) async {
  final navigation = find.byType(NavigationRail).evaluate().isNotEmpty
      ? find.byType(NavigationRail)
      : find.byType(NavigationBar);
  await tester.tap(
    find.descendant(of: navigation, matching: find.text(destination)),
  );
  await step(tester);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await step(tester);
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await step(tester);
}

Future<void> _resize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  await step(tester);
}

/// Whether the keyboard's focus is on or inside one of what [finder] finds.
bool _focused(Finder finder) {
  final focused = FocusManager.instance.primaryFocus?.context as Element?;
  if (focused == null) return false;
  final targets = finder.evaluate().toSet();
  var inside = targets.contains(focused);
  focused.visitAncestorElements((ancestor) {
    inside = inside || targets.contains(ancestor);
    return !inside;
  });
  return inside;
}

/// The names of [places] that the focus reaches by pressing Tab.
Future<Set<String>> _tabThrough(
  WidgetTester tester,
  Map<String, Finder> places,
) async {
  final reached = <String>{};
  for (var i = 0; i < 40; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    for (final MapEntry(key: name, value: finder) in places.entries) {
      if (_focused(finder)) reached.add(name);
    }
  }
  return reached;
}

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
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  return told;
}

void main() {
  testWidgets('a film opens beside the library, and back closes it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _start(tester);
    await _choose(tester, 'Library');
    expect(find.text('Choose an item to see its details'), findsOneWidget);

    await _tap(tester, find.text('Film 1'));

    expect(_screenOf(1), findsOneWidget);
    expect(find.text('Film 2'), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Film 1,'))),
      isSemantics(isSelected: true),
    );

    await _tap(tester, find.text('Film 2'));
    expect(_screenOf(2), findsOneWidget);
    expect(_screenOf(1), findsNothing);

    await _back(tester);
    expect(_screenOf(2), findsNothing);
    expect(find.text('Choose an item to see its details'), findsOneWidget);
    await _app.stop(tester);
    semantics.dispose();
  });

  testWidgets('on a phone a film opens as a page of its own', (tester) async {
    await _start(tester, _phone);
    await _choose(tester, 'Library');

    await _tap(tester, find.text('Film 1'));

    expect(_screenOf(1), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    // Widened, the page stays what it was.
    await _resize(tester, _tablet);
    expect(_screenOf(1), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await _back(tester);
    expect(find.text('Choose an item to see its details'), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('turning to a phone width keeps the film and the way back', (
    tester,
  ) async {
    await _start(tester);
    await _choose(tester, 'Library');
    await _tap(tester, find.text('Film 1'));

    await _resize(tester, _phone);

    expect(_screenOf(1), findsOneWidget);
    expect(find.text('Film 2'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    await _resize(tester, _tablet);
    expect(_screenOf(1), findsOneWidget);
    expect(find.text('Film 2'), findsOneWidget);

    await _resize(tester, _phone);
    await _back(tester);
    expect(_screenOf(1), findsNothing);
    expect(find.text('Film 2'), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('a tapped notification opens above, and back keeps the film', (
    tester,
  ) async {
    final told = _recordBackHandling(tester);
    await _start(tester);
    await _choose(tester, 'Library');
    await _tap(tester, find.text('Film 1'));
    expect(told.last, isTrue);

    _notifications.tap(
      notificationLocation(
        _id,
        NotificationPlace.item,
        item: ItemRef(instanceId: _id, kind: MediaKind.movie, remoteId: 2),
      ),
    );
    await step(tester);

    expect(_screenOf(2), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await _back(tester);
    expect(_screenOf(1), findsOneWidget);
    // The system must still hand the next back to the app.
    expect(told.last, isTrue);
    await _back(tester);
    expect(_screenOf(1), findsNothing);
    expect(told.last, isFalse);
    await _app.stop(tester);
  });

  testWidgets('back is still handled after another destination', (
    tester,
  ) async {
    final told = _recordBackHandling(tester);
    await _start(tester);
    await _choose(tester, 'Library');
    await _tap(tester, find.text('Film 1'));

    await _choose(tester, 'More');
    await _tap(tester, find.text('Settings'));
    await _back(tester);
    await _choose(tester, 'Library');

    expect(_screenOf(1), findsOneWidget);
    expect(told.last, isTrue);
    await _app.stop(tester);
  });

  testWidgets('back is still handled after a sheet over the library', (
    tester,
  ) async {
    final told = _recordBackHandling(tester);
    await _start(tester);
    await _choose(tester, 'Library');
    await _tap(tester, find.text('Film 1'));

    // The list beside the film is narrow: its buttons are in a menu.
    await _tap(tester, find.byTooltip('View options'));
    await _tap(tester, find.text('Filters'));
    expect(find.byType(BottomSheet), findsOneWidget);
    await _back(tester);

    expect(find.byType(BottomSheet), findsNothing);
    expect(_screenOf(1), findsOneWidget);
    expect(told.last, isTrue);
    await _app.stop(tester);
  });

  testWidgets('back leaves the selection first, then the film', (tester) async {
    await _start(tester);
    await _choose(tester, 'Library');
    await _tap(tester, find.text('Film 1'));
    await tester.longPress(find.text('Film 2'));
    await step(tester);
    expect(find.byType(SelectionBar), findsOneWidget);

    await _back(tester);

    expect(find.byType(SelectionBar), findsNothing);
    expect(_screenOf(1), findsOneWidget);
    await _back(tester);
    expect(_screenOf(1), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('choosing the destination again closes the film', (tester) async {
    await _start(tester);
    await _choose(tester, 'Library');
    await _tap(tester, find.text('Film 1'));
    await _choose(tester, 'Home');
    await _choose(tester, 'Library');
    expect(_screenOf(1), findsOneWidget);

    await _resize(tester, _phone);
    await _choose(tester, 'Library');

    expect(_screenOf(1), findsNothing);
    expect(find.text('Film 2'), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('a film of a removed service is closed', (tester) async {
    await _start(tester);
    // Another service keeps the library there.
    await _add('Others');
    await step(tester);
    await _choose(tester, 'Library');
    await _tap(tester, find.text('Film 1').first);

    await _app.services.profiles.deleteInstance(_id);
    await step(tester);

    expect(_screenOf(1), findsNothing);
    expect(find.text('Choose an item to see its details'), findsOneWidget);
    await _app.stop(tester);
  });

  testWidgets('a queue entry opens beside the queue', (tester) async {
    await _start(tester);
    await _choose(tester, 'Activity');

    await _tap(tester, find.text('Queued.Release'));

    expect(find.byType(QueueDetailsScreen), findsOneWidget);
    expect(find.byType(Tab), findsNWidgets(2));
    expect(
      tester
          .widget<ListTile>(
            find.widgetWithText(ListTile, 'Queued.Release').first,
          )
          .selected,
      isTrue,
    );
    await _back(tester);
    expect(find.byType(QueueDetailsScreen), findsNothing);
    await _app.stop(tester);
  });

  testWidgets('a notification about the history closes the queue entry', (
    tester,
  ) async {
    await _start(tester);
    await _choose(tester, 'Activity');
    await _tap(tester, find.text('Queued.Release'));
    await _resize(tester, _phone);

    _notifications.tap(notificationLocation(_id, NotificationPlace.history));
    await step(tester);

    expect(find.byType(QueueDetailsScreen), findsNothing);
    expect(find.byType(Tab), findsNWidgets(2));
    await _app.stop(tester);
  });

  // 640 dp with the test font leaves the list what 600 dp does on a device.
  for (final width in [640.0, 800.0]) {
    testWidgets('the filter box has room to type in at $width dp', (
      tester,
    ) async {
      await _start(tester, Size(width, 800));
      await _choose(tester, 'Library');
      expect(find.text('Choose an item to see its details'), findsOneWidget);

      expect(tester.getSize(find.byType(TextField)).width, greaterThan(140));
      expect(tester.takeException(), isNull);
      await _app.stop(tester);
    });
  }

  testWidgets('beside a pane, what the toolbar offers is in its menu', (
    tester,
  ) async {
    await _start(tester, const Size(640, 800));
    await _choose(tester, 'Library');
    Future<void> choose(String entry) async {
      await _tap(tester, find.byTooltip('View options'));
      await _tap(tester, find.text(entry));
    }

    await choose('Show as list');
    expect(find.byType(LibraryListTile), findsNWidgets(2));

    await choose('Year');
    await _tap(tester, find.byTooltip('View options'));
    expect(
      tester
          .widget<CheckedPopupMenuItem<Object>>(
            find.widgetWithText(CheckedPopupMenuItem<Object>, 'Year'),
          )
          .checked,
      isTrue,
    );
    await _back(tester);

    await choose('Filters');
    expect(find.byType(BottomSheet), findsOneWidget);
    await _back(tester);

    await choose('Select titles');
    expect(find.byType(SelectionBar), findsOneWidget);
    await _app.stop(tester);
  });

  for (final (destination, content) in [
    ('Library', find.byType(LibraryGridTile)),
    ('Activity', find.widgetWithText(ListTile, 'Queued.Release')),
  ]) {
    testWidgets('Tab moves through $destination with nothing chosen', (
      tester,
    ) async {
      await _start(tester);
      await _choose(tester, destination);

      final reached = await _tabThrough(tester, {
        'list': content,
        'tabs': find.byType(TabBar),
        'rail': find.byType(NavigationRail),
      });

      expect(reached, {'list', 'tabs', 'rail'});
      await _app.stop(tester);
    });
  }

  testWidgets('Tab goes into the film beside the list and out again', (
    tester,
  ) async {
    await _start(tester);
    await _choose(tester, 'Activity');
    await _tap(tester, find.text('Queued.Release'));

    final reached = await _tabThrough(tester, {
      'detail': find.byType(QueueDetailsScreen),
      'list': find.widgetWithText(ListTile, 'Queued.Release'),
      'rail': find.byType(NavigationRail),
    });

    expect(reached, {'detail', 'list', 'rail'});
    await _app.stop(tester);
  });

  testWidgets('widening keeps the filter box focused and the keyboard up', (
    tester,
  ) async {
    await _start(tester, _phone);
    await _choose(tester, 'Library');
    await _tap(tester, find.byType(TextField));
    expect(_focused(find.byType(TextField)), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await _resize(tester, const Size(800, 400));

    expect(find.text('Choose an item to see its details'), findsOneWidget);
    expect(_focused(find.byType(TextField)), isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    await _app.stop(tester);
  });

  // The test font makes the rail wider than on a device.
  for (final size in [const Size(640, 800), const Size(800, 360)]) {
    testWidgets('list and detail fit in a window of $size', (tester) async {
      await _start(tester, size);
      await _choose(tester, 'Library');
      // In a low window the titles are below the posters, out of sight.
      await _tap(tester, find.byType(LibraryGridTile).first);
      expect(_screenOf(1), findsOneWidget);
      expect(find.byType(LibraryGridTile), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      await _choose(tester, 'Activity');
      await _tap(tester, find.text('Queued.Release'));
      expect(find.byType(QueueDetailsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _app.stop(tester);
    });
  }
}
