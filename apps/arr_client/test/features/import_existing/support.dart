library;

import 'dart:async';

import 'package:arr_client/app/localization.dart';
import 'package:arr_client/app/providers.dart';
import 'package:arr_client/features/import_existing/import_screen.dart';
import 'package:arr_client/src/l10n/generated/app_localizations.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/support.dart';

const gb = 1024 * 1024 * 1024;

String _all(BuildContext context) => 'All episodes';

String _none(BuildContext context) => 'None';

AddCandidate series(
  String title, {
  required int tvdbId,
  int? year,
  bool held = false,
  String? network,
}) => AddCandidate(
  kind: MediaKind.series,
  title: title,
  year: year,
  externalIds: ExternalIds(tvdbId: tvdbId),
  facts: CandidateFacts(network: network),
  existingRefs: [
    if (held)
      ItemRef(instanceId: 'i', kind: MediaKind.series, remoteId: tvdbId),
  ],
);

UnmappedFolder folder(String name, {String root = '/data/tv'}) =>
    UnmappedFolder(name: name, path: '$root/$name', relativePath: name);

class ImportServer {
  MediaKind get kind => MediaKind.series;

  Set<MediaKind> get kinds => {kind};

  var roots = <ImportRoot>[
    ImportRoot(
      id: 1,
      path: '/data/tv',
      accessible: true,
      freeSpace: 80 * gb,
      folders: [
        folder('Andor (2022)'),
        folder('Severance'),
        folder('Zzqx Show'),
        folder('Slow Horses'),
        folder('Lookup Trouble'),
      ],
    ),
    ImportRoot(
      id: 2,
      path: '/data/anime',
      accessible: true,
      folders: [folder('Frieren', root: '/data/anime')],
    ),
  ];

  final lookups = <String, List<AddCandidate>>{
    'Andor (2022)': [
      series('Andor', tvdbId: 1, year: 2022, network: 'Disney+'),
      series('Andor Extra', tvdbId: 11, year: 2023),
    ],
    'Severance': [
      series('Severance Rebooted', tvdbId: 2, year: 2022),
      series('Severance', tvdbId: 22, year: 2022),
    ],
    'Zzqx Show': const [],
    'Slow Horses': [series('Slow Horses', tvdbId: 4, year: 2022, held: true)],
    'Lookup Trouble': [series('Lookup Trouble', tvdbId: 5)],
    'Frieren': [series('Frieren', tvdbId: 6, year: 2023)],
    'tvdb:7': [series('Zzqx Found By Hand', tvdbId: 7, year: 2020)],
  };

  final lookupFailures = <String, ServiceFailure>{};

  final addFailures = <String, ServiceFailure>{};

  Completer<void>? gate;

  Completer<void>? addGate;

  final once = <String, Completer<void>>{};

  void Function(UnmappedFolder folder)? onAdd;

  final searched = <String>[];
  final added = <(AddCandidate, AddChoices, UnmappedFolder)>[];
  var rootReads = 0;

  ServiceFailure? rootFailure;

  AddOptions options = const AddOptions(
    serverOptions: [
      ServerOption(
        kind: ServerOptionKind.rootFolder,
        id: 1,
        label: '/data/tv',
        freeSpace: 80 * gb,
      ),
      ServerOption(
        kind: ServerOptionKind.rootFolder,
        id: 2,
        label: '/data/anime',
      ),
      ServerOption(kind: ServerOptionKind.qualityProfile, id: 3, label: 'Any'),
      ServerOption(kind: ServerOptionKind.qualityProfile, id: 4, label: 'HD'),
      ServerOption(kind: ServerOptionKind.tag, id: 7, label: 'kids'),
    ],
    monitorOptions: [
      MonitorOption(id: 'all', label: _all),
      MonitorOption(id: 'none', label: _none),
    ],
  );
}

class _Import implements ExistingImport {
  _Import(this.server);

  final ImportServer server;

  @override
  Set<MediaKind> get itemKinds => server.kinds;

  @override
  ServiceResult<List<AddCandidate>> lookup(String term) async {
    server.searched.add(term);
    final answer = server.lookups[term] ?? const <AddCandidate>[];
    await server.once.remove(term)?.future;
    await server.gate?.future;
    if (server.lookupFailures[term] case final failure?) return Err(failure);
    return Ok(answer);
  }

  @override
  ServiceResult<AddCandidate> find(AddCandidate candidate) async =>
      Ok(candidate);

  @override
  ServiceResult<AddOptions> addOptions(MediaKind kind) async =>
      Ok(server.options);

  @override
  ServiceResult<ItemRef> add(
    AddCandidate candidate,
    AddChoices choices,
  ) async => throw StateError('the import adds only through addExisting');

  @override
  ServiceResult<List<ImportRoot>> importRoots() async {
    server.rootReads++;
    return switch (server.rootFailure) {
      final failure? => Err(failure),
      null => Ok(server.roots),
    };
  }

  @override
  ServiceResult<ItemRef> addExisting(
    AddCandidate candidate,
    AddChoices choices,
    UnmappedFolder folder,
  ) async {
    server.added.add((candidate, choices, folder));
    await server.addGate?.future;
    server.onAdd?.call(folder);
    if (server.addFailures[folder.name] case final failure?) {
      return Err(failure);
    }
    return Ok(
      ItemRef(
        instanceId: 'i',
        kind: server.kind,
        remoteId: 100 + server.added.length,
      ),
    );
  }
}

class ImportModule extends FakeModule {
  ImportModule(this.server)
    : super(
        switch (server.kind) {
          MediaKind.movie => 'films',
          MediaKind.artist => 'music',
          _ => 'shows',
        },
        itemKind: server.kind,
        category: switch (server.kind) {
          MediaKind.movie => ModuleCategory.movies,
          MediaKind.artist => ModuleCategory.music,
          _ => ModuleCategory.series,
        },
        offers: {CapabilityKind.lookup},
      );

  final ImportServer server;

  @override
  T? capability<T extends Capability>(InstanceContext context) {
    final Capability? found = switch (T) {
      const (LookupProvider) => _Import(server),
      _ => null,
    };
    return found as T?;
  }
}

class ImportHarness {
  ImportHarness._(this.app, this.server, this.id);

  final TestApp app;
  final ImportServer server;
  final String id;

  static Future<ImportHarness> start(
    WidgetTester tester, {
    Size size = const Size(400, 5000),
    ImportServer? server,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final used = server ?? ImportServer();
    final module = ImportModule(used);
    final app = await TestApp.start(tester, modules: [module]);
    final id = await app.add(module, switch (used.kind) {
      MediaKind.movie => 'Films',
      MediaKind.artist => 'Music',
      _ => 'Shows',
    });
    return ImportHarness._(app, used, id);
  }

  Future<void> pump(
    WidgetTester tester, {
    double textScale = 1,
    bool trueBlack = false,
    Widget Function(String id)? home,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(app.services)],
        retry: (_, _) => null,
        child: MaterialApp(
          theme: ArrTheme.light(),
          darkTheme: ArrTheme.dark(trueBlack: trueBlack),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: home?.call(id) ?? ImportExistingScreen(instanceId: id),
        ),
      ),
    );
    await settleAll(tester);
  }

  Future<void> settleAll(WidgetTester tester) async {
    await settle(tester);
    await tester.pumpAndSettle();
    await settle(tester);
    await tester.pumpAndSettle();
  }

  Future<void> stop(WidgetTester tester) => app.stop(tester);
}

AddCandidate movie(
  String title, {
  required int tmdbId,
  int? year,
  bool held = false,
}) => AddCandidate(
  kind: MediaKind.movie,
  title: title,
  year: year,
  externalIds: ExternalIds(tmdbId: tmdbId),
  existingRefs: [
    if (held) ItemRef(instanceId: 'i', kind: MediaKind.movie, remoteId: tmdbId),
  ],
);

String _movieOnly(BuildContext context) => 'Movie only';

class MovieImportServer extends ImportServer {
  MovieImportServer() {
    roots = [
      ImportRoot(
        id: 1,
        path: '/data/movies',
        accessible: true,
        freeSpace: 80 * gb,
        folders: [
          folder('Sintel (2010)', root: '/data/movies'),
          folder('Big Buck Bunny', root: '/data/movies'),
          folder('Tears of Steel', root: '/data/movies'),
          folder('Zzqx Film', root: '/data/movies'),
          folder('Elephants Dream', root: '/data/movies'),
          folder('Sintel Copy', root: '/data/movies'),
        ],
      ),
    ];
    lookups
      ..clear()
      ..addAll({
        'Sintel (2010)': [
          movie('Sintel', tmdbId: 45745, year: 2010),
          movie('Sintel Reborn', tmdbId: 46, year: 2011),
        ],
        'Big Buck Bunny': [
          movie('Big Buck Bunny', tmdbId: 10378, year: 2008),
          movie('Big Buck Bunny', tmdbId: 1627969),
        ],
        'Tears of Steel': [movie('Tears of Steel', tmdbId: 133701, year: 2012)],
        'Zzqx Film': const [],
        'Elephants Dream': [
          movie('Elephants Dream', tmdbId: 9761, year: 2006, held: true),
        ],
        'Sintel Copy': [movie('Sintel', tmdbId: 45745, year: 2010)],
      });
    options = const AddOptions(
      serverOptions: [
        ServerOption(
          kind: ServerOptionKind.rootFolder,
          id: 1,
          label: '/data/movies',
          freeSpace: 80 * gb,
        ),
        ServerOption(
          kind: ServerOptionKind.qualityProfile,
          id: 3,
          label: 'Any',
        ),
        ServerOption(kind: ServerOptionKind.qualityProfile, id: 4, label: 'HD'),
      ],
      monitorOptions: [
        MonitorOption(id: 'movieOnly', label: _movieOnly),
        MonitorOption(id: 'none', label: _none),
      ],
    );
  }

  @override
  MediaKind get kind => MediaKind.movie;
}

AddCandidate artist(String title, {required String mbid, bool held = false}) =>
    AddCandidate(
      kind: MediaKind.artist,
      title: title,
      externalIds: ExternalIds(musicBrainzId: mbid),
      existingRefs: [
        if (held) ItemRef(instanceId: 'i', kind: MediaKind.artist, remoteId: 1),
      ],
    );

AddCandidate album(String title, {required String mbid}) => AddCandidate(
  kind: MediaKind.album,
  title: title,
  parentTitle: 'Somebody',
  externalIds: ExternalIds(musicBrainzId: mbid),
);

String _allAlbums(BuildContext context) => 'All albums';

String _newestAlbums(BuildContext context) => 'Only newer albums';

class MusicImportServer extends ImportServer {
  MusicImportServer() {
    roots = [
      ImportRoot(
        id: 1,
        path: '/data/music',
        accessible: true,
        freeSpace: 80 * gb,
        folders: [
          folder('Portishead', root: '/data/music'),
          folder('Nirvana', root: '/data/music'),
          folder('Radiohead', root: '/data/music'),
          folder('Zzqx Band', root: '/data/music'),
          folder('Massive Attack', root: '/data/music'),
          folder('Portishead Live', root: '/data/music'),
        ],
      ),
    ];
    lookups
      ..clear()
      ..addAll({
        'Portishead': [
          album('Portishead', mbid: 'album-1'),
          artist('Portishead', mbid: 'artist-1'),
        ],
        'Nirvana': [
          artist('Nirvana', mbid: 'artist-2'),
          artist('Nirvana', mbid: 'artist-22'),
        ],
        'Radiohead': [
          artist('Radiohead Cover Brasil', mbid: 'artist-33'),
          artist('Radiohead', mbid: 'artist-3'),
        ],
        'Zzqx Band': [album('Zzqx', mbid: 'album-4')],
        'Massive Attack': [
          artist('Massive Attack', mbid: 'artist-5', held: true),
        ],
        'Portishead Live': [artist('Portishead', mbid: 'artist-1')],
      });
    options = const AddOptions(
      serverOptions: [
        ServerOption(
          kind: ServerOptionKind.rootFolder,
          id: 1,
          label: '/data/music',
          freeSpace: 80 * gb,
        ),
        ServerOption(
          kind: ServerOptionKind.qualityProfile,
          id: 3,
          label: 'Any',
        ),
        ServerOption(
          kind: ServerOptionKind.qualityProfile,
          id: 4,
          label: 'Lossless',
        ),
        ServerOption(
          kind: ServerOptionKind.metadataProfile,
          id: 5,
          label: 'Standard',
        ),
      ],
      monitorOptions: [
        MonitorOption(id: 'all', label: _allAlbums),
        MonitorOption(id: 'none', label: _none),
      ],
      monitorNewItemsOptions: [
        MonitorOption(id: 'all', label: _allAlbums),
        MonitorOption(id: 'new', label: _newestAlbums),
      ],
    );
  }

  @override
  MediaKind get kind => MediaKind.artist;

  @override
  Set<MediaKind> get kinds => {MediaKind.artist, MediaKind.album};
}
