import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

MediaFile _file(int id, {required bool below}) =>
    MediaFile(id: id, path: '/file/$id', size: 1, qualityCutoffNotMet: below);

void main() {
  test('counts the files whose cutoff is not met', () {
    expect(<MediaFile>[].belowCutoff, 0);
    expect([_file(1, below: false)].belowCutoff, 0);
    expect([_file(1, below: true), _file(2, below: false)].belowCutoff, 1);
    expect([_file(1, below: true), _file(2, below: true)].belowCutoff, 2);
  });
}
