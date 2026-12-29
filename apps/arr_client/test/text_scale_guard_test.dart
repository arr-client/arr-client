library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _sets = RegExp('textScaleFactorTestValue');

final _links = RegExp(r'''(?:import|export|part)\s+['"]([^'"]+\.dart)['"]''');

final _forcing = RegExp(
  r'textScaler|TextScaler|textScaleFactor(?=:)'
  r'|withNoTextScaling|withClampedTextScaling',
);

final _acceptedChoice = RegExp(
  r'(\w+)==null\?MediaQuery\.of\(context\):'
  r'MediaQuery\.of\(context,?\)\.copyWith\(textScaler:'
  r'TextScaler\.linear\(\1\)\)',
);

final _readsOnly = RegExp(
  r'TextScaler_\w+\(WidgetTester\w+\)=>|\.textScaler[;,)]|\.scale\(',
);

final _defaultScale = RegExp(
  r'\b(?:double|num|int)\??\s+textScale\s*=\s*(?!null\b)',
);

final _appliesOwn = RegExp(r'textScaleFactorTestValue\s*=\s*textScale\b');

String _squeezed(String source) => source.replaceAll(RegExp(r'\s+'), '');

String _resolve(String from, String target) {
  if (target.startsWith('package:ui/testing/')) {
    return target.replaceFirst('package:ui/', 'packages/ui/lib/');
  }
  if (target.contains(':')) return target;
  final parts = from.split('/')..removeLast();
  for (final part in target.split('/')) {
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
    for (final match in _links.allMatches(source)) {
      pending.add(_resolve(next, match.group(1)!));
    }
  }
  return seen;
}

bool forcesTheScale(String source) {
  if (_defaultScale.hasMatch(source) && !_appliesOwn.hasMatch(source)) {
    return true;
  }
  final rest = _squeezed(source).replaceAll(_acceptedChoice, '');
  final leftover = rest.replaceAll(_readsOnly, '');
  return _forcing.hasMatch(leftover);
}

List<String> unappliedScales(Map<String, String> sources) {
  final found = <String>[];
  sources.forEach((path, source) {
    if (path.endsWith('text_scale_guard_test.dart')) return;
    if (!_sets.hasMatch(source)) return;
    for (final reached in _closure(path, sources)) {
      if (forcesTheScale(sources[reached] ?? '')) {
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
    ..._dartFiles(Directory('../../packages/ui/lib/testing')),
    for (final module in Directory('../../packages/modules').listSync())
      if (module is Directory) ..._dartFiles(Directory('${module.path}/test')),
  ])
    (file.path.startsWith('..') ? _key(file) : 'apps/arr_client/${file.path}'):
        file.readAsStringSync(),
};

void main() {
  final sources = _tests();

  test('the scan reaches the app, ui and module tests and test helpers', () {
    expect(sources.length, greaterThan(300));
    for (final path in [
      'apps/arr_client/test/features/home/support.dart',
      'apps/arr_client/test/features/home/tonight_feed_test.dart',
      'packages/ui/test/widgets/app.dart',
      'packages/ui/lib/testing/accessibility.dart',
      'packages/modules/radarr/test/widget/movie_detail_test.dart',
    ]) {
      expect(sources.keys, contains(path));
    }
  });

  test(
    'no test sets the platform text scale over a harness that forces it',
    () {
      expect(unappliedScales(sources).join('\n'), isEmpty);
    },
  );

  test('the only accepted form keeps the platform scale when none is given', () {
    const accepted =
        'data: textScale == null ? MediaQuery.of(context) : '
        'MediaQuery.of(context).copyWith(textScaler: '
        'TextScaler.linear(textScale))';
    expect(forcesTheScale(accepted), isFalse);
    expect(
      forcesTheScale(
        'data: textScale == null ? MediaQuery.of(context)'
        '.copyWith(textScaler: TextScaler.linear(1)) : MediaQuery.of(context)',
      ),
      isTrue,
    );
  });

  const support = 'apps/arr_client/test/features/x/support.dart';
  const spec = 'apps/arr_client/test/features/x/x_test.dart';
  const sets = '''
import 'support.dart';
void main() { tester.platformDispatcher.textScaleFactorTestValue = 3; }
''';

  Map<String, String> planted(String harness, {String entry = sets}) => {
    spec: entry,
    support: harness,
  };

  final evasions = <String, String>{
    'a linear scale of 1':
        'MediaQuery(data: MediaQuery.of(c).copyWith('
        'textScaler: TextScaler.linear(textScale)), child: w)',
    'no scaling':
        'MediaQuery(data: d.copyWith(textScaler: TextScaler.noScaling))',
    'a scaler held in a variable':
        'final scaler = TextScaler.linear(1);\n'
        'MediaQuery(data: d.copyWith(textScaler: scaler))',
    'withNoTextScaling': 'MediaQuery.withNoTextScaling(child: w)',
    'withClampedTextScaling':
        'MediaQuery.withClampedTextScaling(maxScaleFactor: 1, child: w)',
    'the old textScaleFactor':
        'MediaQuery(data: d.copyWith(textScaleFactor: 1))',
    'an unrelated null check before it':
        'if (a == null) { b = 1; }\n'
        'MediaQuery(data: d.copyWith(textScaler: TextScaler.linear(1)))',
    'the wrong branch of the null check':
        'data: textScale == null ? d.copyWith('
        'textScaler: TextScaler.linear(1)) : MediaQuery.of(context)',
    'a helper default ended by a semicolon':
        'class H { double textScale = 1; }',
    'a helper default of type num': 'void open({num textScale = 1}) {}',
    'a helper default that is not 1': 'void open({double textScale = 2}) {}',
  };

  evasions.forEach((name, harness) {
    test('$name in a reached harness is found', () {
      expect(unappliedScales(planted(harness)), isNotEmpty);
    });
  });

  test('a forcing harness in packages/ui/lib/testing is found', () {
    expect(
      unappliedScales({
        spec: "import 'package:ui/testing/scaled.dart';\n$sets",
        'packages/ui/lib/testing/scaled.dart':
            'MediaQuery(data: d.copyWith(textScaler: TextScaler.noScaling))',
      }),
      isNotEmpty,
    );
  });

  test('a forcing harness reached through an export is found', () {
    expect(
      unappliedScales({
        spec: sets,
        support: "export 'deeper.dart';",
        'apps/arr_client/test/features/x/deeper.dart':
            'MediaQueryData(textScaler: TextScaler.noScaling)',
      }),
      isNotEmpty,
    );
  });

  test('a forcing harness reached through a part is found', () {
    expect(
      unappliedScales({
        spec: "part 'deeper.dart';\n$sets",
        'apps/arr_client/test/features/x/deeper.dart':
            'MediaQueryData(textScaler: TextScaler.noScaling)',
      }),
      isNotEmpty,
    );
  });

  test('a forcing harness reached through another import is found', () {
    expect(
      unappliedScales({
        spec: sets,
        support: "import 'deeper.dart';",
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
            "import '../support.dart';\n$sets",
        support: 'MediaQueryData(textScaler: TextScaler.linear(textScale))',
      }),
      isNotEmpty,
    );
  });

  test('a forcing MediaQuery in the file that sets the scale is found', () {
    expect(
      unappliedScales({
        spec:
            '$sets\nMediaQuery(data: d.copyWith('
            'textScaler: TextScaler.linear(2)))',
      }),
      isNotEmpty,
    );
  });

  test('a harness that forces only when given a scale is not flagged', () {
    expect(
      unappliedScales(
        planted(
          'data: textScale == null ? MediaQuery.of(context) : '
          'MediaQuery.of(context)'
          '.copyWith(textScaler: TextScaler.linear(textScale))',
        ),
      ),
      isEmpty,
    );
  });

  test(
    'a helper that applies its own default to the platform is not flagged',
    () {
      expect(
        unappliedScales({
          spec:
              'void open({double textScale = 1}) {\n'
              '  tester.platformDispatcher.textScaleFactorTestValue = textScale;\n'
              '}',
        }),
        isEmpty,
      );
    },
  );

  test('a test that only reads the scaler is not flagged', () {
    expect(
      unappliedScales({
        spec:
            '$sets\nTextScaler _scalerOf(WidgetTester tester) =>\n'
            '    MediaQuery.of(c).textScaler;\nx.scale(14);',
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
