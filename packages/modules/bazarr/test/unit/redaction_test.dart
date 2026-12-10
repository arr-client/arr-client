import 'package:bazarr/src/models/health_text.dart';
import 'package:bazarr/src/models/log_text.dart';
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

void _fast(String name, String? Function(String) tidy) {
  for (final MapEntry(:key, :value) in _hostile.entries) {
    test('$name takes a hostile $key under half a second', () {
      final clock = Stopwatch()..start();

      final out = tidy(value);

      clock.stop();
      expect(clock.elapsedMilliseconds, lessThan(500));
      expect(out == null || out.runes.length < 12000, isTrue);
    });
  }
}

void main() {
  group(
    'a message',
    () => _fast('a message', (t) => tidyLogText(t, cap: 2000)),
  );
  group(
    'an exception',
    () => _fast('an exception', (t) => tidyLogText(t, cap: 4000)),
  );
  group(
    'a short text',
    () => _fast('a short text', (t) => tidyLine(t, cap: 200)),
  );
  group('a health text', () => _fast('a health text', tidyHealthText));

  group('a log line hides', () {
    for (final (name, text, secret) in [
      ('a URL', 'See https://media.lan:6767/x?apikey=1 now', 'media.lan'),
      ('an IPv6 address', 'Cannot reach 2001:db8::8a2e:370:7334 now', '2001'),
      ('a loopback IPv6 address', 'Cannot reach ::1 now', '::1'),
      ('a bracketed IPv6 address', 'Cannot reach [fe80::1]:6767 now', 'fe80'),
      ('an IPv4 address', 'Cannot reach 10.0.0.5:8989 now', '10.0.0.5'),
      ('a dotted run over 255', 'Cannot reach 999.1.1.1 now', '999.1.1.1'),
      (
        'an address after a full stop',
        'Cannot reach 10.0.0.5. Retry',
        '10.0.0.5',
      ),
      ('a host with a port', 'Cannot reach host.local:6767 now', 'host.local'),
      ('a bare host with a port', 'Cannot reach sonarr:8989 now', 'sonarr'),
      ('an email', 'Sent by jo.smith+x@example.org today', 'jo.smith'),
      ('an email domain', 'Sent by jo@example.org today', 'example'),
      ('a long token', 'Token Qwxyz0pqrstuvwxyzQwxyz1pqrstuv is bad', 'Qwxyz0'),
      ('an absolute path', 'Missing /data/tv/Show Name/S01', 'data'),
      ('a Windows path', r'Missing C:\Users\me\x.db', 'Users'),
      ('a relative path', 'Missing ./config/db/x.db now', 'config'),
      ('a parent path', 'Missing ../config/x now', 'config'),
      ('a deep relative path', 'Missing a/b/c now', 'a/b'),
      ('a path glued to a word', r'Missing xglue\\server\share', 'xglue'),
      ('a host name', 'Reached nas.home.lan now', 'nas'),
      ('a named secret', 'login password=hunter2 failed', 'hunter2'),
    ]) {
      test(name, () {
        final out = tidyLogText(text, cap: 2000)!;

        expect(out, contains(_gone));
        expect(out, isNot(contains(secret)));
      });
    }

    test('an email entirely, not only its domain', () {
      expect(
        tidyLogText('Sent by jo.smith+x@example.org today', cap: 2000),
        'Sent by $_gone today',
      );
    });

    test('a path to the end of its line only', () {
      expect(
        tidyLogText('Missing /data/tv/Show/S01\nnext line stays', cap: 2000),
        'Missing $_gone\nnext line stays',
      );
    });
  });

  group('a log line keeps', () {
    for (final text in [
      'You must create at least one languages profile.',
      'Use this and/or that',
      'Dated 12/10/2026 and 1/2 and N/A',
      'Needs version 1.2.3.4 or v2.0.0.1',
      'Error:500 from the server',
      'Done at 12:30:15 today',
      'Line one\nLine two\n\nLine three',
    ]) {
      test(text.replaceAll('\n', ' / '), () {
        expect(tidyLogText(text, cap: 2000), text);
      });
    }
  });

  test('a run of two hundred characters or more is not prose and goes', () {
    expect(tidyLogText('a ${'b' * 250} c', cap: 2000), 'a $_gone c');
    expect(tidyLogText('a ${'b' * 150} c', cap: 2000), 'a ${'b' * 150} c');
  });

  test(
    'a literal backslash n is a line break, a cut ends with an ellipsis',
    () {
      expect(tidyLogText(r'one\ntwo', cap: 2000), 'one\ntwo');
      final cut = tidyLogText('word ' * 1000, cap: 100)!;
      expect(cut.runes.length, lessThanOrEqualTo(101));
      expect(cut, endsWith('…'));
    },
  );

  test('the health text is the same pipeline, one line, cut at 300', () {
    expect(tidyHealthText('Reached 192.168.1.20 fine'), 'Reached $_gone fine');
    expect(tidyHealthText('Reached 999.1.1.1 fine'), 'Reached $_gone fine');
    expect(tidyHealthText('a\nb'), 'a b');
    expect(tidyHealthText('word ' * 400)!.runes.length, lessThanOrEqualTo(301));
  });
}
