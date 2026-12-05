import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/testing/accessibility.dart';

import '../contract/support.dart';
import 'support.dart';

class FilesServer extends FakeSonarr {
  Result<ServiceResponse, HttpError>? writeAnswer;

  Completer<void>? holdFiles;

  final changes = <Object?>[];

  final deletions = <Object?>[];

  List<Map<String, Object?>> get files => episodeFiles[1]!;

  @override
  Future<Result<ServiceResponse, HttpError>> send(
    ServiceRequest request,
  ) async {
    final path = request.path.replaceFirst('api/v3/', '');
    if (request.method == HttpMethod.get) {
      switch (path) {
        case 'qualitydefinition':
          requests.add(request);
          return overrides[path] ??
              FakeSonarr.body(
                jsonEncode(records('activity_qualitydefinition')),
              );
        case 'language':
          requests.add(request);
          return FakeSonarr.body(jsonEncode(records('activity_language')));
      }
      if (path == 'episodefile') await holdFiles?.future;
      return super.send(request);
    }
    requests.add(request);
    expect(path, 'episodefile/bulk');
    final body = jsonDecode(jsonEncode((request.body! as JsonBody).value));
    if (writeAnswer case final answer?) return answer;
    if (request.method == HttpMethod.put) {
      changes.add(body);
      for (final change
          in (body as List<Object?>).cast<Map<String, Object?>>()) {
        final file = files.singleWhere((file) => file['id'] == change['id']);
        for (final field in ['quality', 'languages', 'releaseGroup']) {
          if (change.containsKey(field)) file[field] = change[field];
        }
      }
      return FakeSonarr.body('[]', status: 202, write: true);
    }
    deletions.add(body);
    final ids =
        ((body! as Map<String, Object?>)['episodeFileIds']! as List<Object?>)
            .cast<int>();
    files.removeWhere((file) => ids.contains(file['id']));
    for (final episode in episodes[1]!) {
      if (ids.contains(episode['episodeFileId'])) {
        episode['hasFile'] = false;
        episode['episodeFileId'] = 0;
      }
    }
    return FakeSonarr.body('{}', write: true);
  }
}

const _files = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/files',
);

const _seasonFiles = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/1/files',
);

const _specialsFiles = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/0/files',
);

const _series = ModuleRoute(instanceId: instanceId, path: 'sonarr/series/1');

const _season = ModuleRoute(
  instanceId: instanceId,
  path: 'sonarr/series/1/seasons/1',
);

void main() {
  late FilesServer server;
  late Screens screens;

  setUp(() {
    server = FilesServer();
    screens = Screens(server: server);
  });

  Future<void> open(WidgetTester tester, ModuleRoute route) async {
    useScreenSize(tester, 412, 4000);
    await screens.open(tester, route);
  }

  Finder checkboxOf(String file) => find.byWidgetPredicate(
    (widget) => widget is Checkbox && widget.semanticLabel == 'Select $file',
  );

  Future<void> tick(WidgetTester tester, List<String> names) async {
    for (final name in names) {
      await tester.tap(checkboxOf(name));
      await tester.pump();
    }
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> change(
    WidgetTester tester, {
    String? quality,
    String? group,
    String? language,
  }) async {
    await tap(tester, 'Change quality, language or release group');
    if (quality != null) {
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(quality).last);
      await tester.pumpAndSettle();
    }
    if (group != null) {
      await tester.enterText(find.byType(TextField), group);
      await tester.pump();
    }
    if (language != null) {
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text(language));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.text('Review changes'));
    await tap(tester, 'Review changes');
  }

  group('the list', () {
    testWidgets('shows each file of the series with what Sonarr records '
        'about it', (tester) async {
      await open(tester, _files);

      expect(find.text('Episode files'), findsOneWidget);
      expect(find.text('redacted-60'), findsOneWidget);
      expect(find.text('redacted-65'), findsOneWidget);
      expect(find.text('redacted-76'), findsOneWidget);
      expect(find.text('Season 1, episode 1'), findsOneWidget);
      expect(find.text('Season 1, episode 2'), findsOneWidget);
      expect(find.text('Season 1, episode 5'), findsOneWidget);
      expect(
        find.textContaining('HDTV-720p · English · redacted-8'),
        findsNWidgets(3),
      );
      expect(find.text('Cutoff not met'), findsNWidgets(3));
      expect(find.text('No file selected'), findsOneWidget);
      expect(
        find.text('Change quality, language or release group'),
        findsNothing,
      );
      expect(
        server.requests.map((request) => request.path),
        contains('api/v3/episodefile'),
      );
    });

    testWidgets('names a file that meets its cutoff in words as well as '
        'colour', (tester) async {
      server.files.first['qualityCutoffNotMet'] = false;
      await open(tester, _files);

      expect(find.text('Cutoff met'), findsOneWidget);
      expect(find.text('Cutoff not met'), findsNWidgets(2));
    });

    testWidgets('of a season holds that season alone, and says so when '
        'there is none', (tester) async {
      server.files.last['seasonNumber'] = 2;
      await open(tester, _seasonFiles);

      expect(find.text('Episode files · Season 1'), findsOneWidget);
      expect(find.text('redacted-60'), findsOneWidget);
      expect(find.text('redacted-76'), findsNothing);

      await open(tester, _specialsFiles);

      expect(find.text('No episode files'), findsOneWidget);
    });

    testWidgets('is opened from the menu of a series and from a season', (
      tester,
    ) async {
      await open(tester, _series);
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      await tap(tester, 'Manage episode files');

      expect(find.text('redacted-60'), findsOneWidget);
      await screens.back(tester);
      await screens.open(tester, _season);
      await tap(tester, 'Manage episode files');

      expect(find.text('Episode files · Season 1'), findsOneWidget);
      expect(find.text('redacted-76'), findsOneWidget);
    });

    testWidgets('says why it is empty when the server cannot be reached', (
      tester,
    ) async {
      server.goOffline();
      await open(tester, _files);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('redacted-60'), findsNothing);
    });

    testWidgets('selects all and clears, and a tap on the row ticks it', (
      tester,
    ) async {
      await open(tester, _files);

      await tap(tester, 'Select all');
      expect(find.text('3 files selected'), findsOneWidget);
      expect(find.text('Select all'), findsNothing);

      await tap(tester, 'Clear selection');
      expect(find.text('No file selected'), findsOneWidget);

      await tap(tester, 'redacted-65');
      expect(find.text('1 file selected'), findsOneWidget);
      expect(tester.widget<Checkbox>(checkboxOf('redacted-65')).value, isTrue);
    });

    testWidgets('shows the facts of one file, with its path read-only', (
      tester,
    ) async {
      server.files.first
        ..['customFormats'] = [
          {'id': 3, 'name': 'Remux Tier'},
        ]
        ..['customFormatScore'] = 175
        ..['sceneName'] = 'Show.S01E01.720p-redacted-8'
        ..['mediaInfo'] = {
          'audioChannels': 2,
          'audioCodec': 'AAC',
          'audioLanguages': 'eng',
          'videoCodec': 'x264',
          'resolution': '1280x720',
          'runTime': '0:05',
          'subtitles': 'eng',
        };
      await open(tester, _files);

      await tester.tap(find.byTooltip('Details of redacted-60'));
      await tester.pumpAndSettle();

      expect(find.text('File details'), findsOneWidget);
      expect(find.text('Path (cannot be changed here)'), findsOneWidget);
      expect(find.text('/redacted/61.mkv'), findsOneWidget);
      expect(find.text('Remux Tier'), findsOneWidget);
      expect(find.text('175'), findsOneWidget);
      expect(find.text('x264 1280x720'), findsOneWidget);
      expect(find.text('AAC 2.0 eng'), findsOneWidget);
      expect(find.text('Subtitles'), findsOneWidget);
      expect(find.text('Show.S01E01.720p-redacted-8'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Added'), findsOneWidget);
      expect(find.text('Release group'), findsOneWidget);
      expect(server.writes, isEmpty);
    });
  });

  group('changing files', () {
    testWidgets('sets the quality and release group of the selection after '
        'a confirmation that counts them', (tester) async {
      await open(tester, _files);
      await tick(tester, ['redacted-60', 'redacted-76']);

      await change(tester, quality: 'Bluray-1080p', group: 'NEWGROUP');

      expect(find.text('Change these files?'), findsOneWidget);
      expect(
        find.textContaining(
          'The server sets the quality to '
          'Bluray-1080p · release group to NEWGROUP of 2 files.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('files on disk are not touched'),
        findsOneWidget,
      );
      expect(find.text('redacted-60\nredacted-76'), findsOneWidget);
      expect(server.writes, isEmpty);

      await tap(tester, 'Change files');

      expect(server.writes.single.method, HttpMethod.put);
      expect(server.writes.single.path, 'api/v3/episodefile/bulk');
      final sent = (server.changes.single! as List<Object?>)
          .cast<Map<String, Object?>>();
      expect([for (final file in sent) file['id']], [1, 4]);
      for (final file in sent) {
        expect(file.keys.toSet(), {'id', 'quality', 'releaseGroup'});
        expect(file['releaseGroup'], 'NEWGROUP');
        expect(
          ((file['quality']! as Map<String, Object?>)['quality']!
              as Map<String, Object?>)['name'],
          'Bluray-1080p',
        );
        expect((file['quality']! as Map<String, Object?>)['revision'], {
          'version': 1,
          'real': 0,
          'isRepack': false,
        });
      }
      expect(find.text('2 files were changed'), findsOneWidget);
      expect(find.text('No file selected'), findsOneWidget);
      expect(
        find.textContaining('Bluray-1080p · English · NEWGROUP'),
        findsNWidgets(2),
      );
      expect(
        find.textContaining('HDTV-720p · English · redacted-8'),
        findsOneWidget,
      );
    });

    testWidgets('sets the languages when asked to, and only then', (
      tester,
    ) async {
      await open(tester, _files);
      await tick(tester, ['redacted-65']);

      await tap(tester, 'Change quality, language or release group');
      expect(find.text('Review changes'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull,
      );
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(find.text('Choose at least one language'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull,
      );
      await tester.tap(find.text('German'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Review changes'));
      await tap(tester, 'Review changes');
      await tap(tester, 'Change files');

      expect(server.changes.single, [
        {
          'id': 2,
          'languages': [
            {'id': 4, 'name': 'German'},
          ],
        },
      ]);
      expect(find.text('1 file was changed'), findsOneWidget);
      expect(
        find.textContaining('HDTV-720p · German · redacted-8'),
        findsOneWidget,
      );
    });

    testWidgets('offers no way to change a path or move a file', (
      tester,
    ) async {
      await open(tester, _files);
      await tick(tester, ['redacted-65']);
      await tap(tester, 'Change quality, language or release group');

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Release group'), findsWidgets);
      expect(find.textContaining('Path'), findsNothing);
      expect(find.textContaining('folder'), findsNothing);
      expect(find.textContaining('Move'), findsNothing);
    });

    testWidgets('sends nothing when the confirmation is cancelled', (
      tester,
    ) async {
      await open(tester, _files);
      await tick(tester, ['redacted-65']);

      await change(tester, group: 'NEWGROUP');
      await tap(tester, 'Cancel');

      expect(server.writes, isEmpty);
      expect(find.text('1 file selected'), findsOneWidget);
    });

    testWidgets('keeps the failed files in the list, marked and named, with '
        'the selection', (tester) async {
      server.writeAnswer = FakeSonarr.body(
        '[{"errorMessage": "Release group is too long"}]',
        status: 400,
        write: true,
      );
      await open(tester, _files);
      await tick(tester, ['redacted-60', 'redacted-65']);

      await change(tester, group: 'NEWGROUP');
      await tap(tester, 'Change files');

      expect(find.textContaining('Release group is too long'), findsOneWidget);
      expect(
        find.text('The last action did not go through for these 2 files'),
        findsOneWidget,
      );
      expect(find.text('Last action failed'), findsNWidgets(2));
      expect(find.text('redacted-60'), findsNWidgets(2));
      expect(find.text('redacted-76'), findsOneWidget);
      expect(find.text('2 files selected'), findsOneWidget);
      expect(server.writes.length, 1);
    });

    testWidgets('does not say it failed when the outcome is unknown, and '
        'reads the files again', (tester) async {
      server.writeAnswer = const Err(HttpError(OutcomeUnknown()));
      await open(tester, _files);
      await tick(tester, ['redacted-60']);
      final reads = server.requests
          .where((request) => request.path == 'api/v3/episodefile')
          .length;

      await change(tester, group: 'NEWGROUP');
      await tap(tester, 'Change files');

      expect(find.textContaining('may or may not'), findsOneWidget);
      expect(find.text('Last action failed'), findsNothing);
      expect(server.writes.length, 1);
      expect(
        server.requests
            .where((request) => request.path == 'api/v3/episodefile')
            .length,
        greaterThan(reads),
      );
    });

    testWidgets('says so when the server cannot list its qualities', (
      tester,
    ) async {
      server.overrides['qualitydefinition'] = FakeSonarr.body('', status: 500);
      await open(tester, _files);
      await tick(tester, ['redacted-60']);

      await tap(tester, 'Change quality, language or release group');

      expect(find.textContaining('could not be loaded'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(server.writes, isEmpty);
    });
  });

  group('deleting files', () {
    testWidgets('names the files and the consequence before it sends '
        'anything', (tester) async {
      await open(tester, _files);
      await tick(tester, ['redacted-60', 'redacted-65']);

      await tap(tester, 'Delete selected files');

      expect(find.text('Delete 2 files?'), findsOneWidget);
      expect(find.text('redacted-60\nredacted-65'), findsOneWidget);
      expect(
        find.textContaining('deletes these 2 files from its disk'),
        findsOneWidget,
      );
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(server.writes, isEmpty);

      await tap(tester, 'Cancel');

      expect(server.writes, isEmpty);
      expect(find.text('2 files selected'), findsOneWidget);
    });

    testWidgets('names five files and counts the rest', (tester) async {
      for (var id = 10; id < 14; id++) {
        server.files.add({
          ...server.files.first,
          'id': id,
          'relativePath': 'extra-$id',
        });
      }
      await open(tester, _files);
      await tap(tester, 'Select all');

      await tap(tester, 'Delete selected files');

      expect(find.textContaining('and 2 more'), findsOneWidget);
      expect(find.text('Delete 7 files?'), findsOneWidget);
    });

    testWidgets('deletes only the selection with one request, and the list '
        'shows what is left', (tester) async {
      await open(tester, _files);
      await tick(tester, ['redacted-60', 'redacted-65']);

      await tap(tester, 'Delete selected files');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete selected files'),
        ),
      );
      await tester.pumpAndSettle();

      expect(server.writes.single.method, HttpMethod.delete);
      expect(server.writes.single.path, 'api/v3/episodefile/bulk');
      expect(server.deletions.single, {
        'episodeFileIds': [1, 2],
      });
      expect(find.text('2 files were deleted'), findsOneWidget);
      expect(find.text('redacted-60'), findsNothing);
      expect(find.text('redacted-65'), findsNothing);
      expect(find.text('redacted-76'), findsOneWidget);
      expect(find.text('No file selected'), findsOneWidget);
    });

    testWidgets('locks every action from the confirmation on, so a second '
        'confirmation cannot send the deletion twice', (tester) async {
      await open(tester, _files);
      await tick(tester, ['redacted-60']);
      await tap(tester, 'Delete selected files');
      final held = server.holdFiles = Completer<void>();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete selected files'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(server.writes, isEmpty);
      for (final label in [
        'Delete selected files',
        'Change quality, language or release group',
      ]) {
        final button = tester.widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text(label),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        );
        expect(button.onPressed, isNull);
      }
      expect(
        tester.widget<Checkbox>(checkboxOf('redacted-60')).onChanged,
        isNull,
      );

      held.complete();
      server.holdFiles = null;
      await tester.pumpAndSettle();

      expect(server.writes.length, 1);
      expect(server.deletions.length, 1);
    });

    testWidgets('frees the actions again when the list cannot be read before '
        'the deletion', (tester) async {
      await open(tester, _files);
      await tick(tester, ['redacted-60']);
      await tap(tester, 'Delete selected files');
      server.overrides['episodefile'] = FakeSonarr.body('', status: 500);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete selected files'),
        ),
      );
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(
        find.textContaining('the file could no longer be confirmed'),
        findsOneWidget,
      );
      server.overrides.clear();
      await tap(tester, 'Retry');

      final button = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Delete selected files'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      expect(button.onPressed, isNotNull);
      expect(
        tester.widget<Checkbox>(checkboxOf('redacted-60')).onChanged,
        isNotNull,
      );
    });

    testWidgets('deletes nothing when the server lists another file by now', (
      tester,
    ) async {
      await open(tester, _files);
      await tick(tester, ['redacted-60']);
      await tap(tester, 'Delete selected files');
      server.files.first['path'] = '/redacted/other.mkv';

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete selected files'),
        ),
      );
      await tester.pumpAndSettle();

      expect(server.writes, isEmpty);
      expect(
        find.textContaining('the file could no longer be confirmed'),
        findsOneWidget,
      );
    });

    testWidgets('keeps the files that could not be deleted, marked', (
      tester,
    ) async {
      server.writeAnswer = FakeSonarr.body(
        '{"message":"Access denied"}',
        status: 500,
        write: true,
      );
      await open(tester, _files);
      await tick(tester, ['redacted-76']);

      await tap(tester, 'Delete selected files');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete selected files'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('The last action did not go through for this file'),
        findsOneWidget,
      );
      expect(find.text('Last action failed'), findsOneWidget);
      expect(find.text('redacted-76'), findsNWidgets(2));
      expect(find.text('1 file selected'), findsOneWidget);
    });
  });
}
