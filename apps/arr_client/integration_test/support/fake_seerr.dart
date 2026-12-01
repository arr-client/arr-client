/// A Seerr 3.5.2 with a few titles, in the shapes of the module's recorded
/// fixtures. It has an administrator with an API key and a member with a local
/// account. A wrong sign-in, a missing session, and a change that the identity
/// may not make are refused with the status and message of the real server;
/// duplicates, quotas, the blocklist and CSRF tokens are not enforced. What it
/// is asked to change, it changes at once, so that the next read shows it.
library;

import 'dart:convert';

import 'fake_server.dart';

/// The numbers of `mediaInfo.status`.
abstract final class MediaStatus {
  static const unknown = 1;
  static const pending = 2;
  static const processing = 3;
  static const partial = 4;
  static const available = 5;
}

/// The numbers of a request's status.
abstract final class RequestState {
  static const pending = 1;
  static const approved = 2;
  static const declined = 3;
  static const failed = 4;
  static const completed = 5;
}

/// A movie, or with `series` a series, whose id is [tmdbId].
class FakeTitle {
  FakeTitle(
    this.tmdbId,
    this.name, {
    this.series = false,
    this.status = MediaStatus.unknown,
    this.status4k = MediaStatus.unknown,
    this.tvdbId,
    this.seasons = const [1, 2],
    bool known = false,
  }) : known =
           known ||
           tvdbId != null ||
           status != MediaStatus.unknown ||
           status4k != MediaStatus.unknown;

  final int tmdbId;
  final String name;
  final bool series;
  int status;
  int status4k;

  /// Only the server's record of a title has it.
  final int? tvdbId;

  final List<int> seasons;

  /// Whether the server has a record of the title, and so a `mediaInfo`.
  bool known;

  String get mediaType => series ? 'tv' : 'movie';

  /// The id of the server's record, which is not the TMDB id.
  int get mediaId => tmdbId + 5000;
}

class FakeRequest {
  FakeRequest(
    this.id,
    this.title,
    this.by, {
    this.status = RequestState.pending,
    this.is4k = false,
    this.seasons = const [],
  });

  final int id;
  final FakeTitle title;
  final FakeUser by;
  int status;
  final bool is4k;
  final List<int> seasons;
}

class FakeIssue {
  FakeIssue(this.id, this.title, this.by, String message, {this.type = 1})
    : comments = [(by, message)];

  final int id;
  final FakeTitle title;
  final FakeUser by;
  final int type;
  bool resolved = false;

  /// Who said what, oldest first.
  final List<(FakeUser, String)> comments;
}

class FakeUser {
  const FakeUser(this.id, this.name, this.permissions);

  final int id;
  final String name;
  final int permissions;

  bool get isAdmin => permissions & 2 != 0;
}

/// A request that changes something: who asked what, of what.
typedef FakeSeerrWrite = ({
  FakeUser by,
  String write,
  Map<String, Object?> body,
});

class FakeSeerr {
  FakeSeerr({
    required this.apiKey,
    required this.titles,
    this.lists = const {},
  });

  static const version = '3.5.2';
  static const email = 'member@example.org';
  static const password = 'zq-password-123';
  static const _session = 'zq-member-session';

  /// May do everything, signed in with the API key.
  static const admin = FakeUser(1, 'Admin', 2);

  /// May request movies and series, not in 4K, and report and see issues.
  static const member = FakeUser(2, 'Member', 32 | 2097152 | 4194304);

  final String apiKey;
  final List<FakeTitle> titles;

  /// What each `discover/...` list holds, by its path, as TMDB ids.
  final Map<String, List<int>> lists;

  final requests = <FakeRequest>[];
  final issues = <FakeIssue>[];

  /// Every change asked for, oldest first, also those refused.
  final writes = <FakeSeerrWrite>[];

  var _nextRequest = 100;
  var _nextIssue = 100;

  FakeTitle title(int tmdbId, {bool series = false}) => titles.firstWhere(
    (title) => title.tmdbId == tmdbId && title.series == series,
  );

  /// A request that is there from the start.
  FakeRequest seed(
    FakeTitle title,
    FakeUser by, {
    int status = RequestState.pending,
    bool is4k = false,
    List<int> seasons = const [],
  }) {
    title.known = true;
    final request = FakeRequest(
      _nextRequest++,
      title,
      by,
      status: status,
      is4k: is4k,
      seasons: seasons,
    );
    requests.add(request);
    return request;
  }

  FakeIssue seedIssue(FakeTitle title, FakeUser by, String message) {
    final issue = FakeIssue(_nextIssue++, title, by, message);
    issues.add(issue);
    return issue;
  }

  static const _noPermission = {
    'status': 403,
    'error': 'You do not have permission to access this endpoint',
  };

  static Reply _refusal(int status, String message) =>
      Reply.json({'message': message}, status: status);

  Reply call(ReceivedRequest request) {
    const base = '/api/v1/';
    if (!request.path.startsWith(base)) return const Reply(404);
    final path = request.path.substring(base.length);
    final parts = path.split('/');
    final get = request.method == 'GET';
    final body = request.body.isEmpty
        ? const <String, Object?>{}
        : jsonDecode(request.body) as Map<String, Object?>;

    if (get && path == 'status') return Reply.json({'version': version});
    if (get && path == 'settings/public') {
      return Reply.json({
        'initialized': true,
        'mediaServerType': 4,
        'movie4kEnabled': true,
        'series4kEnabled': true,
        'partialRequestsEnabled': true,
        'enableSpecialEpisodes': false,
        'cacheImages': false,
      });
    }
    if (!get && path == 'auth/local') {
      if (body['email'] != email || body['password'] != password) {
        return _refusal(403, 'Access denied.');
      }
      return Reply(
        200,
        body: jsonEncode(_user(member)),
        contentType: 'application/json',
        headers: const {'set-cookie': 'connect.sid=$_session; Path=/'},
      );
    }

    final sentKey = request.headers['x-api-key'];
    final cookie = request.headers['cookie'] ?? '';
    if (sentKey == null && !cookie.contains('connect.sid=')) {
      return _refusal(401, "cookie 'connect.sid' required");
    }
    final user = sentKey == apiKey
        ? admin
        : cookie.contains('connect.sid=$_session')
        ? member
        : null;
    // A wrong key, and a session the server does not know.
    if (user == null) return Reply.json(_noPermission, status: 403);

    if (!get) {
      writes.add((by: user, write: '${request.method} $path', body: body));
      return _write(user, request.method, parts, body);
    }
    return switch (parts) {
      ['auth', 'me'] => Reply.json(_user(user)),
      ['user', _, 'quota'] => Reply.json(_quota(user)),
      ['search'] => _page([
        for (final title in titles)
          if (title.name.toLowerCase().contains(
            request.query['query']!.single.toLowerCase(),
          ))
            title,
      ]),
      ['discover', ...] => _page([
        for (final id in lists[path] ?? const <int>[])
          titles.firstWhere((title) => title.tmdbId == id),
      ]),
      ['movie' || 'tv', final id] => _detail(parts.first, int.parse(id)),
      ['request'] => _listed([
        for (final entry in requests.reversed)
          if ((user.isAdmin || entry.by.id == user.id) &&
              (request.query['filter']?.single != 'pending' ||
                  entry.status == RequestState.pending) &&
              (request.query['requestedBy']?.single ?? '${entry.by.id}') ==
                  '${entry.by.id}')
            _request(entry),
      ]),
      ['issue'] => _listed([for (final issue in issues) _issue(issue)]),
      ['issue', final id] => Reply.json(_issue(_issueOf(id), comments: true)),
      _ => const Reply(404),
    };
  }

  Reply _write(
    FakeUser user,
    String method,
    List<String> parts,
    Map<String, Object?> body,
  ) {
    switch ((method, parts)) {
      case ('POST', ['request']):
        final series = body['mediaType'] == 'tv';
        final wanted = title(body['mediaId']! as int, series: series);
        final is4k = body['is4k']! as bool;
        if (is4k && !user.isAdmin) {
          return _refusal(
            403,
            'You do not have permission to make 4K '
            '${series ? 'series' : 'movie'} requests.',
          );
        }
        // An administrator's request needs no approval.
        final created = FakeRequest(
          _nextRequest++,
          wanted,
          user,
          status: user.isAdmin ? RequestState.approved : RequestState.pending,
          is4k: is4k,
          seasons: [...?(body['seasons'] as List<Object?>?)?.cast<int>()],
        );
        requests.add(created);
        wanted.known = true;
        _mark(
          created,
          user.isAdmin ? MediaStatus.processing : MediaStatus.pending,
        );
        return Reply.json(_request(created), status: 201);
      case ('DELETE', ['request', final id]):
        final entry = _requestOf(id);
        // Not a 403: the server answers 401 for what is not one's to delete.
        if (!user.isAdmin &&
            (entry.by.id != user.id || entry.status != RequestState.pending)) {
          return _refusal(
            401,
            'You do not have permission to delete this request.',
          );
        }
        requests.remove(entry);
        _mark(entry, MediaStatus.unknown);
        return const Reply(204);
      case ('POST', ['request', final id, final action]):
        if (!user.isAdmin) return Reply.json(_noPermission, status: 403);
        final entry = _requestOf(id);
        entry.status = action == 'decline'
            ? RequestState.declined
            : RequestState.approved;
        _mark(
          entry,
          action == 'decline' ? MediaStatus.unknown : MediaStatus.processing,
        );
        return Reply.json(_request(entry));
      case ('POST', ['issue']):
        final created = FakeIssue(
          _nextIssue++,
          titles.firstWhere((title) => title.mediaId == body['mediaId']),
          user,
          body['message']! as String,
          type: body['issueType']! as int,
        );
        issues.add(created);
        return Reply.json(_issue(created, comments: true), status: 201);
      case ('POST', ['issue', final id, final action]):
        final issue = _issueOf(id);
        if (!user.isAdmin && issue.by.id != user.id) {
          return action == 'comment'
              ? _refusal(
                  403,
                  'You do not have permission to comment on this issue.',
                )
              : _refusal(
                  401,
                  'You do not have permission to modify this issue.',
                );
        }
        if (action == 'comment') {
          issue.comments.add((user, body['message']! as String));
        } else {
          issue.resolved = action == 'resolved';
        }
        return Reply.json(_issue(issue, comments: true));
      default:
        return const Reply(404);
    }
  }

  // Where the requested variant of the title stands now.
  void _mark(FakeRequest request, int status) {
    if (request.is4k) {
      request.title.status4k = status;
    } else {
      request.title.status = status;
    }
  }

  FakeRequest _requestOf(String id) =>
      requests.firstWhere((request) => request.id == int.parse(id));

  FakeIssue _issueOf(String id) =>
      issues.firstWhere((issue) => issue.id == int.parse(id));

  static Map<String, Object?> _user(FakeUser user) => {
    'id': user.id,
    'displayName': user.name,
    'permissions': user.permissions,
  };

  Map<String, Object?> _quota(FakeUser user) {
    Map<String, Object?> usage(bool series, int limit) => {
      'days': user.isAdmin ? null : 7,
      'limit': user.isAdmin ? null : limit,
      'used': requests
          .where(
            (entry) => entry.by.id == user.id && entry.title.series == series,
          )
          .length,
    };
    return {'movie': usage(false, 20), 'tv': usage(true, 10)};
  }

  Map<String, Object?> _media(FakeTitle title) => {
    'id': title.mediaId,
    'mediaType': title.mediaType,
    'tmdbId': title.tmdbId,
    'tvdbId': title.tvdbId,
    'status': title.status,
    'status4k': title.status4k,
  };

  Map<String, Object?> _fields(FakeTitle title) => {
    'id': title.tmdbId,
    'mediaType': title.mediaType,
    title.series ? 'name' : 'title': title.name,
    title.series ? 'firstAirDate' : 'releaseDate': '2020-05-01',
    'posterPath': null,
  };

  // A list says nothing of a title's requests.
  Reply _page(List<FakeTitle> found) => Reply.json({
    'page': 1,
    'totalPages': 1,
    'totalResults': found.length,
    'results': [
      for (final title in found)
        {..._fields(title), if (title.known) 'mediaInfo': _media(title)},
    ],
  });

  Reply _detail(String mediaType, int tmdbId) {
    final title = this.title(tmdbId, series: mediaType == 'tv');
    return Reply.json({
      ..._fields(title),
      if (title.series)
        'seasons': [
          for (final number in title.seasons)
            {'seasonNumber': number, 'episodeCount': 8},
        ],
      'externalIds': {'tvdbId': title.tvdbId},
      if (title.known)
        'mediaInfo': {
          ..._media(title),
          'seasons': const <Object?>[],
          'requests': [
            for (final request in requests)
              if (request.title == title) _request(request),
          ],
        },
    });
  }

  Map<String, Object?> _request(FakeRequest request) => {
    'id': request.id,
    'status': request.status,
    'is4k': request.is4k,
    'media': _media(request.title),
    'requestedBy': _user(request.by),
    'seasons': [
      for (final number in request.seasons) {'seasonNumber': number},
    ],
  };

  static Reply _listed(List<Object?> results) => Reply.json({
    'pageInfo': {'pages': 1, 'page': 1, 'results': results.length},
    'results': results,
  });

  Map<String, Object?> _issue(FakeIssue issue, {bool comments = false}) => {
    'id': issue.id,
    'issueType': issue.type,
    'status': issue.resolved ? 2 : 1,
    'media': _media(issue.title),
    'createdBy': _user(issue.by),
    'createdAt': '2026-01-02T10:00:00.000Z',
    if (comments)
      'comments': [
        for (final (index, (user, message)) in issue.comments.indexed)
          {
            'id': index + 1,
            'user': _user(user),
            'message': message,
            'createdAt': '2026-01-02T10:00:00.000Z',
          },
      ],
  };
}
