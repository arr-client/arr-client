import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

const _gone = '[redacted]';

const _size = 100000;

String _repeat(String unit) => unit * (_size ~/ unit.length);

final _hostile = <String, String>{
  'letters': _repeat('a'),
  'dots': _repeat('.'),
  'letters and dots': _repeat('a.'),
  'hex': _repeat('0123456789abcdef'),
  'dashes': _repeat('-'),
  'letters and dashes': _repeat('a-'),
  'colons': _repeat(':'),
  'hex and colons': _repeat('ab:'),
  'slashes': _repeat('/'),
  'letters and slashes': _repeat('a/'),
  'backslashes': _repeat(r'\'),
  'double backslashes': _repeat(r'a\\'),
  'at signs': _repeat('@'),
  'letters and at signs': _repeat('a@'),
  'questions': _repeat('?'),
  'equals': _repeat('='),
  'names and equals': _repeat('key='),
  'schemes': _repeat('a://'),
  'http': _repeat('http://'),
  'digits and dots': _repeat('1.'),
  'quads': _repeat('1.2.3.4 '),
  'ports': _repeat('a:1234 '),
  'brackets': _repeat('['),
  'quotes': _repeat('"'),
  'underscores': _repeat('a1_'),
  'long token': 'A1${_repeat('b')}',
  'spaces': _repeat(' '),
  'newlines': _repeat('\n'),
  'escaped newlines': _repeat(r'\n'),
  'words': _repeat('word '),
  'mixed': _repeat(r'a1.b-c:2/d\e@f?g=h '),
};

void main() {
  for (final lines in [false, true]) {
    group('redactText with lines $lines', () {
      for (final MapEntry(:key, :value) in _hostile.entries) {
        test('takes a hostile $key under half a second', () {
          final clock = Stopwatch()..start();

          final out = redactText(value, cap: 2000, lines: lines);

          clock.stop();
          expect(clock.elapsedMilliseconds, lessThan(500));
          expect(out == null || out.runes.length < 12000, isTrue);
        });
      }
    });
  }

  group('redactText with a very long input', () {
    for (final unit in ['1.2.3.4 ', '1.', 'a:1234 ', 'version 1.2.3.4 ']) {
      test('takes 100000 characters of $unit under a second', () {
        final clock = Stopwatch()..start();

        final out = redactText(_repeat(unit), cap: 100000);

        clock.stop();
        expect(clock.elapsedMilliseconds, lessThan(1000));
        expect(out, isNotNull);
      });
    }

    test('hides an address after a long run of text and a version word', () {
      expect(
        redactText('${'x' * 100}v 10.0.0.5', cap: 2000),
        isNot(contains('10.0.0.5')),
      );
      expect(
        redactText('${'a ' * 100}version 10.0.0.5', cap: 2000),
        contains('10.0.0.5'),
      );
    });
  });

  group('redactText hides', () {
    for (final (name, text, secret) in [
      ('a URL', 'See https://media.lan:6767/x?apikey=1 now', 'media.lan'),
      ('an IPv6 address', 'Cannot reach 2001:db8::8a2e:370:7334 now', '2001'),
      ('a loopback IPv6 address', 'Cannot reach ::1 now', '::1'),
      ('a bracketed IPv6 address', 'Cannot reach [fe80::1]:6767 now', 'fe80'),
      ('an IPv4 address', 'Cannot reach 10.0.0.5:8989 now', '10.0.0.5'),
      ('a dotted run over 255', 'Cannot reach 999.1.1.1 now', '999.1.1.1'),
      ('an address after a full stop', 'Cannot reach 10.0.0.5. Go', '10.0.0.5'),
      ('a host with a port', 'Cannot reach host.local:6767 now', 'host.local'),
      ('a bare host with a port', 'Cannot reach sonarr:8989 now', 'sonarr'),
      ('an email', 'Sent by jo.smith+x@example.org today', 'jo.smith'),
      ('a long token', 'Token Qwxyz0pqrstuvwxyzQwxyz1pqrstuv is bad', 'Qwxyz0'),
      ('an absolute path', 'Missing /data/tv/Show Name/S01', 'data'),
      ('a Windows path', r'Missing C:\Users\me\x.db', 'Users'),
      ('a relative path', 'Missing ./config/db/x.db now', 'config'),
      ('a host name', 'Reached nas.home.lan now', 'nas'),
      ('a named secret', 'login password=hunter2 failed', 'hunter2'),
    ]) {
      for (final lines in [false, true]) {
        test('$name with lines $lines', () {
          final out = redactText(text, cap: 2000, lines: lines)!;

          expect(out, contains(_gone));
          expect(out, isNot(contains(secret)));
        });
      }
    }
  });

  group('redactText keeps', () {
    for (final text in [
      'Use this and/or that',
      'Dated 12/10/2026 and 1/2 and N/A',
      'Needs version 1.2.3.4 or v2.0.0.1',
      'Error:500 from the server',
      'Done at 12:30:15 today',
    ]) {
      test(text, () {
        expect(redactText(text, cap: 2000), text);
      });
    }

    test('line breaks only with lines', () {
      expect(redactText('a\nb', cap: 2000, lines: true), 'a\nb');
      expect(redactText('a\nb', cap: 2000), 'a b');
    });
  });

  test('a cut ends with an ellipsis and an empty text is null', () {
    final cut = redactText('word ' * 1000, cap: 100)!;
    expect(cut.runes.length, lessThanOrEqualTo(101));
    expect(cut, endsWith('…'));
    expect(redactText('   ', cap: 100), isNull);
  });
}
