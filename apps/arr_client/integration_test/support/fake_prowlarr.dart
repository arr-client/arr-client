/// A Prowlarr 3.1 with three indexers, in the shapes of the module's recorded
/// fixtures. It searches what it has, narrowed as it is asked to, and answers a
/// grab by the release it names.
library;

import 'dart:convert';

import 'fake_server.dart';

/// One indexer, and what Prowlarr reports of its failures.
class FakeIndexer {
  FakeIndexer(
    this.id,
    this.name, {
    required this.protocol,
    this.enabled = true,
    this.disabledTill,
    this.mostRecentFailure,
  });

  final int id;
  final String name;
  final String protocol;
  final bool enabled;

  /// Set only for an indexer that failed, as Prowlarr has a status for no
  /// other.
  DateTime? disabledTill;
  DateTime? mostRecentFailure;
}

/// One result of a search.
class FakeRelease {
  const FakeRelease({
    required this.guid,
    required this.indexerId,
    required this.title,
    required this.size,
    required this.ageHours,
    required this.categories,
    this.seeders,
    this.leechers,
    this.grabStatus = 200,
  });

  final String guid;
  final int indexerId;
  final String title;
  final int size;
  final double ageHours;
  final List<int> categories;

  /// Null for Usenet, which has no peers.
  final int? seeders;
  final int? leechers;

  /// What a grab of it is answered with.
  final int grabStatus;
}

/// A search asked for: the whole of its query.
typedef FakeSearch = Map<String, List<String>>;

/// A request that is not a read: what it was, and its body.
typedef FakeProwlarrWrite = ({String method, String path, String body});

class FakeProwlarr {
  FakeProwlarr({
    required this.apiKey,
    required this.indexers,
    required this.releases,
  });

  static const version = '3.1.0.5799';

  /// What a refused grab is answered with: words that quote an address with a
  /// key, as the server's can, and that the app must not show.
  static const refusalMessage = 'failed at http://indexer.invalid/?apikey=k3y';

  final String apiKey;
  final List<FakeIndexer> indexers;

  /// In the order the server ranks them.
  final List<FakeRelease> releases;

  /// The categories of `indexer/categories`: a parent and its child.
  static const categories = {
    2000: 'Movies',
    2040: 'Movies/HD',
    5000: 'TV',
    5040: 'TV/HD',
  };

  /// Every search asked for, oldest first.
  final searches = <FakeSearch>[];

  /// Every request that is not a read, oldest first.
  final writes = <FakeProwlarrWrite>[];

  /// How many times the indexers, and their status, were read.
  var indexerReads = 0;
  var statusReads = 0;

  Reply call(ReceivedRequest request) {
    if (request.headers['x-api-key'] != apiKey) return const Reply(401);
    const base = '/api/v1/';
    if (!request.path.startsWith(base)) return const Reply(404);
    final path = request.path.substring(base.length);
    if (request.method == 'POST' && path == 'search') {
      writes.add((method: 'POST', path: path, body: request.body));
      return _grab(request.body);
    }
    if (request.method != 'GET') {
      writes.add((method: request.method, path: path, body: request.body));
      return const Reply(405);
    }
    switch (path) {
      case 'system/status':
        return Reply.json({'appName': 'Prowlarr', 'version': version});
      case 'health':
        return Reply.json(const <Object?>[]);
      case 'indexer':
        indexerReads++;
        return Reply.json([
          for (final indexer in indexers)
            {
              'id': indexer.id,
              'name': indexer.name,
              'protocol': indexer.protocol,
              'enable': indexer.enabled,
            },
        ]);
      case 'indexerstatus':
        statusReads++;
        return Reply.json([
          for (final indexer in indexers)
            if (indexer.mostRecentFailure != null)
              {
                'indexerId': indexer.id,
                if (indexer.disabledTill case final until?)
                  'disabledTill': until.toUtc().toIso8601String(),
                'mostRecentFailure': indexer.mostRecentFailure!
                    .toUtc()
                    .toIso8601String(),
              },
        ]);
      case 'indexer/categories':
        return Reply.json([
          for (final MapEntry(:key, :value) in categories.entries)
            if (key % 1000 == 0)
              {
                'id': key,
                'name': value,
                'subCategories': [
                  for (final MapEntry(key: child, value: childName)
                      in categories.entries)
                    if (child != key && child - child % 1000 == key)
                      {
                        'id': child,
                        'name': childName,
                        'subCategories': const <Object?>[],
                      },
                ],
              },
        ]);
      case 'search':
        return _search(request.query);
      default:
        return const Reply(404);
    }
  }

  Reply _search(FakeSearch query) {
    searches.add(query);
    final term = query['query']?.single ?? '';
    if (term.isEmpty) return const Reply(400);
    final categoryIds = {
      for (final id in query['categories'] ?? const <String>[]) int.parse(id),
    };
    final indexerIds = {
      for (final id in query['indexerIds'] ?? const <String>[]) int.parse(id),
    };
    bool inCategory(FakeRelease release) =>
        categoryIds.isEmpty ||
        release.categories.any(
          (id) =>
              categoryIds.contains(id) || categoryIds.contains(id - id % 1000),
        );
    return Reply.json([
      for (final release in releases)
        if (inCategory(release) &&
            (indexerIds.isEmpty || indexerIds.contains(release.indexerId)))
          _record(release),
    ]);
  }

  Map<String, Object?> _record(FakeRelease release) {
    final indexer = indexers.firstWhere((one) => one.id == release.indexerId);
    return {
      'guid': release.guid,
      'indexerId': release.indexerId,
      'indexer': indexer.name,
      'title': release.title,
      'size': release.size,
      'ageHours': release.ageHours,
      'protocol': indexer.protocol,
      'categories': [
        for (final id in release.categories)
          {
            'id': id,
            'name': categories[id],
            'subCategories': const <Object?>[],
          },
      ],
      'seeders': ?release.seeders,
      'leechers': ?release.leechers,
    };
  }

  Reply _grab(String body) {
    final wire = jsonDecode(body) as Map<String, Object?>;
    final found = releases
        .where(
          (release) =>
              release.guid == wire['guid'] &&
              release.indexerId == wire['indexerId'],
        )
        .firstOrNull;
    if (found == null) return const Reply(404);
    if (found.grabStatus != 200) {
      return Reply.json({
        'message': refusalMessage,
        'description': refusalMessage,
      }, status: found.grabStatus);
    }
    return Reply.json(_record(found));
  }
}
