import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/src/screens/author_steps.dart';

import 'support.dart';

Future<void> _steps(String version) async {
  final server = FakeReadarr();
  server.authors
    ..clear()
    ..addAll(records('author', version));
  final harness = Harness(server: server);
  await ok(harness.library.list());
  final saved = await ok(harness.library.cachedList());
  final ordered = [...server.authors]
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
    final steps = authorNeighbours(
      saved!.value,
      authorRef(ordered[index]['id']! as int),
    );
    expect(
      steps.previous?.ref,
      index == 0 ? isNull : authorRef(ordered[index - 1]['id']! as int),
    );
    expect(
      steps.next?.ref,
      index == ordered.length - 1
          ? isNull
          : authorRef(ordered[index + 1]['id']! as int),
    );
  }
}

void main() {
  test(
    'the saved library of Readarr 0.4.18.2805 steps through every author',
    () => _steps(recordedVersion),
  );

  test(
    'the saved library of Bookshelf 0.4.21.182 steps through every author',
    () => _steps(bookshelfVersion),
  );
}
