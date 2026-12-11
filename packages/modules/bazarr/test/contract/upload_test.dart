import 'dart:convert';
import 'dart:typed_data';

import 'package:bazarr/bazarr_module.dart';
import 'package:bazarr/src/models/upload_rules.dart' show readEnabledLanguages;
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../allow_list.dart';
import 'support.dart';

const _movie = SubtitleMedia.movie(2);
const _episode = SubtitleMedia.episode(seriesId: 1, episodeId: 3);
const _dutch = SubtitleLanguage(code: 'nl');

Uint8List _bytes([String text = '1\n00:00:01,000 --> 00:00:02,000\nHi\n']) =>
    Uint8List.fromList(utf8.encode(text));

SubtitleUpload _upload({
  String filename = 'film.nl.srt',
  Uint8List? bytes,
  SubtitleLanguage language = _dutch,
}) => SubtitleUpload(
  filename: filename,
  bytes: bytes ?? _bytes(),
  language: language,
);

ServiceRequest _request({
  HttpMethod method = HttpMethod.post,
  String path = 'api/movies/subtitles',
  Map<String, String> query = const {'radarrid': '2'},
  RequestBody? body,
}) => ServiceRequest(
  method,
  path,
  query: {
    for (final MapEntry(:key, :value) in query.entries) key: [value],
  },
  body: body ?? _multipart(),
);

MultipartBody _multipart({
  Map<String, String> fields = const {
    'language': 'nl',
    'forced': 'false',
    'hi': 'false',
  },
  String field = 'file',
  String filename = 'film.nl.srt',
  Uint8List? bytes,
}) => MultipartBody(
  fields: fields,
  file: MultipartFile(
    field: field,
    filename: filename,
    bytes: bytes ?? _bytes(),
  ),
);

void main() {
  for (final version in versions) {
    for (final (media, route, query)
        in const <(SubtitleMedia, String, Map<String, String>)>[
          (_movie, 'movies', {'radarrid': '2'}),
          (_episode, 'episodes', {'seriesid': '1', 'episodeid': '3'}),
        ]) {
      test(
        'sends one file as a multipart form to $route on $version',
        () async {
          final harness = Harness(version);
          final bytes = _bytes('1\n00:00:01,000 --> 00:00:02,000\nGoedendag\n');

          await accepted(
            harness.subtitles.upload(media, _upload(bytes: bytes)),
          );

          final request = harness.server.requests.single;
          expect(asked(request), 'POST $route/subtitles');
          expect(queryOf(request), query);
          final body = multipartOf(request);
          expect(body.fields, {
            'language': 'nl',
            'forced': 'false',
            'hi': 'false',
          });
          expect(body.file.field, 'file');
          expect(body.file.filename, 'film.nl.srt');
          expect(body.file.bytes, bytes);
          expect(request.timeout, const Duration(minutes: 5));
        },
      );
    }
  }

  test('says forced and hearing impaired in lower case', () async {
    final harness = Harness();

    await accepted(
      harness.subtitles.upload(
        _movie,
        _upload(
          language: const SubtitleLanguage(code: 'fr', forced: true, hi: true),
        ),
      ),
    );
    await accepted(
      harness.subtitles.upload(
        _movie,
        _upload(language: const SubtitleLanguage(code: 'fr', forced: true)),
      ),
    );

    final both = multipartOf(harness.server.requests.first).fields;
    expect(both['forced'], 'true');
    expect(both['hi'], 'true');
    final onlyForced = multipartOf(harness.server.requests.last).fields;
    expect(onlyForced['forced'], 'true');
    expect(onlyForced['hi'], 'false');
  });

  test('the largest file is 10 MiB', () {
    expect(uploadMaxBytes, 10 * 1024 * 1024);
  });

  group('refuses without sending', () {
    for (final (name, upload) in <(String, SubtitleUpload)>[
      ('an empty file', _upload(bytes: Uint8List(0))),
      ('an ending Bazarr does not take', _upload(filename: 'film.exe')),
      ('a name that only ends in the dot', _upload(filename: 'film.srt.')),
      ('a name that is only an ending', _upload(filename: 'srt')),
      ('a name with a hidden ending', _upload(filename: 'film.srt.exe')),
      ('a file above the limit', _upload(bytes: Uint8List(uploadMaxBytes + 1))),
      ('no language', _upload(language: const SubtitleLanguage(code: ''))),
    ]) {
      test(name, () async {
        final harness = Harness();

        expect(
          await failureOf(harness.subtitles.upload(_movie, upload)),
          isA<Validation>(),
        );
        expect(harness.server.requests, isEmpty);
      });
    }

    for (final (name, media) in const <(String, SubtitleMedia)>[
      ('a whole series', SubtitleMedia.series(1)),
    ]) {
      test(name, () async {
        final harness = Harness();

        expect(
          await failureOf(harness.subtitles.upload(media, _upload())),
          isA<Validation>(),
        );
        expect(harness.server.requests, isEmpty);
      });
    }
  });

  test('takes an ending in capitals', () async {
    final harness = Harness();

    await accepted(
      harness.subtitles.upload(_movie, _upload(filename: 'FILM.SRT')),
    );

    expect(harness.server.requests, hasLength(1));
  });

  test('takes every ending Bazarr takes', () async {
    final harness = Harness();

    for (final ending in uploadExtensions) {
      await accepted(
        harness.subtitles.upload(_movie, _upload(filename: 'film$ending')),
      );
    }

    expect(harness.server.requests, hasLength(uploadExtensions.length));
  });

  group('answers', () {
    test('an empty body is accepted', () async {
      final harness = Harness();
      harness.server.routes['POST movies/subtitles'] = textAnswer('');

      await accepted(harness.subtitles.upload(_movie, _upload()));
    });

    test('a web page is a proxy', () async {
      final harness = Harness();
      harness.server.routes['POST movies/subtitles'] = textAnswer(
        '<!doctype html><title>Bazarr</title>',
      );

      expect(
        await failureOf(harness.subtitles.upload(_movie, _upload())),
        isA<ProxyInterception>(),
      );
    });

    test('any other body is not understood', () async {
      final harness = Harness();
      harness.server.routes['POST movies/subtitles'] = textAnswer('"Saved"');

      expect(
        await failureOf(harness.subtitles.upload(_movie, _upload())),
        isA<MalformedResponse>(),
      );
    });

    for (final version in versions) {
      test('500 keeps Bazarr text of $version', () async {
        final harness = Harness(version);
        final text = jsonDecode(recorded('upload_no_video', version));
        harness.server.routes['POST episodes/subtitles'] = failedAnswer(
          ServerError(statusCode: 500, message: text as String),
          status: 500,
          body: recorded('upload_no_video', version),
        );

        final failure = await failureOf(
          harness.subtitles.upload(_episode, _upload()),
        );

        expect(failure, isA<ServerError>());
        expect((failure as ServerError).statusCode, 500);
        expect(failure.message, 'Episode file not found. Path mapping issue?');
      });
    }

    test('409 keeps Bazarr text', () async {
      final harness = Harness();
      const text =
          'Unable to save subtitles file. Permission or path '
          'mapping issue?';
      harness.server.routes['POST movies/subtitles'] = failedAnswer(
        const Conflict([text]),
        status: 409,
        body: '"$text"',
      );

      final failure = await failureOf(
        harness.subtitles.upload(_movie, _upload()),
      );

      expect(failure, isA<Conflict>());
      expect((failure as Conflict).messages, [text]);
    });

    test('500 of 1.5.0 for a language it does not know', () async {
      final harness = Harness('1.5.0');
      harness.server.routes['POST movies/subtitles'] = failedAnswer(
        const ServerError(statusCode: 500, message: 'Internal Server Error'),
        status: 500,
        body: recorded('upload_server_error', '1.5.0'),
      );

      final failure = await failureOf(
        harness.subtitles.upload(
          _movie,
          _upload(language: const SubtitleLanguage(code: 'zz')),
        ),
      );

      expect(failure, isA<ServerError>());
      expect(jsonDecode(recorded('upload_server_error', '1.5.0')), {
        'message': (failure as ServerError).message,
      });
    });
  });

  group('is sent once', () {
    for (final failure in const <ServiceFailure>[
      OutcomeUnknown(),
      ServerError(statusCode: 500),
      Conflict(),
      Unreachable(),
    ]) {
      test('${failure.runtimeType}', () async {
        final harness = Harness()..server.down = failedAnswer(failure);

        expect(
          await failureOf(harness.subtitles.upload(_movie, _upload())),
          isA<ServiceFailure>(),
        );
        expect(harness.server.requests, hasLength(1));
      });
    }
  });

  test('says nothing of the file or its text when printed', () {
    final upload = _upload(
      filename: 'private-name.srt',
      bytes: _bytes('secret words'),
    );
    final body = _multipart(bytes: _bytes('secret words'));

    for (final text in [
      '$upload',
      '${body.file}',
      '$body',
      '${ChosenFile('private-name.srt', _bytes('secret words'))}',
    ]) {
      expect(text, isNot(contains('private-name')));
      expect(text, isNot(contains('secret')));
    }
  });

  group('languages', () {
    for (final version in versions) {
      test('reads the enabled ones of $version', () async {
        final harness = Harness(version);

        final answer = await harness.server.send(
          ServiceRequest(HttpMethod.get, 'api/system/languages'),
        );

        final list = jsonDecode(
          (answer as Ok<ServiceResponse, HttpError>).value.text,
        );
        final enabled = readEnabledLanguages(list);
        expect(
          [for (final language in enabled) '${language.code} ${language.name}'],
          ['nl Dutch', 'en English', 'fr French'],
        );
      });
    }

    test('does not take a language without a code', () {
      expect(
        () => readEnabledLanguages([
          {'name': 'Dutch', 'code2': '', 'enabled': true},
        ]),
        throwsFormatException,
      );
    });

    test('does not take anything but a list', () {
      expect(
        () => readEnabledLanguages({'data': <Object?>[]}),
        throwsFormatException,
      );
    });
  });

  group('the allow-list', () {
    test('permits an upload of each kind', () {
      expect(allowList.permits(_request()), isTrue);
      expect(
        allowList.permits(
          _request(
            path: 'api/episodes/subtitles',
            query: {'seriesid': '1', 'episodeid': '3'},
          ),
        ),
        isTrue,
      );
    });

    test('permits every ending Bazarr takes, in capitals too', () {
      for (final ending in uploadExtensions) {
        for (final name in ['film$ending', 'FILM${ending.toUpperCase()}']) {
          expect(
            allowList.permits(_request(body: _multipart(filename: name))),
            isTrue,
            reason: name,
          );
        }
      }
    });

    test('permits forced and hearing impaired in lower case', () {
      expect(
        allowList.permits(
          _request(
            body: _multipart(
              fields: {'language': 'fr', 'forced': 'true', 'hi': 'true'},
            ),
          ),
        ),
        isTrue,
      );
    });

    for (final (name, request) in <(String, ServiceRequest)>[
      ('a form body', _request(body: const FormBody({'language': 'nl'}))),
      ('no body', ServiceRequest(HttpMethod.post, 'api/movies/subtitles')),
      (
        'the file under another name',
        _request(body: _multipart(field: 'subtitle')),
      ),
      (
        'a file name with another ending',
        _request(body: _multipart(filename: 'a.exe')),
      ),
      (
        'a file name with no ending',
        _request(body: _multipart(filename: 'srt')),
      ),
      ('an empty file', _request(body: _multipart(bytes: Uint8List(0)))),
      (
        'capital flags',
        _request(
          body: _multipart(
            fields: {'language': 'nl', 'forced': 'True', 'hi': 'False'},
          ),
        ),
      ),
      (
        'a missing language',
        _request(body: _multipart(fields: {'forced': 'false', 'hi': 'false'})),
      ),
      (
        'a blank language',
        _request(
          body: _multipart(
            fields: {'language': ' ', 'forced': 'false', 'hi': 'false'},
          ),
        ),
      ),
      (
        'a missing flag',
        _request(body: _multipart(fields: {'language': 'nl', 'hi': 'false'})),
      ),
      (
        'an extra field',
        _request(
          body: _multipart(
            fields: {
              'language': 'nl',
              'forced': 'false',
              'hi': 'false',
              'path': '/media/x.srt',
            },
          ),
        ),
      ),
      (
        'the file as a text field',
        _request(
          body: _multipart(
            fields: {
              'language': 'nl',
              'forced': 'false',
              'hi': 'false',
              'file': 'x',
            },
          ),
        ),
      ),
      ('no ids', _request(query: const {})),
      (
        'a movie with the ids of an episode',
        _request(query: const {'seriesid': '1', 'episodeid': '3'}),
      ),
      (
        'an episode with the id of a movie',
        _request(path: 'api/episodes/subtitles'),
      ),
      (
        'an extra query',
        _request(query: const {'radarrid': '2', 'action': 'translate'}),
      ),
      ('another method', _request(method: HttpMethod.put)),
      ('another path', _request(path: 'api/subtitles')),
      ('a series', _request(path: 'api/series/subtitles')),
    ]) {
      test('refuses $name', () {
        expect(allowList.permits(request), isFalse);
      });
    }
  });
}
