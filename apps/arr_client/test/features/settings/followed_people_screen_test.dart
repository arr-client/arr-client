library;

import 'dart:io';

import 'package:arr_client/app/navigation/locations.dart';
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
import '../discover/tab_support.dart';
import '../home/support.dart' show ArtworkSpy;

const _photo = 'https://images.invalid/face.jpg';

class _CountingHttp extends HttpOverrides {
  var clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    return super.createHttpClient(context);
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

final _settings = followedPeopleLocation.substring(
  0,
  followedPeopleLocation.lastIndexOf('/'),
);

const _note =
    'Kept on this device only, for this profile. Never sent anywhere.';

Future<TabHarness> _open(
  WidgetTester tester, {
  Size size = const Size(400, 900),
  List<String> names = const [],
  double textScale = 1,
  bool trueBlack = false,
  bool artwork = true,
  bool rtl = false,
  String? photo,
  QueryExecutor? database,
  List<Override> overrides = const [],
}) async {
  final home = await TabHarness.start(
    tester,
    size: size,
    seed: (seerr) {},
    database: database,
  );
  if (!artwork) {
    await home.app.services.preferences.setLoadThirdPartyArtwork(false);
  }
  final profile = await home.app.activeProfile;
  await home.app.services.preferences.saveFollowedPeople(profile, [
    for (final (index, name) in names.indexed)
      FollowedPerson(id: index + 1, name: name, photo: photo),
  ]);
  await home.pump(
    tester,
    at: followedPeopleLocation,
    textScale: textScale,
    trueBlack: trueBlack,
    rtl: rtl,
    overrides: overrides,
  );
  return home;
}

Finder _unfollow(String name) => find.bySemanticsLabel('Unfollow $name');

Finder _rowButton(String name) => find.descendant(
  of: find.ancestor(of: find.text(name), matching: find.byType(Column)).first,
  matching: find.widgetWithText(TextButton, 'Unfollow'),
);

Finder _button(int index) =>
    find.widgetWithText(TextButton, 'Unfollow').at(index);

void main() {
  testWidgets('says so when nobody is followed', (tester) async {
    final home = await _open(tester);

    expect(find.text('People you follow'), findsOneWidget);
    expect(
      find.text(
        'You follow nobody yet. Open an actor or director from Search and tap '
        'Follow.',
      ),
      findsOneWidget,
    );
    expect(find.text(_note), findsOneWidget);
    expect(find.text('Unfollow'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('lists each person with an Unfollow', (tester) async {
    final home = await _open(tester, names: ['Ana Lee', 'Bo Chen']);

    expect(find.text('Ana Lee'), findsOneWidget);
    expect(find.text('Bo Chen'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Unfollow'), findsNWidgets(2));
    expect(find.byIcon(Icons.person_remove_outlined), findsNWidgets(2));
    expect(find.textContaining('nobody'), findsNothing);
    await home.stop(tester);
  });

  testWidgets('unfollowing takes the person off the list and out of storage, '
      'and says so', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, names: ['Ana Lee', 'Bo Chen']);

    await tester.tap(_button(0));
    await settle(tester);

    expect(find.text('Ana Lee'), findsNothing);
    expect(find.text('Bo Chen'), findsOneWidget);
    const line = 'No longer following Ana Lee.';
    expect(find.text(line), findsOneWidget);
    expect(
      tester.getSemantics(find.text(line)),
      isSemantics(label: line, isLiveRegion: true),
    );
    final profile = await home.app.activeProfile;
    final kept = await home.app.services.preferences.followedPeople(profile);
    expect([for (final person in kept) person.name], ['Bo Chen']);

    await tester.tap(_button(0));
    await settle(tester);

    expect(find.textContaining('nobody'), findsOneWidget);
    expect(
      await home.app.services.preferences.followedPeople(profile),
      isEmpty,
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('the message of an unfollow is gone when the screen is left and '
      'opened again', (tester) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, names: ['Ana Lee', 'Bo Chen']);
    await tester.tap(_button(0));
    await settle(tester);
    expect(find.text('No longer following Ana Lee.'), findsOneWidget);

    home.router.go(_settings);
    await tester.pumpAndSettle();
    home.router.go(followedPeopleLocation);
    await tester.pumpAndSettle();

    expect(find.text('Bo Chen'), findsOneWidget);
    expect(find.textContaining('No longer following'), findsNothing);
    expect(
      find.text('Could not keep this on the device. Try again.'),
      findsNothing,
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('the failure message is gone when the screen is left and '
      'opened again', (tester) async {
    final writes = _Writes();
    final home = await _open(
      tester,
      names: ['Ana Lee'],
      database: NativeDatabase.memory().interceptWith(writes),
    );
    writes.failing = true;
    await tester.tap(_button(0));
    await settle(tester);
    const line = 'Could not keep this on the device. Try again.';
    expect(find.text(line), findsOneWidget);

    writes.failing = false;
    home.router.go(_settings);
    await tester.pumpAndSettle();
    home.router.go(followedPeopleLocation);
    await tester.pumpAndSettle();

    expect(find.text('Ana Lee'), findsOneWidget);
    expect(find.text(line), findsNothing);
    await home.stop(tester);
  });

  testWidgets('a good unfollow after a failed one clears the failure', (
    tester,
  ) async {
    final writes = _Writes();
    final home = await _open(
      tester,
      names: ['Ana Lee', 'Bo Chen'],
      database: NativeDatabase.memory().interceptWith(writes),
    );
    writes.failing = true;
    await tester.tap(_button(0));
    await settle(tester);
    const line = 'Could not keep this on the device. Try again.';
    expect(find.text(line), findsOneWidget);

    writes.failing = false;
    await tester.tap(_button(0));
    await settle(tester);

    expect(find.text(line), findsNothing);
    expect(find.text('No longer following Ana Lee.'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('the Unfollow wrapper is a button to a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, names: ['Ana Lee']);

    expect(
      tester.getSemantics(_unfollow('Ana Lee')),
      isSemantics(
        isButton: true,
        label: 'Unfollow Ana Lee',
        hasTapAction: true,
      ),
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('with artwork off the face is the initials of the name', (
    tester,
  ) async {
    final home = await _open(
      tester,
      artwork: false,
      names: ['Ana Lee'],
      photo: _photo,
    );

    expect(
      find.descendant(of: find.byType(ClipOval), matching: find.text('AL')),
      findsOneWidget,
    );
    await home.stop(tester);
  });

  testWidgets('says so when the list cannot be written, and keeps the person', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final writes = _Writes();
    final home = await _open(
      tester,
      names: ['Ana Lee'],
      database: NativeDatabase.memory().interceptWith(writes),
    );

    writes.failing = true;
    await tester.tap(_button(0));
    await settle(tester);

    const line = 'Could not keep this on the device. Try again.';
    expect(find.text('Ana Lee'), findsOneWidget);
    expect(
      tester.getSemantics(find.text(line)),
      isSemantics(label: line, isLiveRegion: true),
    );
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('shows the list of the profile in use only', (tester) async {
    final home = await TabHarness.start(tester, seed: (seerr) {});
    final other = await home.app.addProfile('Other');
    await home.app.services.preferences.saveFollowedPeople(other, [
      const FollowedPerson(id: 1, name: 'Ana Lee'),
    ]);
    await home.pump(tester, at: followedPeopleLocation);

    expect(find.text('Ana Lee'), findsNothing);
    expect(find.textContaining('nobody'), findsOneWidget);
    await home.stop(tester);
  });

  testWidgets('names the person on the Unfollow button for a screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final home = await _open(tester, names: ['Ana Lee']);

    expect(_unfollow('Ana Lee'), findsOneWidget);
    semantics.dispose();
    await home.stop(tester);
  });

  testWidgets('the Unfollow button is 48 dp and its target is padded', (
    tester,
  ) async {
    final home = await _open(tester, names: ['Ana Lee']);

    final size = tester.getSize(_button(0));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
    final button = tester.widget<TextButton>(_button(0));
    expect(button.style?.minimumSize?.resolve({}), const Size(48, 48));
    expect(button.style?.tapTargetSize, MaterialTapTargetSize.padded);
    await home.stop(tester);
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
        names: ['Ana Lee', 'Bo Chen'],
        photo: _photo,
        overrides: [spy.override],
      );

      expect(find.text('Ana Lee'), findsOneWidget);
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
        names: ['Ana Lee'],
        photo: _photo,
        overrides: [spy.override],
      );

      expect(spy.asked, contains(Uri.parse(_photo)));
      expect(_realImages(tester), greaterThan(0));
      await home.stop(tester);
    });
  });

  group('edges', () {
    testWidgets('the note and the photo start at the page margin', (
      tester,
    ) async {
      final home = await _open(tester, names: ['Ana Lee']);

      final margin = pageMargin(tester.element(find.text(_note)));
      expect(tester.getTopLeft(find.text(_note)).dx, closeTo(margin, 0.5));
      expect(tester.getTopLeft(find.byType(ClipOval)).dx, closeTo(margin, 0.5));
      await home.stop(tester);
    });

    testWidgets('right to left starts at the right page margin', (
      tester,
    ) async {
      final home = await _open(tester, names: ['Ana Lee'], rtl: true);

      final margin = pageMargin(tester.element(find.text(_note)));
      expect(
        tester.getTopRight(find.byType(ClipOval)).dx,
        closeTo(400 - margin, 0.5),
      );
      expect(
        tester.getTopRight(find.text('Ana Lee')).dx,
        lessThan(tester.getTopLeft(find.byType(ClipOval)).dx),
      );
      expect(tester.takeException(), isNull);
      await home.stop(tester);
    });
  });

  group('sizes', () {
    for (final scale in [1.0, 1.5, 2.0, 3.0]) {
      for (final mode in ['light and dark', 'true black']) {
        testWidgets('320 dp and ${scale * 100}% text in $mode is accessible', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          final home = await _open(
            tester,
            size: const Size(320, 640),
            textScale: scale,
            trueBlack: mode == 'true black',
            names: ['Ana Lee-Whitcombe of the Long Name', 'Bo Chen'],
          );

          expect(tester.takeException(), isNull);
          _expectWhole(find.text(_note));
          const names = ['Ana Lee-Whitcombe of the Long Name', 'Bo Chen'];
          for (final name in names) {
            await tester.scrollUntilVisible(
              find.text(name),
              100,
              scrollable: find.byType(Scrollable).first,
            );
            final unfollow = _rowButton(name);
            await tester.ensureVisible(unfollow);
            await tester.pump();
            _expectWhole(find.text(name));
            expect(tester.getSize(unfollow).height, greaterThanOrEqualTo(48));
            _expectWhole(
              find.descendant(of: unfollow, matching: find.text('Unfollow')),
            );
          }
          await expectAccessibleThroughout(
            tester,
            scrollable: find.byType(Scrollable).first,
            bothThemes: mode != 'true black',
          );
          expectColourNotAlone(tester);
          semantics.dispose();
          await home.stop(tester);
        });
      }
    }
  });
}
