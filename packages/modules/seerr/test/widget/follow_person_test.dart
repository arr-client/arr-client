import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';
import 'package:ui/testing/text_fits.dart';

import '../contract/support.dart';
import 'support.dart';

const _person = 'seerr/people/525';

const _name = 'redacted-614';

const _note =
    'Kept on this device only, for this profile. Never sent anywhere.';

class _Scope implements FollowedPeopleScope {
  _Scope([List<FollowedPerson> initial = const []]) : followed = [...initial];

  List<FollowedPerson> followed;

  bool failing = false;

  bool unreadable = false;

  final _changes = StreamController<List<FollowedPerson>>.broadcast();

  @override
  Future<List<FollowedPerson>> read() async {
    if (unreadable) throw StateError('disk');
    return followed;
  }

  @override
  Future<List<FollowedPerson>> add(FollowedPerson person) async {
    if (failing) throw StateError('disk');
    followed = followedWith(followed, person);
    _changes.add(followed);
    return followed;
  }

  @override
  Future<List<FollowedPerson>> remove(int id) async {
    if (failing) throw StateError('disk');
    followed = followedWithout(followed, id);
    _changes.add(followed);
    return followed;
  }

  @override
  Stream<List<FollowedPerson>> changes() => _changes.stream;
}

FakeSeerr _server() => FakeSeerr()
  ..set('GET api/v1/auth/me', ok(fixture('auth_me_admin')))
  ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
  ..set('GET api/v1/settings/public', ok(fixture('settings_public')))
  ..set('GET api/v1/person/525', ok(fixture('person')))
  ..set(
    'GET api/v1/person/525/combined_credits',
    ok(fixture('person_credits')),
  );

Finder _follow() => find.widgetWithText(OutlinedButton, 'Follow');

Finder _following() => find.widgetWithText(FilledButton, 'Following');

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

void main() {
  testWidgets('follows a person from their page and says so', (tester) async {
    final handle = tester.ensureSemantics();
    final scope = _Scope();
    await openSeerr(tester, _server(), at: _person, followed: scope);

    expect(_follow(), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
    expect(find.bySemanticsLabel('Follow $_name'), findsOneWidget);
    await tapOn(tester, _follow());

    expect(scope.followed, hasLength(1));
    final kept = scope.followed.single;
    expect(kept.id, 525);
    expect(kept.name, _name);
    expect(kept.photo, isNotNull);
    expect(_following(), findsOneWidget);
    expect(_follow(), findsNothing);
    expect(
      find.descendant(of: _following(), matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Following $_name, double tap to unfollow'),
      findsOneWidget,
    );
    final line = find.textContaining('Following $_name. Their newest');
    expect(line, findsOneWidget);
    expect(
      tester.getSemantics(line),
      matchesSemantics(
        label: tester.widget<Text>(line).data,
        isLiveRegion: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('unfollows again and says so', (tester) async {
    final handle = tester.ensureSemantics();
    final scope = _Scope();
    await openSeerr(tester, _server(), at: _person, followed: scope);
    await tapOn(tester, _follow());

    await tapOn(tester, _following());

    expect(scope.followed, isEmpty);
    expect(_follow(), findsOneWidget);
    final line = find.text('No longer following $_name.');
    expect(line, findsOneWidget);
    expect(
      tester.getSemantics(line),
      matchesSemantics(
        label: 'No longer following $_name.',
        isLiveRegion: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('a person already followed opens as Following', (tester) async {
    final scope = _Scope([const FollowedPerson(id: 525, name: 'x')]);
    await openSeerr(tester, _server(), at: _person, followed: scope);

    expect(_following(), findsOneWidget);
    expect(_follow(), findsNothing);
  });

  testWidgets('another person followed does not mark this one', (tester) async {
    final scope = _Scope([const FollowedPerson(id: 9, name: 'x')]);
    await openSeerr(tester, _server(), at: _person, followed: scope);

    expect(_follow(), findsOneWidget);
    expect(_following(), findsNothing);
  });

  testWidgets('offers no Follow where nothing can keep the list', (
    tester,
  ) async {
    await openSeerr(tester, _server(), at: _person);

    expect(_follow(), findsNothing);
    expect(_following(), findsNothing);
    expect(find.text(_note), findsNothing);
  });

  testWidgets('says so when the list cannot be written and stays as it was', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final scope = _Scope();
    await openSeerr(tester, _server(), at: _person, followed: scope);

    scope.failing = true;
    await tapOn(tester, _follow());

    const line = 'Could not keep this on the device. Try again.';
    expect(find.text(line), findsOneWidget);
    expect(
      tester.getSemantics(find.text(line)),
      matchesSemantics(label: line, isLiveRegion: true),
    );
    expect(_follow(), findsOneWidget);
    expect(scope.followed, isEmpty);
    handle.dispose();
  });

  testWidgets('the button is one button to a screen reader, in both states', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await openSeerr(tester, _server(), at: _person, followed: _Scope());

    expect(
      tester.getSemantics(find.bySemanticsLabel('Follow $_name')),
      isSemantics(isButton: true, label: 'Follow $_name'),
    );
    await tapOn(tester, _follow());
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Following $_name, double tap to unfollow'),
      ),
      isSemantics(
        isButton: true,
        label: 'Following $_name, double tap to unfollow',
      ),
    );
    handle.dispose();
  });

  testWidgets('a failed write then a good one clears the failure line', (
    tester,
  ) async {
    final scope = _Scope();
    await openSeerr(tester, _server(), at: _person, followed: scope);
    scope.failing = true;
    await tapOn(tester, _follow());
    const failure = 'Could not keep this on the device. Try again.';
    expect(find.text(failure), findsOneWidget);

    scope.failing = false;
    await tapOn(tester, _follow());

    expect(find.text(failure), findsNothing);
    expect(_following(), findsOneWidget);
    expect(scope.followed.single.id, 525);
  });

  testWidgets('says so calmly when the stored list cannot be read', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final scope = _Scope()..unreadable = true;
    await openSeerr(tester, _server(), at: _person, followed: scope);

    const line = 'Could not read who you follow on this device.';
    expect(find.text(line), findsOneWidget);
    expect(
      tester.getSemantics(find.text(line)),
      matchesSemantics(label: line, isLiveRegion: true),
    );
    expect(_follow(), findsNothing);
    expect(_following(), findsNothing);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('the button is 48 dp and its target is padded', (tester) async {
    await openSeerr(tester, _server(), at: _person, followed: _Scope());

    final size = tester.getSize(_follow());
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
    final button = tester.widget<OutlinedButton>(_follow());
    expect(button.style?.minimumSize?.resolve({}), const Size(48, 48));
    expect(button.style?.tapTargetSize, MaterialTapTargetSize.padded);
  });

  group('sizes', () {
    for (final scale in [1.0, 1.5, 2.0, 3.0]) {
      for (final mode in ['light', 'dark', 'true black']) {
        testWidgets('320 dp at ${scale * 100}% text in $mode', (tester) async {
          final handle = tester.ensureSemantics();
          await openSeerr(
            tester,
            _server(),
            at: _person,
            size: const Size(320, 640),
            textScale: scale,
            brightness: mode == 'light' ? Brightness.light : Brightness.dark,
            trueBlack: mode == 'true black',
            followed: _Scope(),
          );

          expect(tester.takeException(), isNull);
          expect(tester.getSize(_follow()).height, greaterThanOrEqualTo(48));
          _expectWhole(
            find.descendant(of: _follow(), matching: find.text('Follow')),
          );
          _expectWhole(find.text(_note));
          await tester.ensureVisible(_follow());
          await settle(tester);
          await tapOn(tester, _follow());
          await tester.ensureVisible(_following());
          await settle(tester);
          expect(tester.getSize(_following()).height, greaterThanOrEqualTo(48));
          _expectWhole(
            find.descendant(of: _following(), matching: find.text('Following')),
          );
          _expectWhole(find.textContaining('Following $_name. Their newest'));
          await expectAccessibleThroughout(
            tester,
            scrollable: find.byType(Scrollable).first,
            bothThemes: false,
          );
          handle.dispose();
        });
      }
    }
  });

  testWidgets('right to left puts the button on the right with the photo', (
    tester,
  ) async {
    await openSeerr(
      tester,
      _server(),
      at: _person,
      size: const Size(400, 900),
      followed: _Scope(),
      wrap: (child) =>
          Directionality(textDirection: TextDirection.rtl, child: child),
    );

    final box = tester.getRect(_follow());
    expect(tester.takeException(), isNull);
    expect(box.right, greaterThan(200));
    expect(box.left, greaterThanOrEqualTo(0));
    expect(box.right, lessThanOrEqualTo(400));
    expect(
      box.right,
      closeTo(
        tester
            .getTopRight(
              find.descendant(
                of: find.byType(CustomScrollView),
                matching: find.text(_name),
              ),
            )
            .dx,
        1,
      ),
    );
  });
}
