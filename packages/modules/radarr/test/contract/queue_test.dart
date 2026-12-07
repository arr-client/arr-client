import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';

import 'library_support.dart';

QueueProvider _queue(Harness harness) =>
    RadarrModule().capability<QueueProvider>(harness.context)!;

void main() {
  test('asks for the queue with the unmatched downloads', () async {
    final harness = Harness();

    expect(await succeed(_queue(harness).queue()), isEmpty);

    final request = harness.server.requests.single;
    expect(request.method, HttpMethod.get);
    expect(request.path, 'api/v3/queue');
    expect(request.query['includeUnknownMovieItems'], ['true']);
  });

  test('names the movie of each download, where there is one', () async {
    final wire = FakeRadarr.recordedQueue();
    final harness = Harness()..server.queue = FakeRadarr.recordedQueue();

    final items = await succeed(_queue(harness).queue());

    expect(items.map((item) => item.id), wire.map((record) => record['id']));
    expect(items.map((item) => item.itemRef), [
      movieRef(2),
      null,
      movieRef(6),
      movieRef(3),
    ]);
    expect(items.map((item) => item.parent), everyElement(isNull));
  });

  test('asks for the movie of each download', () async {
    final harness = Harness();

    await succeed(_queue(harness).queue());

    expect(harness.server.requests.single.query['includeMovie'], ['true']);
  });

  test('maps the embedded movie and the details of a download', () async {
    final harness = Harness();
    final recorded = FakeRadarr.recordedQueue();
    final movie = harness.server.movies.singleWhere((m) => m['id'] == 2);
    harness.server.queue = [
      {...recorded.first, 'movie': movie},
      ...recorded.skip(1),
    ];

    final items = await succeed(_queue(harness).queue());

    final first = items.first;
    expect(first.movie?.title, movie['title']);
    expect(first.movie?.year, movie['year']);
    expect(first.movie?.images, isNotEmpty);
    expect(first.title, recorded.first['title']);
    expect(first.details?.seriesTitle, movie['title']);
    expect(first.details?.languages, ['English']);
    expect(
      first.details?.customFormatScore,
      recorded.first['customFormatScore'],
    );
    expect(first.details?.added, DateTime.utc(2026, 11, 26, 12, 52, 7));
  });

  test('a download whose movie is unknown has no movie', () async {
    final harness = Harness()..server.queue = FakeRadarr.recordedQueue();

    final items = await succeed(_queue(harness).queue());

    final unknown = items.singleWhere((item) => item.itemRef == null);
    expect(unknown.movie, isNull);
    expect(unknown.details?.seriesTitle, isNull);
    expect(unknown.details?.languages, isEmpty);
  });

  test('passes on a failure', () async {
    const failure = AuthFailed();
    final harness = Harness()..server.down = failedAnswer(failure);

    expect(await failureOf(_queue(harness).queue()), same(failure));
  });
}
