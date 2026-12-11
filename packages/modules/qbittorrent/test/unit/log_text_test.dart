import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/src/models/log_text.dart';

const _gone = '[redacted]';

const _size = 100000;

String _repeat(String unit) => unit * (_size ~/ unit.length);

final _hostile = <String, String>{
  'letters': _repeat('a'),
  'double quotes': _repeat('"'),
  'quoted letters': _repeat('"a'),
  'closed quotes': _repeat('"a" '),
  'single quotes': _repeat("'"),
  'apostrophes': _repeat("a'"),
  'spaced single quotes': _repeat(" 'a"),
  'open quote then text': '"${_repeat('a')}',
  'open single quote then text': " '${_repeat('a')}",
  'quotes and newlines': _repeat('"\n'),
  'slashes': _repeat('/'),
  'colons': _repeat(':'),
  'hex and colons': _repeat('ab:'),
  'dots': _repeat('.'),
  'digits and dots': _repeat('1.'),
  'quads': _repeat('1.2.3.4 '),
  'ports': _repeat('a:1234 '),
  'schemes': _repeat('a://'),
  'at signs': _repeat('a@'),
  'brackets': _repeat('['),
  'underscores': _repeat('a1_'),
  'long token': 'A1${_repeat('b')}',
  'spaces': _repeat(' '),
  'newlines': _repeat('\n'),
  'words': _repeat('word '),
  'mixed': _repeat('a1.b-c:2/d\\e@f?g="h" \'i\' '),
};

void main() {
  for (final MapEntry(:key, :value) in _hostile.entries) {
    test('takes a hostile $key under half a second', () {
      final clock = Stopwatch()..start();

      final out = tidyLogMessage(value);

      clock.stop();
      expect(clock.elapsedMilliseconds, lessThan(500));
      expect(out.runes.length, lessThan(messageCap * 3));
    });
  }

  group('hides', () {
    for (final (name, text, secret) in [
      (
        'a quoted torrent name',
        'Torrent: "Some.Show.S01E01.1080p-GRP". Message: ok',
        'Some.Show',
      ),
      (
        'a quoted tracker',
        'Tracker: "https://tracker.example.org/announce?pk=abc"',
        'tracker',
      ),
      ('a single quoted name', "'Some Show S01' was removed", 'Some Show'),
      ('a quoted address', 'IP: "192.168.1.20". Port: "TCP/6881"', '192.168'),
      ('an IPv4 address', 'Banned IP: 10.0.0.5', '10.0.0.5'),
      ('an IPv4 address over 255', 'Banned IP: 999.1.1.1', '999.1.1.1'),
      ('an IPv4 address with a port', 'Connect to 10.0.0.5:8080', '10.0.0.5'),
      ('a mapped IPv6 address', 'Login from ::ffff:10.1.2.3', '10.1.2.3'),
      ('an IPv6 address', 'Listening on 2001:db8::1', '2001'),
      ('a bracketed IPv6 address', 'Listening on [fe80::1]:6881', 'fe80'),
      ('a path', 'Save path: /data/downloads/tv', 'downloads'),
      ('a Windows path', r'File error C:\Users\me\x.mkv', 'Users'),
      ('a relative path', 'Moving ./incomplete/show/x', 'incomplete'),
      ('a host name', 'Resolved nas.home.lan', 'nas'),
      ('a magnet link', 'Added magnet:?xt=urn:btih:abcdef0123456789', 'btih'),
      ('an email', 'Mail to jo@example.org failed', 'example'),
      (
        'an info hash',
        'Hash 0123456789abcdef0123456789abcdef01234567 ok',
        '0123456789abcdef',
      ),
    ]) {
      test(name, () {
        final out = tidyLogMessage(text);

        expect(out, contains(_gone));
        expect(out, isNot(contains(secret)));
      });
    }

    test('only the quoted part', () {
      expect(
        tidyLogMessage('Torrent: "Some Show". State changed'),
        'Torrent: $_gone. State changed',
      );
    });

    test('a quoted part across a line break is not joined to the next', () {
      expect(tidyLogMessage('a "b\nc" d'), 'a "b c" d');
    });
  });

  group('keeps', () {
    for (final text in [
      'qBittorrent v5.3.1 started. Process ID: 149',
      'Distributed Hash Table (DHT) support: ON',
      'DHT support [ON]',
      "Couldn't load Web UI translation. It isn't there.",
      'Anonymous mode: OFF',
      'Done at 12:30:15 today',
    ]) {
      test(text, () {
        expect(tidyLogMessage(text), text);
      });
    }
  });

  test('a long message is cut with an ellipsis', () {
    final out = tidyLogMessage('word ' * 1000);

    expect(out.runes.length, lessThanOrEqualTo(messageCap + 1));
    expect(out, endsWith('…'));
  });

  test('a message that is all control characters is empty', () {
    expect(tidyLogMessage('\u0000\u0001 \n'), '');
  });
}
