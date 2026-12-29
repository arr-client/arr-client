library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _sets = RegExp('textScaleFactorTestValue');

final _forces = RegExp(r'textScaler:\s*(?:const\s+)?TextScaler\.linear\(');

final _imports = RegExp(r'''import\s+['"]([^'"]+\.dart)['"]''');

final _defaultsToOne = RegExp(r'double\s+textScale\s*=\s*1(?:\.0)?\s*[,)}]');

final _appliesOwn = RegExp(r'textScaleFactorTestValue\s*=\s*textScale\b');

const _lookback = 240;

String _resolve(String from, String relative) {
  final parts = from.split('/')..removeLast();
  for (final part in relative.split('/')) {
    if (part == '..') {
      parts.removeLast();
    } else if (part != '.') {
      parts.add(part);
    }
  }
  return parts.join('/');
}

Set<String> _closure(String path, Map<String, String> sources) {
  final seen = <String>{};
  final pending = [path];
  while (pending.isNotEmpty) {
    final next = pending.removeLast();
    final source = sources[next];
    if (source == null || !seen.add(next)) continue;
    for (final match in _imports.allMatches(source)) {
      final target = match.group(1)!;
      if (target.startsWith('package:') || target.startsWith('dart:')) continue;
      pending.add(_resolve(next, target));
    }
  }
  return seen;
}

bool _forcesUnconditionally(String source, {required bool imported}) {
  if (_defaultsToOne.hasMatch(source) && !_appliesOwn.hasMatch(source)) {
    return true;
  }
  if (!imported) return false;
  for (final match in _forces.allMatches(source)) {
    final from = match.start < _lookback ? 0 : match.start - _lookback;
    final before = source.substring(from, match.start);
    if (!before.contains('== null') && !before.contains('!= null')) {
      return true;
    }
  }
  return false;
}

List<String> unappliedScales(Map<String, String> sources) {
  final found = <String>[];
  sources.forEach((path, source) {
    if (path.endsWith('text_scale_guard_test.dart')) return;
    if (!_sets.hasMatch(source)) return;
    for (final reached in _closure(path, sources)) {
      if (_forcesUnconditionally(
        sources[reached]!,
        imported: reached != path,
      )) {
        found.add(
          '$path sets the platform text scale but $reached forces its own '
          'scale over it',
        );
      }
    }
  });
  return found;
}

Iterable<File> _dartFiles(Directory root) => [
  if (root.existsSync())
    for (final entity in root.listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.dart')) entity,
];

String _key(File file) => file.path.replaceAll(RegExp(r'^(\.\./)+'), '');

Map<String, String> _tests() => {
  for (final file in [
    ..._dartFiles(Directory('test')),
    ..._dartFiles(Directory('integration_test')),
    ..._dartFiles(Directory('../../packages/ui/test')),
    for (final module in Directory('../../packages/modules').listSync())
      if (module is Directory) ..._dartFiles(Directory('${module.path}/test')),
  ])
    (file.path.startsWith('..') ? _key(file) : 'apps/arr_client/${file.path}'):
        file.readAsStringSync(),
};

void main() {
  final sources = _tests();

  test('the scan reaches the app, ui and module tests', () {
    expect(sources.length, greaterThan(300));
    for (final path in [
      'apps/arr_client/test/features/home/support.dart',
      'apps/arr_client/test/features/home/tonight_feed_test.dart',
      'packages/ui/test/widgets/app.dart',
      'packages/modules/radarr/test/widget/movie_detail_test.dart',
    ]) {
      expect(sources.keys, contains(path));
    }
  });

  test('no test sets the platform text scale over a harness that forces 1', () {
    expect(unappliedScales(sources).join('\n'), isEmpty);
  });

  const support = 'apps/arr_client/test/features/x/support.dart';
  const spec = 'apps/arr_client/test/features/x/x_test.dart';
  const sets = '''
import 'support.dart';
void main() { tester.platformDispatcher.textScaleFactorTestValue = 3; }
''';

  test('a test that sets the scale over a forcing harness is found', () {
    expect(
      unappliedScales({
        spec: sets,
        support:
            'builder: (c, w) => MediaQuery(data: MediaQuery.of(c)'
            '.copyWith(textScaler: TextScaler.linear(textScale)), child: w)',
      }),
      isNotEmpty,
    );
  });

  test('a forcing harness reached through another import is found', () {
    expect(
      unappliedScales({
        spec: sets,
        'apps/arr_client/test/features/x/support.dart': "import 'deeper.dart';",
        'apps/arr_client/test/features/x/deeper.dart':
            'MediaQueryData(textScaler: TextScaler.linear(textScale))',
      }),
      isNotEmpty,
    );
  });

  test('a forcing harness reached through a parent folder is found', () {
    expect(
      unappliedScales({
        'apps/arr_client/test/features/x/y/y_test.dart':
            "import '../support.dart';\n"
            'void main() { tester.platformDispatcher.'
            'textScaleFactorTestValue = 3; }',
        support: 'MediaQueryData(textScaler: TextScaler.linear(textScale))',
      }),
      isNotEmpty,
    );
  });

  test('a helper whose scale defaults to 1 is found', () {
    expect(
      unappliedScales({
        spec: sets,
        support: 'Future<void> open(WidgetTester t, {double textScale = 1}) {}',
      }),
      isNotEmpty,
    );
  });

  test('a harness that forces only when given a scale is not flagged', () {
    expect(
      unappliedScales({
        spec: sets,
        support:
            'data: textScale == null ? MediaQuery.of(c) : MediaQuery.of(c)'
            '.copyWith(textScaler: TextScaler.linear(textScale))',
      }),
      isEmpty,
    );
  });

  test(
    'a forcing harness that no scale-setting test reaches is not flagged',
    () {
      expect(
        unappliedScales({
          spec: "import 'support.dart';\nvoid main() {}",
          support: 'MediaQueryData(textScaler: TextScaler.linear(textScale))',
        }),
        isEmpty,
      );
    },
  );
}
