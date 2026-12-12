import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../contract/support.dart';
import 'support.dart';

const _keyNotice =
    'This key signs in as the first administrator of Seerr. '
    'It may approve, decline and delete requests.';

FakeSeerr _server({
  String me = 'auth_me_member',
  String settings = 'settings_public_4k_cached',
}) {
  final id = recorded(me)['id'];
  return FakeSeerr()
    ..set('GET api/v1/auth/me', ok(fixture(me)))
    ..set('GET api/v1/settings/public', ok(fixture(settings)))
    ..set('GET api/v1/user/$id/quota', ok(fixture('quota_used')));
}

Future<void> _open(
  WidgetTester tester,
  FakeSeerr server, {
  AuthKind authKind = AuthKind.userPassword,
  Size size = const Size(400, 3000),
  double textScale = 1,
  Brightness brightness = Brightness.light,
  bool trueBlack = false,
}) => openSeerr(
  tester,
  server,
  at: 'seerr/account',
  authKind: authKind,
  size: size,
  textScale: textScale,
  brightness: brightness,
  trueBlack: trueBlack,
);

void main() {
  testWidgets('says who is signed in and what the account may do', (
    tester,
  ) async {
    final server = _server();
    await _open(tester, server);

    expect(
      find.text(recorded('auth_me_member')['displayName']! as String),
      findsOneWidget,
    );
    expect(find.text('Local account of this Seerr'), findsOneWidget);
    expect(find.text('Email and password'), findsOneWidget);
    expect(find.text(_keyNotice), findsNothing);
    expect(find.text('Administrator: has every right in Seerr'), findsNothing);
    expect(find.text('May'), findsNWidgets(4));
    expect(find.text('May not'), findsNWidgets(6));
    expect(find.text('Waits for a manager to approve'), findsNWidgets(2));
    expect(
      find.text('Does not apply: this account may not request this'),
      findsNWidgets(2),
    );
    expect(find.text('See your own issues'), findsOneWidget);
    expect(find.text("See everyone's issues"), findsOneWidget);
    expect(find.text('2 of 2 used in the last 7 days'), findsOneWidget);
    expect(find.text('2 of 3 used in the last 7 days'), findsOneWidget);
    expect(server.writes, isEmpty);
  });

  testWidgets('shows an icon with every state', (tester) async {
    await _open(tester, _server());

    expect(find.byIcon(Icons.check_circle_outline), findsNWidgets(4));
    expect(find.byIcon(Icons.block), findsNWidgets(6));
    expect(find.byIcon(Icons.schedule), findsNWidgets(2));
    expect(find.byIcon(Icons.remove_circle_outline), findsNWidgets(2));
  });

  group('on an edited copy of a recorded answer', () {
    FakeSeerr withBits(int bits) => _server()
      ..set(
        'GET api/v1/auth/me',
        json({...recorded('auth_me_member'), 'permissions': bits}),
      );

    const notApplicable = 'Does not apply: this account may not request this';

    Finder stateOf(String label, String state) => find.descendant(
      of: find.ancestor(
        of: find.text(label),
        matching: find.byType(MergeSemantics),
      ),
      matching: find.text(state),
    );

    testWidgets('an account with no rights approves nothing', (tester) async {
      await _open(tester, withBits(0));

      expect(find.text('May'), findsNothing);
      expect(find.text('Approved at once'), findsNothing);
      expect(find.text('Waits for a manager to approve'), findsNothing);
      expect(find.text(notApplicable), findsNWidgets(4));
    });

    testWidgets('a manager without the request right may not request', (
      tester,
    ) async {
      await _open(tester, withBits(Bits.manageRequests));

      expect(find.text('Approved at once'), findsNothing);
      expect(find.text(notApplicable), findsNWidgets(4));
      expect(stateOf('Request movies', 'May not'), findsOneWidget);
      expect(
        stateOf('Approve, decline and delete requests', 'May'),
        findsOneWidget,
      );
      expect(stateOf("See everyone's requests", 'May'), findsOneWidget);
    });

    testWidgets('a member with the request right only waits', (tester) async {
      await _open(tester, withBits(Bits.request));

      expect(stateOf('Request movies', 'May'), findsOneWidget);
      expect(find.text('Waits for a manager to approve'), findsNWidgets(2));
      expect(find.text(notApplicable), findsNWidgets(2));
    });

    testWidgets('an account that may only report issues sees its own', (
      tester,
    ) async {
      await _open(tester, withBits(Bits.createIssues));

      expect(stateOf('See your own issues', 'May'), findsOneWidget);
      expect(stateOf("See everyone's issues", 'May not'), findsOneWidget);
    });

    testWidgets('an account that may view issues sees everyone\'s', (
      tester,
    ) async {
      await _open(tester, withBits(Bits.viewIssues));

      expect(stateOf("See everyone's issues", 'May'), findsOneWidget);
    });

    testWidgets('an email as display name is shown as no name', (tester) async {
      final server = _server()
        ..set(
          'GET api/v1/auth/me',
          json({
            ...recorded('auth_me_member'),
            'displayName': 'someone@example.test',
          }),
        );
      await _open(tester, server);

      expect(find.textContaining('example.test'), findsNothing);
      expect(find.text('No name is stored for this account'), findsOneWidget);
    });
  });

  testWidgets('says an administrator is approved at once', (tester) async {
    await _open(tester, _server(me: 'auth_me_admin'));

    expect(
      find.text('Administrator: has every right in Seerr'),
      findsOneWidget,
    );
    expect(find.text('Jellyfin account'), findsOneWidget);
    expect(find.text('Approved at once'), findsNWidgets(4));
    expect(find.text('May not'), findsNothing);
    expect(find.text(_keyNotice), findsNothing);
  });

  testWidgets('says an API key is the first administrator, as a notice', (
    tester,
  ) async {
    await _open(
      tester,
      _server(me: 'auth_me_admin'),
      authKind: AuthKind.apiKey,
    );

    expect(find.text(_keyNotice), findsOneWidget);
    expect(find.text('API key'), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  group('names how the app signed in', () {
    final kinds = {
      AuthKind.userPassword: 'Email and password',
      AuthKind.mediaServerAccount: 'Media server account and password',
      AuthKind.quickConnect: 'Jellyfin Quick Connect',
    };
    for (final MapEntry(key: kind, value: words) in kinds.entries) {
      testWidgets('$kind', (tester) async {
        await _open(tester, _server(), authKind: kind);

        expect(find.text(words), findsOneWidget);
        expect(find.text(_keyNotice), findsNothing);
      });
    }
  });

  testWidgets('says 4K is not set up where Seerr has no 4K server', (
    tester,
  ) async {
    await _open(tester, _server(settings: 'settings_public'));

    expect(find.text('Not set up on this Seerr'), findsNWidgets(4));
    expect(find.byIcon(Icons.remove_circle_outline), findsNWidgets(4));
  });

  testWidgets('says the quota could not be read and keeps the rest', (
    tester,
  ) async {
    final server = _server()
      ..set('GET api/v1/user/2/quota', answered(500, '{}'));
    await _open(tester, server);

    expect(find.text('Could not be read'), findsNWidgets(2));
    expect(find.text('Email and password'), findsOneWidget);
  });

  testWidgets('says the account could not be read and offers Retry', (
    tester,
  ) async {
    final server = _server()..set('GET api/v1/auth/me', answered(500, '{}'));
    await _open(tester, server);

    expect(
      find.text('What this account may do could not be read.'),
      findsOneWidget,
    );
    expect(find.text('May'), findsNothing);

    server.set('GET api/v1/auth/me', ok(fixture('auth_me_member')));
    await tapOn(tester, find.widgetWithText(FilledButton, 'Retry'));

    expect(find.text('Local account of this Seerr'), findsOneWidget);
    expect(
      find.text('What this account may do could not be read.'),
      findsNothing,
    );
  });

  testWidgets('is opened from Discover', (tester) async {
    await openSeerr(tester, _server());

    await tapOn(tester, find.byTooltip('Account'));

    expect(find.text('Local account of this Seerr'), findsOneWidget);
  });

  testWidgets('is offered to an account that may request nothing', (
    tester,
  ) async {
    await openSeerr(tester, _server(), permissions: {});

    expect(find.byTooltip('Account'), findsOneWidget);
  });

  testWidgets('shows no email, key, cookie or media server id of an edited '
      'copy', (tester) async {
    final server = _server(me: 'auth_me_admin')
      ..set(
        'GET api/v1/auth/me',
        json({
          ...recorded('auth_me_admin'),
          'email': 'someone@example.test',
          'jellyfinUserId': 'abc123jellyfinid',
          'jellyfinUsername': 'jellyfin-login-name',
          'apiKey': 'secret-api-key-value',
        }),
      );
    await _open(tester, server, authKind: AuthKind.apiKey);

    for (final secret in [
      'someone@example.test',
      'abc123jellyfinid',
      'jellyfin-login-name',
      'secret-api-key-value',
      'connect.sid',
    ]) {
      expect(find.textContaining(secret), findsNothing);
    }
  });

  for (final (name, brightness, trueBlack) in [
    ('light', Brightness.light, false),
    ('dark', Brightness.dark, false),
    ('true black', Brightness.dark, true),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('fits 320 dp at text ${scale * 100}%, $name', (tester) async {
        await _open(
          tester,
          _server(me: 'auth_me_admin'),
          authKind: AuthKind.apiKey,
          size: const Size(320, 640),
          textScale: scale,
          brightness: brightness,
          trueBlack: trueBlack,
        );

        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text(_keyNotice),
          200,
          scrollable: scrollable,
        );
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(
          find.text('2 of 3 used in the last 7 days'),
          200,
          scrollable: scrollable,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('fits the failure at 320 dp, text ${scale * 100}%, $name', (
        tester,
      ) async {
        await _open(
          tester,
          _server()..set('GET api/v1/auth/me', answered(500, '{}')),
          size: const Size(320, 640),
          textScale: scale,
          brightness: brightness,
          trueBlack: trueBlack,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Retry'), findsOneWidget);
      });
    }
  }
}
