import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

DiscoveryTitle title({
  DiscoveryMediaType type = DiscoveryMediaType.movie,
  Availability availability = Availability.unknown,
  RequestStatus? status,
}) => DiscoveryTitle(
  tmdbId: 1,
  mediaType: type,
  title: 'A title',
  availability: availability,
  availability4k: Availability.unknown,
  requestStatus: status,
);

const standard = {
  ServicePermission.requestMovies,
  ServicePermission.requestSeries,
};

void main() {
  RequestBlock? block(DiscoveryTitle of) =>
      of.requestBlock(standard, is4k: false);

  test('a movie that is there or asked for is not offered again', () {
    expect(block(title()), isNull);
    expect(
      block(title(availability: Availability.available)),
      RequestBlock.available,
    );
    expect(
      block(title(availability: Availability.processing)),
      RequestBlock.requested,
    );
    expect(block(title(status: RequestStatus.failed)), RequestBlock.requested);
    expect(block(title(status: RequestStatus.declined)), isNull);
    expect(block(title(availability: Availability.deleted)), isNull);
  });

  test('a series stays on offer unless blocklisted', () {
    const series = DiscoveryMediaType.series;
    expect(
      block(title(type: series, availability: Availability.available)),
      isNull,
    );
    expect(
      block(title(type: series, availability: Availability.blocklisted)),
      RequestBlock.blocklisted,
    );
  });

  test('each variant has its own permission and status', () {
    final asked = title(status: RequestStatus.pending);

    expect(asked.requestBlock(standard, is4k: true), RequestBlock.notPermitted);
    expect(
      asked.requestBlock({ServicePermission.request4kMovies}, is4k: true),
      isNull,
    );
    expect(asked.shows4k(standard), isFalse);
    expect(asked.shows4k({ServicePermission.request4kMovies}), isTrue);
    expect(asked.shows4k({ServicePermission.request4kSeries}), isFalse);
  });

  group('request plan', () {
    const series = DiscoveryMediaType.series;
    const movie = DiscoveryMediaType.movie;

    test('waits without an auto-approve right', () {
      for (final is4k in [false, true]) {
        for (final type in [movie, series]) {
          expect(
            title(type: type).requestPlan({
              ...standard,
              ServicePermission.manageRequests,
            }, is4k: is4k),
            RequestPlan.waiting,
          );
        }
      }
    });

    test('is approved at once with the matching right only', () {
      const rights = {
        (movie, false): ServicePermission.autoApproveMovies,
        (movie, true): ServicePermission.autoApprove4kMovies,
        (series, false): ServicePermission.autoApproveSeries,
        (series, true): ServicePermission.autoApprove4kSeries,
      };
      for (final MapEntry(key: (type, is4k), value: right) in rights.entries) {
        expect(
          title(type: type).requestPlan({right}, is4k: is4k),
          RequestPlan.approvedAtOnce,
        );
        for (final other in rights.values.where((one) => one != right)) {
          expect(
            title(type: type).requestPlan({other}, is4k: is4k),
            RequestPlan.waiting,
          );
        }
      }
    });
  });
}
