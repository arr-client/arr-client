import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

const _ref = DiscoveryRef(mediaType: DiscoveryMediaType.movie, tmdbId: 603);

TitleRequestEntry _entry(RequestStatus status, {required bool is4k}) =>
    TitleRequestEntry(status: status, is4k: is4k, requester: 'Ada');

void main() {
  test('has no request when it lists none', () {
    const found = TitleRequests(
      ref: _ref,
      availability: Availability.unknown,
      availability4k: Availability.unknown,
    );

    expect(found.isEmpty, isTrue);
    expect(found.newest(is4k: false), isNull);
    expect(found.newest(is4k: true), isNull);
  });

  test('gives the first entry of each version, which is the newest', () {
    final found = TitleRequests(
      ref: _ref,
      availability: Availability.pending,
      availability4k: Availability.pending,
      entries: [
        _entry(RequestStatus.failed, is4k: true),
        _entry(RequestStatus.approved, is4k: false),
        _entry(RequestStatus.pending, is4k: false),
        _entry(RequestStatus.completed, is4k: true),
      ],
    );

    expect(found.isEmpty, isFalse);
    expect(found.newest(is4k: false)?.status, RequestStatus.approved);
    expect(found.newest(is4k: true)?.status, RequestStatus.failed);
  });
}
