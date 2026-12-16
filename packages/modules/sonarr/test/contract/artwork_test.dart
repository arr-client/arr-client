import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'overview_support.dart';
import 'support.dart';

final _from = DateTime.utc(2026);
final _to = DateTime.utc(2100);

Map<MediaImageType, MediaImage> _byType(List<MediaImage> images) => {
  for (final image in images) image.type: image,
};

void main() {
  test('the calendar asks for the screenshots of its episodes', () async {
    final server = FakeOverview();

    await ok(Harness(server: server).calendar.events(_from, _to));

    final query = server.asked('calendar').single.query;
    expect(query['includeEpisodeImages'], ['true']);
    expect(query['includeSeries'], ['true']);
  });

  test(
    'a calendar event has its series\' covers, read from the instance',
    () async {
      final events = await ok(
        Harness(server: FakeOverview()).calendar.events(_from, _to),
      );

      final art = _byType(events.first.images);
      final record = byId(
        records('overview_calendar'),
        events.first.itemRef.remoteId,
      );
      final id = (record['series']! as Map)['id'];
      expect(
        art[MediaImageType.poster]!.instancePath,
        'api/v3/mediacover/$id/poster.jpg',
      );
      expect(
        art[MediaImageType.clearlogo]!.instancePath,
        'api/v3/mediacover/$id/clearlogo.png',
      );
      expect(art[MediaImageType.poster]!.remoteUrl?.host, 'redacted.invalid');
    },
  );

  test(
    'an episode with a screenshot has it first, by public address only',
    () async {
      final server = FakeOverview();
      server.calendar.first['images'] = [
        {
          'coverType': 'screenshot',
          'remoteUrl': 'https://redacted.invalid/s.jpg',
        },
      ];

      final events = await ok(
        Harness(server: server).calendar.events(_from, _to),
      );

      final shot = events
          .firstWhere(
            (event) => event.itemRef.remoteId == server.calendar.first['id'],
          )
          .images
          .first;
      expect(shot.type, MediaImageType.screenshot);
      expect(shot.instancePath, isNull);
      expect(shot.remoteUrl?.path, '/s.jpg');
    },
  );

  test('a wanted episode carries its series\' artwork', () async {
    final page = await ok(Harness(server: FakeOverview()).wanted.missing());

    for (final item in page.items) {
      expect(
        _byType(item.images)[MediaImageType.poster]?.instancePath,
        matches(RegExp(r'^api/v3/mediacover/\d+/poster\.jpg$')),
      );
    }
  });

  test('a wanted page says how many episodes are missing in all', () async {
    final server = FakeOverview();

    final page = await ok(Harness(server: server).wanted.missing());

    expect(page.total, server.missing.length);
    expect(page.items.length, lessThanOrEqualTo(page.total!));
  });

  test('a history event embeds the artwork of its series', () async {
    final events = (await ok(
      Harness(server: FakeOverview()).history.history(withEpisodes: true),
    )).items;

    for (final event in events) {
      expect(
        _byType(event.episode!.images)[MediaImageType.poster]?.instancePath,
        startsWith('api/v3/mediacover/'),
      );
    }
  });

  test('an import in the calendar has the artwork of its series', () async {
    final imports = await ok(
      Harness(server: FakeOverview()).calendar.recentlyAdded(),
    );

    expect(imports, isNotEmpty);
    for (final item in imports) {
      expect(
        _byType(item.images)[MediaImageType.poster]?.instancePath,
        startsWith('api/v3/mediacover/'),
      );
    }
  });

  test(
    'without an id of the series nothing is read from the instance',
    () async {
      final server = FakeOverview();
      final record = server.calendar.first;
      record['series'] = {'images': (record['series']! as Map)['images']};

      final events = await ok(
        Harness(server: server).calendar.events(_from, _to),
      );

      final event = events.firstWhere(
        (event) => event.itemRef.remoteId == record['id'],
      );
      expect(event.images, isNotEmpty);
      expect(
        event.images.where((image) => image.instancePath != null),
        isEmpty,
      );
    },
  );
}
