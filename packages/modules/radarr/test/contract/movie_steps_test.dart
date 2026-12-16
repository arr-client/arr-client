import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/src/screens/movie_steps.dart';

import 'library_support.dart';

const _versions = ['5.6.0.8846', '7.0.3.10918'];

Future<void> _steps(String version) async {
  final recorded =
      (jsonDecode(
                File('test/fixtures/versions/$version/movie.json')
                    .readAsStringSync(),
              )!
              as List<Object?>)
          .cast<Map<String, Object?>>();
  final server = FakeRadarr()..movies = recorded;
  final harness = Harness(server, version);
  await succeed(harness.library.list());
  final saved = await succeed(harness.library.cachedList());
  final ordered = [...recorded]
    ..sort((a, b) {
      final byTitle = '${a['sortTitle']}'.toLowerCase().compareTo(
        '${b['sortTitle']}'.toLowerCase(),
      );
      return byTitle != 0
          ? byTitle
          : (a['id']! as int).compareTo(b['id']! as int);
    });

  expect(ordered.length, greaterThan(1));
  for (var index = 0; index < ordered.length; index++) {
    final steps = movieNeighbours(
      saved!.value,
      movieRef(ordered[index]['id']! as int),
    );
    expect(
      steps.previous?.ref,
      index == 0 ? isNull : movieRef(ordered[index - 1]['id']! as int),
    );
    expect(
      steps.next?.ref,
      index == ordered.length - 1
          ? isNull
          : movieRef(ordered[index + 1]['id']! as int),
    );
  }
}

void main() {
  for (final version in _versions) {
    test(
      'the saved library of Radarr $version steps through every movie',
      () => _steps(version),
    );
  }
}
