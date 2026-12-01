// The screens of requests and issues (spec story 9, scenarios 4 and 5), as the
// app builds them from the module's routes, over recorded answers. The
// allow-list refuses any request Seerr is not meant to get.

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../contract/support.dart';
import 'support.dart';

// The users of the recordings, and their permission bits.
const _admin = 1;
const _member = 2;

/// A user with [id] and [bits].
Answer _me(int id, int bits) => json({
  ...recorded(id == _admin ? 'auth_me_admin' : 'auth_me_member'),
  'id': id,
  'permissions': bits,
});

/// A recorded request with [status], asked for by the user [by].
Map<String, Object?> _request(
  int id, {
  int status = 1,
  int by = _member,
  int tmdbId = 19,
  bool is4k = false,
}) {
  final wire = results('requests').first;
  return {
    ...wire,
    'id': id,
    'status': status,
    'is4k': is4k,
    'media': {
      ...wire['media']! as Map<String, Object?>,
      'tmdbId': tmdbId,
      'mediaType': 'movie',
    },
    'requestedBy': {'id': by, 'displayName': 'User $by'},
  };
}

Answer _page(List<Object?> results, {int pages = 1}) => json({
  'pageInfo': {'pages': pages, 'pageSize': 20, 'results': results.length},
  'results': results,
});

Map<String, Object?> _movie(int id, String title) => {
  'id': id,
  'title': title,
  'releaseDate': '1927-02-06',
  'mediaInfo': {'id': 4, 'status': 2, 'status4k': 1, 'requests': <Object?>[]},
};

/// An issue about Metropolis that the user [by] reported.
Map<String, Object?> _issue({int status = 1, int by = _member}) => {
  ...recorded('issue'),
  'status': status,
  'media': {'mediaType': 'movie', 'tmdbId': 19},
  'createdBy': {'id': by, 'displayName': 'User $by'},
  'comments': [
    {
      'id': 7,
      'message': 'The picture breaks up\nhalf way in',
      'createdAt': '2026-11-26T22:09:30.000Z',
      'user': {'id': by, 'displayName': 'User $by'},
    },
  ],
};

HeldServer _server({
  Answer? me,
  List<Object?>? requests,
  Map<String, Object?>? issue,
}) {
  final shown = issue ?? _issue();
  return HeldServer()
    ..set('GET api/v1/auth/me', me ?? _me(_admin, Bits.admin))
    ..set('GET api/v1/user/1/quota', ok(fixture('quota_used')))
    ..set('GET api/v1/user/2/quota', ok(fixture('quota_used')))
    ..set('GET api/v1/request', _page(requests ?? [_request(10)]))
    ..set('GET api/v1/movie/19', json(_movie(19, 'Metropolis')))
    ..set('GET api/v1/movie/20', json(_movie(20, 'Nosferatu')))
    ..set('GET api/v1/issue', _page([shown]))
    ..set('GET api/v1/issue/4', json(shown))
    ..set('POST api/v1/request/10/approve', ok(fixture('approve')))
    ..set('POST api/v1/request/10/decline', ok(fixture('decline')))
    ..set('POST api/v1/request/10/retry', ok(fixture('retry')))
    ..set('DELETE api/v1/request/10', answered(204, ''))
    ..set('POST api/v1/issue/4/comment', ok(fixture('issue_comment')))
    ..set('POST api/v1/issue/4/resolved', ok(fixture('issue_resolved')))
    ..set('POST api/v1/issue/4/open', ok(fixture('issue_resolved')))
    ..set('POST api/v1/issue', answered(201, fixture('issue_created')));
}

Finder _textButton(String label) => find.widgetWithText(TextButton, label);

bool _pressable(WidgetTester tester, Finder finder) =>
    tester.widget<ButtonStyleButton>(finder).onPressed != null;

/// Pumps for a while: what shows a change on its way never settles.
Future<void> _pumpAWhile(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Two requests by one user: [_request] 10 for Metropolis, 11 for Nosferatu.
List<Object?> _two() => [_request(10), _request(11, tmdbId: 20)];

List<String> _writes(FakeSeerr server) => [
  for (final request in server.writes)
    '${request.method.name.toUpperCase()} ${request.path}',
];

void main() {
  group('requests', () {
    Future<void> open(WidgetTester tester, FakeSeerr server) =>
        openSeerr(tester, server, at: 'seerr/requests');

    testWidgets('names each title and who asked', (tester) async {
      final server = _server(
        requests: [
          _request(10),
          _request(9, tmdbId: 20, is4k: true, status: 2),
        ],
      );

      await open(tester, server);

      expect(find.text('Metropolis'), findsOneWidget);
      expect(find.text('Nosferatu'), findsOneWidget);
      expect(find.text('Movie · 1927 · 4K'), findsOneWidget);
      expect(find.text('Requested by User 2'), findsNWidgets(2));
      expect(find.text('Request waiting for approval'), findsOneWidget);
      expect(find.text('Request approved'), findsOneWidget);
    });

    testWidgets('keeps a request whose title cannot be read', (tester) async {
      final server = _server()..set('GET api/v1/movie/19', answered(500, '{}'));

      await open(tester, server);

      expect(find.text('Movie, TMDB 19'), findsOneWidget);
      expect(_textButton('Approve'), findsOneWidget);
    });

    final offers = <(int, int), List<String>>{
      // Who manages requests: pending, approved, declined, failed, completed.
      (_admin, 1): ['Approve', 'Decline', 'Delete'],
      (_admin, 2): ['Delete'],
      (_admin, 3): ['Delete'],
      (_admin, 4): ['Try again', 'Delete'],
      (_admin, 5): ['Delete'],
      // Anyone else: their own while it is pending.
      (_member, 1): ['Delete'],
      (_member, 2): [],
      (_member, 4): [],
    };
    for (final MapEntry(key: (user, status), value: actions)
        in offers.entries) {
      testWidgets('offers user $user $actions at status $status', (
        tester,
      ) async {
        final server = _server(
          me: _me(user, user == _admin ? Bits.admin : Bits.request),
          requests: [_request(10, status: status)],
        );

        await open(tester, server);

        for (final label in ['Approve', 'Decline', 'Try again', 'Delete']) {
          expect(
            _textButton(label),
            actions.contains(label) ? findsOneWidget : findsNothing,
            reason: label,
          );
        }
      });
    }

    testWidgets("offers nothing on another's request", (tester) async {
      final server = _server(
        me: _me(_member, Bits.request | Bits.requestView),
        requests: [_request(10, by: 3)],
      );

      await open(tester, server);

      expect(find.text('Requested by User 3'), findsOneWidget);
      expect(find.byType(TextButton), findsNothing);
    });

    testWidgets('offers nothing when permissions cannot be read', (
      tester,
    ) async {
      final server = _server()
        ..set('GET api/v1/auth/me', unsent(const Unreachable()));

      await open(tester, server);

      expect(
        find.text('What you may change could not be checked.'),
        findsOneWidget,
      );
      expect(find.text('Metropolis'), findsOneWidget);
      expect(_textButton('Delete'), findsNothing);
    });

    testWidgets('approves once and reads the list again', (tester) async {
      final server = _server()
        ..held['POST api/v1/request/10/approve'] = Completer<void>();
      await open(tester, server);

      await tester.tap(_textButton('Approve'));
      await tester.pump();
      for (final label in ['Approve', 'Decline', 'Delete']) {
        expect(_pressable(tester, _textButton(label)), isFalse, reason: label);
      }
      server.set('GET api/v1/request', _page([_request(10, status: 2)]));
      server.held['POST api/v1/request/10/approve']!.complete();
      await tester.pumpAndSettle();

      expect(_writes(server), ['POST api/v1/request/10/approve']);
      expect(find.text('Approved the request for Metropolis.'), findsOneWidget);
      expect(find.text('Request approved'), findsOneWidget);
      expect(_textButton('Approve'), findsNothing);
    });

    testWidgets('retries a failed request', (tester) async {
      final server = _server(requests: [_request(10, status: 4)]);
      await open(tester, server);

      await tapOn(tester, _textButton('Try again'));

      expect(_writes(server), ['POST api/v1/request/10/retry']);
    });

    for (final (label, confirm, write) in [
      ('Decline', 'Decline request', 'POST api/v1/request/10/decline'),
      ('Delete', 'Delete request', 'DELETE api/v1/request/10'),
    ]) {
      testWidgets('asks before it sends $label', (tester) async {
        final server = _server();
        await open(tester, server);

        await tapOn(tester, _textButton(label));
        expect(find.text('Metropolis · Requested by User 2'), findsOneWidget);
        await tapOn(tester, find.text('Cancel'));
        expect(server.writes, isEmpty);

        await tapOn(tester, _textButton(label));
        await tapOn(tester, filledButton(confirm));
        expect(_writes(server), [write]);
      });
    }

    for (final (name, meanwhile) in [
      ('a row above it goes', [_request(11, tmdbId: 20)]),
      ('a new request comes first', [_request(12), ..._two()]),
    ]) {
      testWidgets('sends a confirmed delete though $name', (tester) async {
        final server = _server(requests: _two())
          ..set('DELETE api/v1/request/11', answered(204, ''))
          ..held['POST api/v1/request/10/approve'] = Completer<void>();
        await open(tester, server);
        await tester.tap(_textButton('Approve').first);
        await tester.pump();
        await tester.tap(_textButton('Delete').at(1));
        await _pumpAWhile(tester);

        // The list is read again under the dialog.
        server.set('GET api/v1/request', _page(meanwhile));
        server.held['POST api/v1/request/10/approve']!.complete();
        await tester.pumpAndSettle();
        await tapOn(tester, filledButton('Delete request'));

        expect(_writes(server), [
          'POST api/v1/request/10/approve',
          'DELETE api/v1/request/11',
        ]);
      });
    }

    testWidgets('names the seasons in a confirmation', (tester) async {
      final server = _server(
        requests: [
          {
            ..._request(10),
            'seasons': [
              {'seasonNumber': 2},
              {'seasonNumber': 0},
            ],
          },
        ],
      );
      await open(tester, server);

      for (final (label, confirm) in [
        ('Decline', 'Decline request'),
        ('Delete', 'Delete request'),
      ]) {
        await tapOn(tester, _textButton(label));
        expect(
          find.text('Metropolis · Seasons Specials, 2 · Requested by User 2'),
          findsOneWidget,
          reason: confirm,
        );
        await tapOn(tester, find.text('Cancel'));
      }
    });

    testWidgets('sends one change for two taps in a frame', (tester) async {
      final server = _server()
        ..held['POST api/v1/request/10/approve'] = Completer<void>();
      await open(tester, server);

      // The button has had no frame to turn off.
      await tester.tap(_textButton('Approve'));
      await tester.tap(_textButton('Approve'));
      await _pumpAWhile(tester);
      server.held['POST api/v1/request/10/approve']!.complete();
      await tester.pumpAndSettle();

      expect(_writes(server), ['POST api/v1/request/10/approve']);
    });

    testWidgets('keeps a change on its way over leaving the screen', (
      tester,
    ) async {
      final server = _server()
        ..held['POST api/v1/request/10/approve'] = Completer<void>();
      final router = await openSeerr(tester, server);
      unawaited(router.push('/instances/i1/seerr/requests'));
      await tester.pumpAndSettle();
      await tester.tap(_textButton('Approve'));
      await tester.pump();

      router.pop();
      await _pumpAWhile(tester);
      expect(find.text('Metropolis'), findsNothing);
      unawaited(router.push('/instances/i1/seerr/requests'));
      await _pumpAWhile(tester);

      for (final label in ['Approve', 'Decline', 'Delete']) {
        expect(_pressable(tester, _textButton(label)), isFalse, reason: label);
      }
      server.held['POST api/v1/request/10/approve']!.complete();
      await tester.pumpAndSettle();
      expect(_writes(server), ['POST api/v1/request/10/approve']);
      expect(_pressable(tester, _textButton('Approve')), isTrue);
    });

    testWidgets('reads the list again after a title is requested', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/movie/20',
          json(_movie(20, 'Nosferatu')..remove('mediaInfo')),
        )
        ..set(
          'POST api/v1/request',
          answered(201, fixture('request_created_movie')),
        );
      final router = await openSeerr(tester, server, at: 'seerr/requests');
      unawaited(
        router.push('/instances/i1/seerr/titles/movie/20/request?is4k=false'),
      );
      await tester.pumpAndSettle();
      server.set('GET api/v1/request', _page(_two()));

      // The screen goes back to the list by itself.
      await tapOn(tester, filledButton('Request movie'));

      expect(find.text('Nosferatu'), findsOneWidget);
    });

    testWidgets('keeps what it has when the next page fails', (tester) async {
      final server = _server()
        ..set('GET api/v1/request', _page([_request(10)], pages: 2));
      await open(tester, server);
      server.set('GET api/v1/request', unsent(const Unreachable()));

      await tapOn(tester, find.text('Show more'));

      expect(find.text('Metropolis'), findsOneWidget);
      expect(find.textContaining('did not answer'), findsOneWidget);
      expect(find.byType(StaleNotice), findsNothing);
      server.set(
        'GET api/v1/request',
        _page([_request(11, tmdbId: 20)], pages: 2),
      );
      await tapOn(tester, find.text('Show more'));
      expect(find.text('Nosferatu'), findsOneWidget);
      expect(find.textContaining('did not answer'), findsNothing);
    });

    testWidgets('says that a change was refused', (tester) async {
      final server = _server()
        ..set('POST api/v1/request/10/approve', answered(409, '{}'));
      await open(tester, server);
      final reads = server.reads('request').length;

      await tapOn(tester, _textButton('Approve'));

      expect(
        find.textContaining('Metropolis was not changed.'),
        findsOneWidget,
      );
      expect(server.reads('request').length, greaterThan(reads));
    });

    testWidgets('says when it is not known whether a change arrived', (
      tester,
    ) async {
      final server = _server()
        ..set('POST api/v1/request/10/approve', unsent(const OutcomeUnknown()));
      await open(tester, server);

      await tapOn(tester, _textButton('Approve'));

      expect(
        find.textContaining('It is not known whether the change'),
        findsOneWidget,
      );
      expect(server.writes, hasLength(1));
    });

    testWidgets('offers no change on a list that may be out of date', (
      tester,
    ) async {
      final server = _server();
      await open(tester, server);
      server.set('GET api/v1/request', unsent(const Unreachable()));

      await tapOn(tester, find.byTooltip('Refresh'));

      expect(find.byType(StaleNotice), findsOneWidget);
      expect(_pressable(tester, _textButton('Approve')), isFalse);
    });

    testWidgets('reads further pages and keeps them', (tester) async {
      final server = _server()
        ..set('GET api/v1/request', _page([_request(10)], pages: 2));
      await open(tester, server);
      server.set(
        'GET api/v1/request',
        _page([_request(9, tmdbId: 20)], pages: 2),
      );

      await tapOn(tester, find.text('Show more'));

      expect(server.reads('request').last.query['skip'], ['20']);
      expect(find.text('Metropolis'), findsOneWidget);
      expect(find.text('Nosferatu'), findsOneWidget);
      expect(find.text('Show more'), findsNothing);
      final before = server.reads('request').length;
      await tapOn(tester, find.byTooltip('Refresh'));
      // Both pages are read again.
      expect(server.reads('request').length, before + 2);
    });

    testWidgets('says that there are none', (tester) async {
      await open(tester, _server(requests: []));

      expect(find.text('There are no requests.'), findsOneWidget);
    });

    testWidgets('opens the title of a request', (tester) async {
      await open(tester, _server());

      await tapOn(tester, find.text('Metropolis'));

      expect(find.text('Standard'), findsOneWidget);
    });
  });

  group('issues', () {
    testWidgets('reads nothing for who may not see them', (tester) async {
      for (final at in ['seerr/issues', 'seerr/issues/4']) {
        final server = _server(me: _me(_member, Bits.request));

        await openSeerr(tester, server, at: at);

        expect(
          find.text('Your account may not see issues.'),
          findsOneWidget,
          reason: at,
        );
        expect(server.reads('issue'), isEmpty);
        expect(server.reads('issue/4'), isEmpty);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('are not read while permissions are unknown', (tester) async {
      final server = _server()
        ..set('GET api/v1/auth/me', unsent(const Unreachable()));

      await openSeerr(tester, server, at: 'seerr/issues');

      expect(find.text('Retry'), findsOneWidget);
      expect(server.reads('issue'), isEmpty);
    });

    testWidgets('lists them and opens one with its comments', (tester) async {
      await openSeerr(tester, _server(), at: 'seerr/issues');
      expect(find.text('Metropolis'), findsOneWidget);
      expect(find.text('Reported by User 2'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);

      await tapOn(tester, find.text('Metropolis'));

      expect(find.text('The picture breaks up\nhalf way in'), findsOneWidget);
      expect(filledButton('Add comment'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Resolve issue'),
        findsOneWidget,
      );
    });

    // Who the user is, what they may do, and whether the issue of user 2 is
    // theirs to change.
    for (final (name, user, bits, offered) in [
      ('who manages issues', 3, Bits.manageIssues, true),
      ('who reported it', _member, Bits.createIssues, true),
      ('another reporter', 3, Bits.createIssues | Bits.viewIssues, false),
      ('who only sees issues', _member, Bits.viewIssues, false),
    ]) {
      testWidgets('offers changes to $name: $offered', (tester) async {
        final server = _server(me: _me(user, bits))
          ..set('GET api/v1/user/3/quota', ok(fixture('quota_used')));

        await openSeerr(tester, server, at: 'seerr/issues/4');

        final matcher = offered ? findsOneWidget : findsNothing;
        expect(find.byType(TextField), matcher);
        expect(find.text('Resolve issue'), matcher);
      });
    }

    testWidgets('resolves one and offers to reopen it', (tester) async {
      final server = _server();
      await openSeerr(tester, server, at: 'seerr/issues/4');
      server.set('GET api/v1/issue/4', json(_issue(status: 2)));

      await tapOn(tester, find.text('Resolve issue'));

      expect(_writes(server), ['POST api/v1/issue/4/resolved']);
      expect(find.text('Resolved the issue with Metropolis.'), findsOneWidget);
      expect(find.text('Resolved'), findsOneWidget);
      await tapOn(tester, find.text('Reopen issue'));
      expect(_writes(server).last, 'POST api/v1/issue/4/open');
    });

    testWidgets('says that the server refused a change', (tester) async {
      final server = _server()
        ..set(
          'POST api/v1/issue/4/resolved',
          answered(401, '{"message":"You do not have permission"}'),
        );
      await openSeerr(tester, server, at: 'seerr/issues/4');

      await tapOn(tester, find.text('Resolve issue'));

      expect(
        find.textContaining('Metropolis was not changed.'),
        findsOneWidget,
      );
    });

    testWidgets('adds a comment once and empties the box', (tester) async {
      final server = _server()
        ..held['POST api/v1/issue/4/comment'] = Completer<void>();
      await openSeerr(tester, server, at: 'seerr/issues/4');
      expect(filledEnabled(tester, 'Add comment'), isFalse);

      await tester.enterText(find.byType(TextField), ' Looking into it ');
      await tester.pump();
      await tester.tap(filledButton('Add comment'));
      await tester.pump();
      expect(filledEnabled(tester, 'Sending comment'), isFalse);
      server.held['POST api/v1/issue/4/comment']!.complete();
      await tester.pumpAndSettle();

      expect(sent(server.writes.single), {'message': 'Looking into it'});
      expect(find.text('Comment added.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(server.reads('issue/4'), hasLength(2));
    });

    testWidgets('sends one comment for two taps in a frame', (tester) async {
      final server = _server()
        ..held['POST api/v1/issue/4/comment'] = Completer<void>();
      await openSeerr(tester, server, at: 'seerr/issues/4');
      await tester.enterText(find.byType(TextField), 'Once');
      await tester.pump();

      await tester.tap(filledButton('Add comment'));
      await tester.tap(filledButton('Add comment'));
      await tester.pump();
      server.held['POST api/v1/issue/4/comment']!.complete();
      await tester.pumpAndSettle();

      expect(server.writes, hasLength(1));
    });

    testWidgets('keeps a comment on its way over leaving the screen', (
      tester,
    ) async {
      final server = _server()
        ..held['POST api/v1/issue/4/comment'] = Completer<void>();
      final router = await openSeerr(tester, server, at: 'seerr/issues');
      unawaited(router.push('/instances/i1/seerr/issues/4'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Once');
      await tester.pump();
      await tester.tap(filledButton('Add comment'));
      await tester.pump();

      router.pop();
      await tester.pumpAndSettle();
      unawaited(router.push('/instances/i1/seerr/issues/4'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Twice');
      await tester.pump();

      expect(filledEnabled(tester, 'Sending comment'), isFalse);
      server.held['POST api/v1/issue/4/comment']!.complete();
      await tester.pumpAndSettle();
      expect(server.writes, hasLength(1));
      expect(filledEnabled(tester, 'Add comment'), isTrue);
    });

    testWidgets('asks before sending a comment again', (tester) async {
      final server = _server()
        ..set('POST api/v1/issue/4/comment', unsent(const OutcomeUnknown()));
      await openSeerr(tester, server, at: 'seerr/issues/4');
      await tester.enterText(find.byType(TextField), 'Still broken');
      await tester.pump();

      await tapOn(tester, filledButton('Add comment'));
      expect(
        find.textContaining('It is not known whether the comment arrived.'),
        findsOneWidget,
      );
      expect(find.text('Still broken'), findsOneWidget);
      await tapOn(tester, find.byIcon(Icons.close));

      await tapOn(tester, filledButton('Add comment'));
      expect(find.text('Send the comment?'), findsOneWidget);
      await tapOn(tester, find.text('Cancel'));
      expect(server.writes, hasLength(1));

      await tapOn(tester, filledButton('Add comment'));
      await tapOn(tester, filledButton('Send again'));
      expect(server.writes, hasLength(2));
    });

    testWidgets('a path that names no issue says so', (tester) async {
      await openSeerr(tester, _server(), at: 'seerr/issues/x');

      expect(find.byType(ItemGoneView), findsOneWidget);
    });
  });

  group('report', () {
    const title = 'seerr/titles/movie/19';
    const report = '$title/issue';

    testWidgets('files an issue and returns to the title', (tester) async {
      final server = _server();
      await openSeerr(tester, server, at: title);
      await tapOn(tester, find.text('Report an issue'));
      expect(filledEnabled(tester, 'Send report'), isFalse);

      await tapOn(tester, find.text('Subtitles'));
      await tester.enterText(find.byType(TextField), 'Out of step');
      await tester.pump();
      await tapOn(tester, filledButton('Send report'));

      expect(sent(server.writes.single), {
        'issueType': 3,
        'message': 'Out of step',
        'mediaId': 4,
      });
      expect(find.text('Reported the issue with Metropolis.'), findsOneWidget);
      expect(find.text('Send report'), findsNothing);
      expect(find.text('Standard'), findsOneWidget);
    });

    testWidgets('asks before sending a report again', (tester) async {
      final server = _server()
        ..set('POST api/v1/issue', unsent(const OutcomeUnknown()));
      await openSeerr(tester, server, at: report);
      await tester.enterText(find.byType(TextField), 'No sound');
      await tester.pump();

      await tapOn(tester, filledButton('Send report'));
      await tapOn(tester, find.byIcon(Icons.close));
      await tapOn(tester, filledButton('Send report'));
      await tapOn(tester, find.text('Cancel'));

      expect(server.writes, hasLength(1));
    });

    testWidgets('is not offered without the permission', (tester) async {
      final server = _server(me: _me(_member, Bits.request));

      await openSeerr(tester, server, at: title);
      expect(find.text('Report an issue'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await openSeerr(tester, server, at: report);
      expect(find.text('Your account may not report issues.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('is not offered for a title the server does not know', (
      tester,
    ) async {
      final server = _server()
        ..set(
          'GET api/v1/movie/19',
          json(_movie(19, 'Metropolis')..remove('mediaInfo')),
        );

      await openSeerr(tester, server, at: title);
      expect(find.text('Report an issue'), findsNothing);
      await tester.pumpWidget(const SizedBox());

      await openSeerr(tester, server, at: report);
      expect(
        find.text('Issues can be reported only for titles the server knows.'),
        findsOneWidget,
      );
    });
  });

  for (final path in [
    'seerr/discover',
    'seerr/requests',
    'seerr/issues',
    'seerr/issues/4',
    'seerr/titles/movie/19/issue',
  ]) {
    testWidgets('names everything that can be tapped on $path', (tester) async {
      final semantics = tester.ensureSemantics();
      final server = _server()
        ..set(
          'GET api/v1/discover/trending',
          json({
            'page': 1,
            'totalPages': 1,
            'results': [
              {..._movie(19, 'Metropolis'), 'mediaType': 'movie'},
            ],
          }),
        );

      await openSeerr(tester, server, at: path);

      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantics.dispose();
    });
  }

  for (final path in ['seerr/discover', 'seerr/requests', 'seerr/issues']) {
    testWidgets('a row of $path is one thing to read and tap', (tester) async {
      final semantics = tester.ensureSemantics();
      final server = _server()
        ..set(
          'GET api/v1/discover/trending',
          json({
            'page': 1,
            'totalPages': 1,
            'results': [
              {..._movie(19, 'Metropolis'), 'mediaType': 'movie'},
            ],
          }),
        );

      await openSeerr(tester, server, at: path);

      final row = tester.getSemantics(find.text('Metropolis'));
      expect(row.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(row.label, contains('Metropolis'));
      semantics.dispose();
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('fits a narrow screen with large text, $brightness', (
      tester,
    ) async {
      final router = await openSeerr(
        tester,
        _server(requests: [_request(10)]),
        size: const Size(320, 640),
        textScale: 2,
        brightness: brightness,
      );
      for (final path in [
        'seerr/requests',
        'seerr/issues',
        'seerr/issues/4',
        'seerr/titles/movie/19/issue',
      ]) {
        unawaited(router.push('/instances/i1/$path'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: path);
      }
      unawaited(router.push('/instances/i1/seerr/requests'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        _textButton('Delete'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(_textButton('Delete'));
      await tester.pumpAndSettle();
      await tapOn(tester, _textButton('Delete'));
      expect(tester.takeException(), isNull);
    });
  }
}
