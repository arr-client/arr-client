import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/readarr_module.dart';

import 'support.dart';

typedef _Change = ServiceResult<void> Function(Harness harness);

const _two = [
  ItemRef(instanceId: instanceId, kind: MediaKind.author, remoteId: 1),
  ItemRef(instanceId: instanceId, kind: MediaKind.author, remoteId: 2),
];

final _changes = <String, _Change>{
  'monitoring an author': (harness) =>
      harness.library.setMonitored(author(), true),
  'an edit of an author': (harness) => harness.library.edit(
    authorRef(1),
    const ItemEdit(qualityProfileId: 2, tagIds: {1}),
  ),
  'an edit of several authors': (harness) => harness.library.bulkEdit([
    authorRef(1),
  ], const BulkEdit(qualityProfileId: 2)),
};

final _recorded = {
  'a refresh of one author': 'command_list_refresh_author',
  'a refresh of some authors': 'command_list_bulk_refresh_author',
  'a refresh of all authors': 'command_list_refresh_all_authors',
};

Harness _refreshing(String fixture, {String? status}) {
  final harness = Harness();
  harness.server.commands = [
    for (final command in records(fixture))
      if (status != null && command['status'] == 'started')
        {...command, 'status': status}
      else
        command,
  ];
  return harness;
}

Future<String> _said(WidgetTester tester, ServiceFailure failure) async {
  late String said;
  await tester.pumpWidget(
    Localizations(
      locale: const Locale('en'),
      delegates: const [
        ReadarrLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      child: Builder(
        builder: (context) {
          said = (failure as NotReady).reason(context);
          return const SizedBox();
        },
      ),
    ),
  );
  return said;
}

void main() {
  for (final MapEntry(key: refresh, value: fixture) in _recorded.entries) {
    for (final MapEntry(key: what, value: change) in _changes.entries) {
      test('$what sends nothing during $refresh', () async {
        final harness = _refreshing(fixture);

        expect(await failureOf(change(harness)), isA<NotReady>());

        expect(harness.server.writes, isEmpty);
        expect(harness.asked, [
          line(HttpMethod.get, 'command'),
          line(HttpMethod.get, 'author'),
        ]);
      });

      test('$what is sent once $refresh has ended', () async {
        final harness = _refreshing(fixture, status: 'completed');

        await ok(change(harness));

        expect(harness.server.writes, hasLength(1));
      });
    }
  }

  test('a queued refresh refuses the change too', () async {
    final harness = _refreshing(
      'command_list_refresh_author',
      status: 'queued',
    );

    expect(
      await failureOf(harness.library.setMonitored(author(), true)),
      isA<NotReady>(),
    );

    expect(harness.server.writes, isEmpty);
  });

  test('a refresh of another author leaves the change alone', () async {
    final harness = _refreshing('command_list_refresh_author');

    await ok(harness.library.setMonitored(author(2), true));

    expect(harness.asked, [
      line(HttpMethod.get, 'command'),
      line(HttpMethod.get, 'author/2'),
      line(HttpMethod.put, 'author/2'),
    ]);
  });

  test('a scan of the folders alone leaves the change alone', () async {
    final harness = Harness()
      ..server.commands = [
        for (final command in records('command_list_refresh_author'))
          if (command['name'] == 'RescanFolders')
            {...command, 'status': 'started'},
      ];

    await ok(
      harness.library.edit(authorRef(1), const ItemEdit(monitored: true)),
    );

    expect(harness.server.writes, hasLength(1));
  });

  test(
    'no command at all leaves the change alone and reads nothing more',
    () async {
      final harness = Harness();

      await ok(harness.library.setMonitored(author(), true));

      expect(harness.asked, [
        line(HttpMethod.get, 'command'),
        line(HttpMethod.get, 'author/1'),
        line(HttpMethod.put, 'author/1'),
      ]);
    },
  );

  test('a selection is refused whole when one of it is refreshed', () async {
    final harness = _refreshing('command_list_refresh_author');

    expect(
      await failureOf(
        harness.library.bulkEdit(_two, const BulkEdit(qualityProfileId: 2)),
      ),
      isA<NotReady>(),
    );

    expect(harness.server.writes, isEmpty);
  });

  test('an edit that changes nothing is not refused', () async {
    final harness = _refreshing('command_list_refresh_author');

    await ok(harness.library.edit(authorRef(1), const ItemEdit()));
    await ok(harness.library.bulkEdit([authorRef(1)], const BulkEdit()));

    expect(harness.server.requests, isEmpty);
  });

  test('a selection of none sends nothing and reads nothing', () async {
    final harness = _refreshing('command_list_refresh_author');

    await ok(harness.library.bulkEdit([], const BulkEdit(monitored: true)));

    expect(harness.server.requests, isEmpty);
  });

  test('sends nothing when the commands cannot be read', () async {
    final harness = _refreshing('command_list_refresh_author');
    harness.server.overrides['command'] = FakeReadarr.body('', status: 500);

    expect(
      await failureOf(harness.library.setMonitored(author(), true)),
      isA<ServerError>(),
    );

    expect(harness.server.writes, isEmpty);
  });

  test('sends nothing when the authors cannot be read', () async {
    final harness = _refreshing('command_list_refresh_author');
    harness.server.overrides['author'] = FakeReadarr.body('', status: 500);

    expect(
      await failureOf(harness.library.setMonitored(author(), true)),
      isA<ServerError>(),
    );

    expect(harness.server.writes, isEmpty);
  });

  test('a book is monitored during a refresh of its author', () async {
    final harness = _refreshing('command_list_refresh_author');

    await ok(harness.library.setMonitored(book(), true));

    expect(harness.asked, [line(HttpMethod.put, 'book/monitor')]);
  });

  test('a monitoring option is applied during a refresh', () async {
    final harness = _refreshing('command_list_refresh_author');

    await ok(harness.library.applyMonitorOption(authorRef(1), 'all'));

    expect(harness.asked, [line(HttpMethod.post, 'bookshelf')]);
  });

  testWidgets('says the refresh may undo the change, naming the author', (
    tester,
  ) async {
    final harness = _refreshing('command_list_refresh_author');
    final failure = await failureOf(
      harness.library.setMonitored(author(), true),
    );

    final said = await _said(tester, failure);

    final name = byId(harness.server.authors, 1)['authorName'];
    expect(said, startsWith('Readarr is refreshing $name (running).'));
    expect(said, contains('can be undone'));
    expect(said, contains('nothing was sent'));
  });

  testWidgets('says the refresh is queued', (tester) async {
    final harness = _refreshing(
      'command_list_refresh_author',
      status: 'queued',
    );
    final failure = await failureOf(
      harness.library.setMonitored(author(), true),
    );

    expect(await _said(tester, failure), contains('(queued)'));
  });

  testWidgets('says how many of a selection are refreshed', (tester) async {
    final harness = _refreshing('command_list_refresh_all_authors');
    final failure = await failureOf(
      harness.library.bulkEdit(_two, const BulkEdit(qualityProfileId: 2)),
    );

    final said = await _said(tester, failure);

    expect(
      said,
      startsWith('Readarr is refreshing 2 of the selected authors (running).'),
    );
    expect(said, contains('for any of them'));
  });

  testWidgets('says the first scan first when the author is new', (
    tester,
  ) async {
    final harness = _refreshing('command_list_refresh_author');
    byId(harness.server.authors, 1)['addOptions'] = <String, Object?>{
      'monitor': 'all',
    };
    final failure = await failureOf(
      harness.library.setMonitored(author(), true),
    );

    final said = await _said(tester, failure);

    final name = byId(harness.server.authors, 1)['authorName'];
    expect(said, startsWith('Readarr is still scanning $name.'));
    expect(harness.server.writes, isEmpty);
  });
}
