import 'package:bazarr/src/models/health_text.dart';
import 'package:flutter_test/flutter_test.dart';

const _gone = '[redacted]';

void main() {
  group('redacts', () {
    for (final (name, text, secret) in [
      ('a URL', 'See https://media.lan:6767/x?apikey=1 now', 'media.lan'),
      ('an IPv6 address', 'Cannot reach 2001:db8::8a2e:370:7334 now', '2001'),
      ('a loopback IPv6 address', 'Cannot reach ::1 now', '::1'),
      ('a bracketed IPv6 address', 'Cannot reach [fe80::1]:6767 now', 'fe80'),
      ('an IPv4 address', 'Cannot reach 10.0.0.5:8989 now', '10.0.0.5'),
      ('a host with a port', 'Cannot reach host.local:6767 now', 'host.local'),
      ('a bare host with a port', 'Cannot reach sonarr:8989 now', 'sonarr'),
      ('an email', 'Sent by jo.smith+x@example.org today', 'example.org'),
      ('a long token', 'Token Qwxyz0pqrstuvwxyzQwxyz1pqrstuv is bad', 'Qwxyz0'),
      ('an absolute path', 'Missing /data/tv/Show Name/S01', 'data'),
      ('a Windows path', r'Missing C:\Users\me\x.db', 'Users'),
      ('a relative path', 'Missing ./config/db/x.db now', 'config'),
      ('a parent path', 'Missing ../config/x now', 'config'),
      ('a deep relative path', 'Missing a/b/c now', 'a/b'),
      ('a path glued to a word', r'Missing xglue\\server\share', 'xglue'),
    ]) {
      test(name, () {
        final out = tidyHealthText(text)!;

        expect(out, contains(_gone));
        expect(out, isNot(contains(secret)));
      });
    }
  });

  group('keeps', () {
    for (final text in [
      'You must create at least one languages profile.',
      'Use this and/or that',
      'Dated 12/10/2026 and 1/2 and N/A',
      'Needs version 1.2.3.4 or v2.0.0.1',
      'Error:500 from the server',
      'Done at 12:30:15 today',
      'The word antidisestablishmentarianismally is long',
    ]) {
      test(text, () => expect(tidyHealthText(text), text));
    }
  });

  test('a version is kept but an address with the same shape is not', () {
    expect(tidyHealthText('Reached 192.168.1.20 fine'), 'Reached $_gone fine');
    expect(tidyHealthText('Reached 999.1.1.1 fine'), contains('999.1.1.1'));
  });

  group('redacts an IPv4 address whatever follows or precedes it', () {
    for (final text in [
      'Cannot reach 10.0.0.5.',
      'Cannot reach 10.0.0.5. Retrying',
      'Cannot reach 10.0.0.5, retrying',
      'Cannot reach (10.0.0.5)',
      'Cannot reach 10.0.0.5; retrying',
      'Cannot reach 10.0.0.5:8989.',
      'at dev 10.0.0.5',
      'srv 192.168.1.1 down',
      'hv 10.0.0.5',
      'prev 10.0.0.1',
      'Dev 10.0.0.5',
      'serverv 10.0.0.5',
    ]) {
      test(text, () {
        final out = tidyHealthText(text)!;

        expect(out, contains(_gone));
        expect(out, isNot(matches(RegExp(r'\d+\.\d+\.\d+\.\d+'))));
      });
    }
  });

  group('keeps a version', () {
    for (final text in [
      'Version 4.0.1.2 required',
      'v4.0.1.2',
      'needs version 1.2.3.4.',
      'Seen 1.2.3.4.5 here',
    ]) {
      test(text, () => expect(tidyHealthText(text), text));
    }
  });

  test('cuts at 300 characters without splitting a pair', () {
    final out = tidyHealthText('😀 ' * 400)!;

    expect(out.endsWith('…'), isTrue);
    expect(out.runes.length, lessThanOrEqualTo(301));
    expect(out.runes.contains(0xfffd), isFalse);
  });

  group('stays fast on hostile text', () {
    for (final (name, text) in [
      ('a long word', 'a' * 100000),
      ('dots and dashes', 'x.y-' * 25000),
      ('colons', 'a:' * 50000),
      ('slashes', 'a/' * 50000),
      ('at signs', 'a@' * 50000),
    ]) {
      test(name, () {
        final watch = Stopwatch()..start();

        final out = tidyHealthText(text);

        expect(out, isNotNull);
        expect(watch.elapsedMilliseconds, lessThan(500));
      });
    }
  });
}
