import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/src/screens/artist_steps.dart';

import 'support.dart';
import 'versions_test.dart' show VersionServer;

Future<void> _steps(Harness harness, List<Map<String, Object?>> raw) async {
  await ok(harness.library.list());
  final saved = await ok(harness.library.cachedList());
  final ordered = [...raw]
    ..sort((a, b) {
      final byName = '${a['sortName']}'.toLowerCase().compareTo(
        '${b['sortName']}'.toLowerCase(),
      );
      return byName != 0
          ? byName
          : (a['id']! as int).compareTo(b['id']! as int);
    });

  expect(ordered.length, greaterThan(1));
  for (var index = 0; index < ordered.length; index++) {
    final steps = artistNeighbours(
      saved!.value,
      artistRef(ordered[index]['id']! as int),
    );
    expect(
      steps.previous?.ref,
      index == 0 ? isNull : artistRef(ordered[index - 1]['id']! as int),
    );
    expect(
      steps.next?.ref,
      index == ordered.length - 1
          ? isNull
          : artistRef(ordered[index + 1]['id']! as int),
    );
  }
}

void main() {
  test('the saved library of Lidarr 3.1.6.5079 steps through every artist', () {
    final harness = Harness();
    return _steps(harness, harness.server.artists);
  });

  test('the saved library of Lidarr 2.0.7.3849 steps through every artist', () {
    final server = VersionServer('2.0.7.3849');
    return _steps(
      Harness(server: server, version: '2.0.7.3849'),
      server.list('artist'),
    );
  });
}
