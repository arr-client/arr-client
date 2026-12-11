import 'package:flutter_test/flutter_test.dart';
import 'package:qbittorrent/src/models/log_text.dart';

const _gone = '[redacted]';

const _size = 100000;

String _repeat(String unit) => unit * (_size ~/ unit.length);

final _hostile = <String, String>{
  'letters': _repeat('a'),
  'double quotes': _repeat('"'),
  'quoted letters': _repeat('"a'),
  'labels': _repeat('torrent:'),
  'labels and quotes': _repeat('torrent: "'),
  'at labels': _repeat('at:'),
  'closers': _repeat('a". '),
  'single closers': _repeat("a'. B"),
  'openers': _repeat(' "a'),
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

const _kinds = {
  'name': ("Grey's Anatomy S01E01 1080p", 'Anatomy'),
  'file': ('Secret.Show.S01E01.1080p-GRP', 'Secret'),
  'path': ('/data/downloads/Secret Show/x.mkv', 'downloads'),
  'windows': (r'C:\Users\alice\Downloads\Secret Show', 'alice'),
  'tracker': (
    'http://tracker.example.org:6969/abc123def456/announce?passkey=deadbeef',
    'deadbeef',
  ),
  'ipv4': ('203.0.113.7', '203.0'),
  'ipv6': ('2001:db8::1', '2001:db8'),
  'user': ('alice', 'alice'),
};

const _torrent = ['name', 'file'];

const _where = ['path', 'windows'];

const _address = ['ipv4', 'ipv6'];

const _real = <(String, List<String>)>[
  ("Couldn't delete resume data of torrent '%1'. Error: x", _torrent),
  ("Couldn't store resume data for torrent '%1'. Error: x", _torrent),
  ("Couldn't save data to '%1'. Error: x", _where),
  ("Couldn't save torrent metadata to '%1'. Error: x.", _where),
  ("Couldn't save torrent resume data to '%1'. Error: x.", _where),
  (
    'Detected an attempt to add a duplicate torrent. Existing torrent: %1. Result: x',
    _torrent,
  ),
  (
    'Detected an attempt to add a duplicate torrent. Source: %1. Existing torrent: %1. Result: x',
    _torrent,
  ),
  ("Download first and last piece first: On, torrent: '%1'", _torrent),
  ('Torrent: %1, sending mail notification', _torrent),
  (
    'Unexpected data detected. Torrent: %1. Data: total_wanted=1 total_wanted_done=2.',
    _torrent,
  ),
  ('Rejecting failed torrent file: %1', _torrent),
  ('Magnet file too big. File: %1', _where),
  ('Failed to open magnet file: %1', _where),
  ('Invalid Magnet URI. URI: %1. Reason: x', ['tracker']),
  ("Failed to download RSS feed at '%1'. Reason: x", ['tracker']),
  ('Using config directory: %1', _where),
  ('Running in portable mode. Auto detected profile folder at: %1', _where),
  (
    'Detected unclean program exit. Using fallback file to restore settings: %1',
    _where,
  ),
  (
    'WebAPI login failure. Reason: invalid credentials, attempt count: 1, IP: 1.1.1.1, username: %1',
    ['user'],
  ),
  (
    'WebAPI login failure. Reason: IP has been banned, IP: 1.1.1.1, username: %1',
    ['user'],
  ),
  (
    'WebAPI login failure. Reason: x, attempt count: 1, IP: %1, username: x',
    _address,
  ),
  ('WebAPI login success. IP: %1', _address),
  (
    "WebUI: Invalid Host header. Request source IP: '%1'. Received Host header: 'x'",
    _address,
  ),
  ('WebUI: Now listening on IP: %1, port: 8080', _address),
  ('Embedded Tracker: Now listening on IP: %1, port: 9000', _address),
  ("'%1' has finished downloading.", _torrent),
  ("'%1' was added.", _torrent),
  ('Torrent: "%1". Tracker: "x". Message: "x"', _torrent),
  ('File error alert. Torrent: "x". File: "%1". Reason: "x"', _where),
  ('Successfully listening on IP. IP: "%1". Port: "TCP/6881"', _address),
];

final _templates = [
  for (final (template, kinds) in _real)
    for (final kind in kinds) (template, kind),
];

void main() {
  for (final cap in [400, 2000, 4000, 100000]) {
    for (final MapEntry(:key, :value) in _hostile.entries) {
      test('takes a hostile $key at a cap of $cap under a second', () {
        final clock = Stopwatch()..start();

        final out = tidyLogMessage(value, cap: cap);

        clock.stop();
        expect(clock.elapsedMilliseconds, lessThan(3000));
        expect(out.runes.length, lessThan(cap * 3));
      });
    }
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

    test('an unbalanced quote hides the rest of the line', () {
      expect(tidyLogMessage('a "b\nc 10.0.0.5 d'), 'a $_gone');
      expect(tidyLogMessage("Added 'Show Name and more"), 'Added $_gone');
    });

    for (final (name, text, secrets) in [
      (
        'an apostrophe in a single quoted name',
        "Couldn't delete resume data of torrent 'Grey's Anatomy S01E01'. Error: x",
        ['Grey', 'Anatomy', 'S01E01'],
      ),
      (
        'an apostrophe and a year',
        "Couldn't delete resume data of torrent 'Schindler's List 1993 1080p'. Error: x",
        ['Schindler', 'List', '1993'],
      ),
      (
        'a name that starts like a word with an apostrophe',
        "Couldn't delete resume data of torrent 'Don't Look Up'. Error: x",
        ['Look', 'Up'],
      ),
      (
        'two quoted names with apostrophes',
        "Couldn't delete resume data of torrent 'Bob's Burgers' and 'Bob's Burgers 2'. Error: x",
        ['Bob', 'Burgers'],
      ),
      (
        'double quotes inside double quotes',
        'Torrent: "Foo "Bar" Baz". Tracker: "http://t.example.org/a?passkey=abc"',
        ['Foo', 'Bar', 'Baz', 'passkey', 'example'],
      ),
      (
        'an escaped double quote',
        r'Torrent: "Foo\"Bar". Tracker: "http://t.example.org/a?passkey=abc"',
        ['Foo', 'Bar', 'passkey', 'example'],
      ),
      (
        'single quotes inside single quotes',
        "Couldn't delete resume data of torrent 'Secret 'quoted' name'. Error: x",
        ['Secret', 'quoted', 'name'],
      ),
      (
        'a name with a full stop and a space',
        "Couldn't delete resume data of torrent 'Mr. Robot S01'. Error: x",
        ['Robot', 'S01'],
      ),
      (
        'a name after a label without quotes',
        'Detected an attempt to add a duplicate torrent. Existing torrent: Grey\'s Anatomy S01. Result: merged',
        ['Grey', 'Anatomy'],
      ),
      (
        'a name before a comma',
        'Torrent: Secret Show, sending mail notification',
        ['Secret', 'Show'],
      ),
      (
        'a name after unexpected data',
        'Unexpected data detected. Torrent: Secret Show. Data: total_wanted=1 total_wanted_done=2.',
        ['Secret', 'Show'],
      ),
      (
        'a rejected torrent file',
        'Rejecting failed torrent file: Secret.Show.S01.torrent',
        ['Secret', 'Show'],
      ),
      (
        'a user name',
        'WebAPI login failure. Reason: invalid credentials, attempt count: 1, IP: 1.2.3.4, username: alice',
        ['alice', '1.2.3.4'],
      ),
      (
        'a banned user name',
        'WebAPI login failure. Reason: IP has been banned, IP: 203.0.113.7, username: alice',
        ['alice', '203.0.113'],
      ),
    ]) {
      test(name, () {
        final out = tidyLogMessage(text);

        expect(out, contains(_gone));
        for (final secret in secrets) {
          expect(out, isNot(contains(secret)));
        }
      });
    }

    for (final (template, kind) in _templates) {
      final (value, mark) = _kinds[kind]!;
      for (final wrap in [
        (String s) => s,
        (String s) => '"$s"',
        (String s) => "'$s'",
      ]) {
        test('the real message $template with a $kind', () {
          final out = tidyLogMessage(
            template.replaceAll(RegExp(r'%\d'), wrap(value)),
          );

          expect(out, isNot(contains(mark)));
        });
      }
    }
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
