import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../models/add_choices.dart';
import '../models/calendar_options.dart';
import '../models/discovery_media_type.dart';
import '../models/media_kind.dart';
import '../models/queue_view.dart';
import '../module/capabilities/wanted_provider.dart';
import '../storage/database.dart';
import 'app_lock.dart';
import 'app_theme_mode.dart';
import 'covers_layout.dart';
import 'display_preferences.dart';
import 'episode_columns.dart';
import 'followed_people.dart';
import 'hidden_titles.dart';
import 'home_view.dart';
import 'instance_option_id.dart';
import 'library_display.dart';
import 'library_filters.dart';
import 'library_layout.dart';
import 'library_sort.dart';
import 'library_view.dart';
import 'preferences.dart';
import 'preferences_json.dart';
import 'saved_filters.dart';
import 'saved_titles.dart';
import 'watch_region.dart';

class PreferencesRepository {
  static const _wantedLibrary = 'wanted';
  static const _releasesLibrary = 'releases';
  static const _queueLibrary = 'queue';
  static const _episodeColumnsLibrary = 'episode-columns';
  static const _discoverLibrary = 'discover';
  static const _searchLayoutLibrary = 'search-layout';
  static const _searchSortLibrary = 'search-sort';

  static const _albumsLayoutLibrary = 'albums-layout';

  static const _booksLayoutLibrary = 'books-layout';

  static const _calendarOptionsLibrary = 'calendar-options';

  static const _seenAlertsLibrary = 'alerts-seen';

  static const _booksSectionLibrary = 'books-section';

  static const _homeViewLibrary = 'home-view';

  static const _recentSearchesLibrary = 'recent-searches';

  static const _savedTitlesLibrary = 'saved-titles';
  static const _followedPeopleLibrary = 'followed-people';

  static const _hiddenTitlesLibrary = 'hidden-titles';

  static const _homeLastLookLibrary = 'home-last-look';

  static const _watchRegionLibrary = 'watch-region';

  PreferencesRepository(this._database);

  final AppDatabase _database;

  final _savedChanges = StreamController<String>.broadcast();
  final _followedChanges = StreamController<String>.broadcast();

  final _hiddenChanges = StreamController<String>.broadcast();

  Future<Preferences> read() async => _preferences(
    await _database.select(_database.appPreferences).getSingleOrNull(),
  );

  Stream<Preferences> watch() => _database
      .select(_database.appPreferences)
      .watchSingleOrNull()
      .map(_preferences)
      .distinct();

  Future<void> setActiveProfile(String profileId) =>
      _write(AppPreferencesCompanion(activeProfileId: Value(profileId)));

  Future<void> setThemeMode(AppThemeMode mode) =>
      _write(AppPreferencesCompanion(themeMode: Value(mode.name)));

  Future<void> setTrueBlack(bool value) =>
      _write(AppPreferencesCompanion(trueBlack: Value(value)));

  Future<void> setDynamicColor(bool value) =>
      _write(AppPreferencesCompanion(dynamicColor: Value(value)));

  Future<void> setLoadThirdPartyArtwork(bool value) =>
      _write(AppPreferencesCompanion(loadThirdPartyArtwork: Value(value)));

  Future<void> setRelativeDates(bool value) =>
      _write(AppPreferencesCompanion(relativeDates: Value(value)));

  Future<void> setTimeFormat(TimeFormat format) =>
      _write(AppPreferencesCompanion(timeFormat: Value(format.name)));

  Future<void> setFirstWeekday(FirstWeekday weekday) =>
      _write(AppPreferencesCompanion(firstWeekday: Value(weekday.name)));

  Future<void> setAppLock(AppLock lock) {
    RangeError.checkNotNegative(lock.delaySeconds, 'delaySeconds');
    return _write(
      AppPreferencesCompanion(
        appLockEnabled: Value(lock.enabled),
        appLockDelaySeconds: Value(lock.delaySeconds),
      ),
    );
  }

  Future<LibraryView> view(String profileId, MediaKind library) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(library.name),
            ))
            .getSingleOrNull();
    if (row == null) return const LibraryView();

    final ids = await _instanceIds(profileId);
    return _view(row).mapInstances((id) => ids.contains(id) ? id : null);
  }

  Future<Set<String>> _instanceIds(String profileId) async {
    final table = _database.instances;
    final query = _database.selectOnly(table)
      ..addColumns([table.id])
      ..where(table.profileId.equals(profileId));
    return {for (final one in await query.get()) one.read(table.id)!};
  }

  Future<void> saveView(
    String profileId,
    MediaKind library,
    LibraryView view,
  ) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(_row(profileId, library.name, view));

  Future<MediaKind> booksSection(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_booksSectionLibrary),
            ))
            .getSingleOrNull();
    return row != null && _view(row).sort.field == MediaKind.book.name
        ? MediaKind.book
        : MediaKind.author;
  }

  Future<void> saveBooksSection(String profileId, MediaKind section) =>
      _database
          .into(_database.viewPreferences)
          .insertOnConflictUpdate(
            _row(
              profileId,
              _booksSectionLibrary,
              LibraryView(sort: LibrarySort(field: section.name)),
            ),
          );

  Future<LibrarySort?> releaseOrder(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_releasesLibrary),
            ))
            .getSingleOrNull();
    return row == null ? null : _view(row).sort;
  }

  Future<void> saveReleaseOrder(String profileId, LibrarySort order) =>
      _database
          .into(_database.viewPreferences)
          .insertOnConflictUpdate(
            _row(profileId, _releasesLibrary, LibraryView(sort: order)),
          );

  Future<WantedQuery> wantedQuery(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_wantedLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return const WantedQuery();
    final view = _view(row);
    return WantedQuery(
      sort:
          WantedSort.values.asNameMap()[view.sort.field] ??
          (view.sort.field == 'series' ? WantedSort.title : null) ??
          const WantedQuery().sort,
      ascending: view.sort.ascending,
      monitored: view.filters.monitored ?? true,
    );
  }

  Future<void> saveWantedQuery(String profileId, WantedQuery query) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        _row(
          profileId,
          _wantedLibrary,
          LibraryView(
            sort: LibrarySort(
              field: query.sort.name,
              ascending: query.ascending,
            ),
            filters: LibraryFilters(monitored: query.monitored),
          ),
        ),
      );

  Future<({QueueSort sort, bool ascending})> queueSort(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_queueLibrary),
            ))
            .getSingleOrNull();
    const fallback = QueueView();
    if (row == null) {
      return (sort: fallback.sort, ascending: fallback.ascending);
    }
    final view = _view(row);
    return (
      sort: QueueSort.values.asNameMap()[view.sort.field] ?? fallback.sort,
      ascending: view.sort.ascending,
    );
  }

  Future<void> saveQueueSort(
    String profileId,
    QueueSort sort, {
    required bool ascending,
  }) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        _row(
          profileId,
          _queueLibrary,
          LibraryView(
            sort: LibrarySort(field: sort.name, ascending: ascending),
          ),
        ),
      );

  Future<Set<AlertMark>> seenAlerts(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_seenAlertsLibrary),
            ))
            .getSingleOrNull();
    return row == null ? const {} : _marks(row);
  }

  Future<void> saveSeenAlerts(String profileId, Set<AlertMark> marks) =>
      _database
          .into(_database.viewPreferences)
          .insertOnConflictUpdate(_seenAlertsRow(profileId, marks));

  Future<List<String>> recentSearches(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_recentSearchesLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return const [];
    final terms = decodeObject(row.filters)['terms'];
    if (terms is! List<Object?>) return const [];
    return [
      for (final term in terms)
        if (term is String && term.trim().isNotEmpty) term,
    ];
  }

  Future<void> saveRecentSearches(String profileId, List<String> terms) =>
      _database
          .into(_database.viewPreferences)
          .insertOnConflictUpdate(
            ViewPreferencesCompanion(
              profileId: Value(profileId),
              library: const Value(_recentSearchesLibrary),
              layout: Value(LibraryLayout.grid.name),
              sort: Value(encodeSort(const LibrarySort())),
              filters: Value(jsonEncode({'terms': terms})),
              instanceScope: const Value(null),
            ),
          );

  Future<DateTime?> homeLastLook(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_homeLastLookLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    final millis = decodeObject(row.filters)['at'];
    if (millis is! int) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }

  Future<void> saveHomeLastLook(String profileId, DateTime at) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        ViewPreferencesCompanion(
          profileId: Value(profileId),
          library: const Value(_homeLastLookLibrary),
          layout: Value(LibraryLayout.grid.name),
          sort: Value(encodeSort(const LibrarySort())),
          filters: Value(jsonEncode({'at': at.millisecondsSinceEpoch})),
          instanceScope: const Value(null),
        ),
      );

  Future<List<SavedTitle>> savedTitles(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_savedTitlesLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return const [];
    final titles = decodeObject(row.filters)['titles'];
    if (titles is! List<Object?>) return const [];
    return [for (final title in titles) ?SavedTitle.fromJson(title)]
        .take(savedTitleLimit)
        .toList();
  }

  Future<void> saveSavedTitles(
    String profileId,
    List<SavedTitle> titles,
  ) async {
    await _database
        .into(_database.viewPreferences)
        .insertOnConflictUpdate(
          ViewPreferencesCompanion(
            profileId: Value(profileId),
            library: const Value(_savedTitlesLibrary),
            layout: Value(LibraryLayout.grid.name),
            sort: Value(encodeSort(const LibrarySort())),
            filters: Value(
              jsonEncode({
                'titles': [
                  for (final title in titles.take(savedTitleLimit))
                    title.toJson(),
                ],
              }),
            ),
            instanceScope: const Value(null),
          ),
        );
    _savedChanges.add(profileId);
  }

  SavedTitlesScope savedTitlesScope(String profileId) =>
      _ProfileSavedTitles(this, profileId);

  Future<List<FollowedPerson>> followedPeople(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_followedPeopleLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return const [];
    final people = decodeObject(row.filters)['people'];
    if (people is! List<Object?>) return const [];
    return [for (final person in people) ?FollowedPerson.fromJson(person)]
        .take(followedPeopleLimit)
        .toList();
  }

  Future<void> saveFollowedPeople(
    String profileId,
    List<FollowedPerson> people,
  ) async {
    await _database
        .into(_database.viewPreferences)
        .insertOnConflictUpdate(
          ViewPreferencesCompanion(
            profileId: Value(profileId),
            library: const Value(_followedPeopleLibrary),
            layout: Value(LibraryLayout.grid.name),
            sort: Value(encodeSort(const LibrarySort())),
            filters: Value(
              jsonEncode({
                'people': [
                  for (final person in people.take(followedPeopleLimit))
                    person.toJson(),
                ],
              }),
            ),
            instanceScope: const Value(null),
          ),
        );
    _followedChanges.add(profileId);
  }

  FollowedPeopleScope followedPeopleScope(String profileId) =>
      _ProfileFollowedPeople(this, profileId);

  Future<List<HiddenTitle>> hiddenTitles(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_hiddenTitlesLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return const [];
    final titles = decodeObject(row.filters)['titles'];
    if (titles is! List<Object?>) return const [];
    return [for (final title in titles) ?HiddenTitle.fromJson(title)]
        .take(hiddenTitleLimit)
        .toList();
  }

  Future<void> saveHiddenTitles(
    String profileId,
    List<HiddenTitle> titles,
  ) async {
    await _database
        .into(_database.viewPreferences)
        .insertOnConflictUpdate(
          ViewPreferencesCompanion(
            profileId: Value(profileId),
            library: const Value(_hiddenTitlesLibrary),
            layout: Value(LibraryLayout.grid.name),
            sort: Value(encodeSort(const LibrarySort())),
            filters: Value(
              jsonEncode({
                'titles': [
                  for (final title in titles.take(hiddenTitleLimit))
                    title.toJson(),
                ],
              }),
            ),
            instanceScope: const Value(null),
          ),
        );
    _hiddenChanges.add(profileId);
  }

  HiddenTitlesScope hiddenTitlesScope(String profileId) =>
      _ProfileHiddenTitles(this, profileId);

  Set<AlertMark> _marks(ViewPreferenceRow row) {
    final marks = decodeObject(row.filters)['marks'];
    if (marks is! List<Object?>) return const {};
    return {
      for (final mark in marks)
        if (mark case [final String instance, final int id, final String state])
          AlertMark(instanceId: instance, itemId: id, state: state),
    };
  }

  ViewPreferencesCompanion _seenAlertsRow(
    String profileId,
    Set<AlertMark> marks,
  ) => ViewPreferencesCompanion(
    profileId: Value(profileId),
    library: const Value(_seenAlertsLibrary),
    layout: Value(LibraryLayout.grid.name),
    sort: Value(encodeSort(const LibrarySort())),
    filters: Value(
      jsonEncode({
        'marks': [
          for (final mark in marks) [mark.instanceId, mark.itemId, mark.state],
        ],
      }),
    ),
    instanceScope: const Value(null),
  );

  Future<Set<EpisodeColumn>> episodeColumns(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_episodeColumnsLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return EpisodeColumn.defaults;
    return EpisodeColumn.decode(_view(row).sort.field);
  }

  Future<void> saveEpisodeColumns(
    String profileId,
    Set<EpisodeColumn> columns,
  ) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        _row(
          profileId,
          _episodeColumnsLibrary,
          LibraryView(sort: LibrarySort(field: EpisodeColumn.encode(columns))),
        ),
      );

  EpisodeColumnsScope episodeColumnsScope(String profileId) =>
      _ProfileEpisodeColumns(this, profileId);

  Future<LibraryLayout> discoverLayout(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_discoverLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return LibraryLayout.list;
    final layout = _view(row).layout;
    return layout == LibraryLayout.grid ? layout : LibraryLayout.list;
  }

  Future<void> saveDiscoverLayout(String profileId, LibraryLayout layout) =>
      _database
          .into(_database.viewPreferences)
          .insertOnConflictUpdate(
            _row(
              profileId,
              _discoverLibrary,
              LibraryView(
                layout: layout == LibraryLayout.grid
                    ? layout
                    : LibraryLayout.list,
              ),
            ),
          );

  DiscoverLayoutScope discoverLayoutScope(String profileId) =>
      _ProfileDiscoverLayout(this, profileId);

  Future<LibraryLayout?> searchLayout(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_searchLayoutLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    return switch (LibraryLayout.values.asNameMap()[row.layout]) {
      null => null,
      LibraryLayout.grid => LibraryLayout.grid,
      _ => LibraryLayout.list,
    };
  }

  Future<void> saveSearchLayout(String profileId, LibraryLayout layout) =>
      _database
          .into(_database.viewPreferences)
          .insertOnConflictUpdate(
            _row(
              profileId,
              _searchLayoutLibrary,
              LibraryView(
                layout: layout == LibraryLayout.grid
                    ? layout
                    : LibraryLayout.list,
              ),
            ),
          );

  Future<String?> searchSort(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_searchSortLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    final field = _view(row).sort.field;
    return field.isEmpty ? null : field;
  }

  Future<void> saveSearchSort(String profileId, String sort) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        _row(
          profileId,
          _searchSortLibrary,
          LibraryView(sort: LibrarySort(field: sort)),
        ),
      );

  Future<CoversLayout> albumsLayout(String profileId) => _coversLayout(
    profileId,
    _albumsLayoutLibrary,
    fallback: CoversLayout.covers,
  );

  Future<void> saveAlbumsLayout(String profileId, CoversLayout layout) =>
      _saveCoversLayout(profileId, _albumsLayoutLibrary, layout);

  CoversLayoutScope albumsLayoutScope(String profileId) => _ProfileCoversLayout(
    this,
    profileId,
    _albumsLayoutLibrary,
    CoversLayout.covers,
  );

  Future<CoversLayout> booksLayout(String profileId) => _coversLayout(
    profileId,
    _booksLayoutLibrary,
    fallback: CoversLayout.covers,
  );

  Future<void> saveBooksLayout(String profileId, CoversLayout layout) =>
      _saveCoversLayout(profileId, _booksLayoutLibrary, layout);

  CoversLayoutScope booksLayoutScope(String profileId) => _ProfileCoversLayout(
    this,
    profileId,
    _booksLayoutLibrary,
    CoversLayout.covers,
  );

  Future<CoversLayout> _coversLayout(
    String profileId,
    String library, {
    required CoversLayout fallback,
  }) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) & row.library.equals(library),
            ))
            .getSingleOrNull();
    if (row == null) return fallback;
    return CoversLayout.decode(_view(row).sort.field);
  }

  Future<void> _saveCoversLayout(
    String profileId,
    String library,
    CoversLayout layout,
  ) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        _row(
          profileId,
          library,
          LibraryView(sort: LibrarySort(field: layout.name)),
        ),
      );

  Future<HomeView> homeView(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_homeViewLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return HomeView.services;
    try {
      return HomeView.decode(_view(row).sort.field);
    } on FormatException {
      return HomeView.services;
    }
  }

  Future<void> saveHomeView(String profileId, HomeView view) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        _row(
          profileId,
          _homeViewLibrary,
          LibraryView(sort: LibrarySort(field: view.name)),
        ),
      );

  Future<String?> watchRegion(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_watchRegionLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return null;
    final region = _view(row).sort.field;
    return isRegionCode(region) ? region : null;
  }

  Future<void> saveWatchRegion(String profileId, String region) {
    if (!isRegionCode(region)) {
      throw ArgumentError.value(region, 'region', 'is not a country code');
    }
    return _database
        .into(_database.viewPreferences)
        .insertOnConflictUpdate(
          _row(
            profileId,
            _watchRegionLibrary,
            LibraryView(sort: LibrarySort(field: region)),
          ),
        );
  }

  WatchRegionScope watchRegionScope(String profileId) =>
      _ProfileWatchRegion(this, profileId);

  Future<String?> calendarView(String profileId) async {
    final row = await (_database.select(
      _database.calendarViews,
    )..where((row) => row.profileId.equals(profileId))).getSingleOrNull();
    return row?.view;
  }

  Future<void> saveCalendarView(String profileId, String view) => _database
      .into(_database.calendarViews)
      .insertOnConflictUpdate(
        CalendarViewsCompanion.insert(profileId: profileId, view: view),
      );

  static const _displaySuffix = '-display';

  static String _displayLibrary(MediaKind library) =>
      '${library.name}$_displaySuffix';

  static bool _isDisplay(ViewPreferenceRow row) =>
      row.library.endsWith(_displaySuffix);

  static const _savedSuffix = '-saved';

  static String _savedLibrary(MediaKind library) =>
      '${library.name}$_savedSuffix';

  static bool _isSaved(ViewPreferenceRow row) =>
      row.library.endsWith(_savedSuffix);

  Future<SavedFilters> savedFilters(String profileId, MediaKind library) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_savedLibrary(library)),
            ))
            .getSingleOrNull();
    if (row == null) return const SavedFilters();
    return SavedFilters.fromJson(decodeObject(row.filters));
  }

  Future<void> saveSavedFilters(
    String profileId,
    MediaKind library,
    SavedFilters filters,
  ) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        _savedRow(profileId, _savedLibrary(library), filters),
      );

  Future<SavedFilters> updateSavedFilters(
    String profileId,
    MediaKind library,
    SavedFilters Function(SavedFilters saved) change,
  ) => _database.transaction(() async {
    final next = change(await savedFilters(profileId, library));
    final ids = await _instanceIds(profileId);
    final kept = next.mapInstances((id) => ids.contains(id) ? id : null);
    await saveSavedFilters(profileId, library, kept);
    return kept;
  });

  Future<int> savedFiltersLostWith(String instanceId) async {
    var lost = 0;
    for (final row in await _database.select(_database.viewPreferences).get()) {
      if (!_isSaved(row)) continue;
      final saved = SavedFilters.fromJson(decodeObject(row.filters));
      final kept = saved.mapInstances((id) => id == instanceId ? null : id);
      lost += saved.items.length - kept.items.length;
    }
    return lost;
  }

  ViewPreferencesCompanion _savedRow(
    String profileId,
    String library,
    SavedFilters filters,
  ) => ViewPreferencesCompanion(
    profileId: Value(profileId),
    library: Value(library),
    layout: Value(LibraryLayout.grid.name),
    sort: Value(encodeSort(const LibrarySort())),
    filters: Value(jsonEncode(filters.toJson())),
    instanceScope: const Value(null),
  );

  Future<LibraryDisplays> libraryDisplays(
    String profileId,
    MediaKind library,
  ) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_displayLibrary(library)),
            ))
            .getSingleOrNull();
    if (row == null) return const LibraryDisplays();
    return LibraryDisplays.fromJson(decodeObject(row.filters));
  }

  Future<void> saveLibraryDisplays(
    String profileId,
    MediaKind library,
    LibraryDisplays displays,
  ) => _database
      .into(_database.viewPreferences)
      .insertOnConflictUpdate(
        _displayRow(profileId, _displayLibrary(library), displays),
      );

  ViewPreferencesCompanion _displayRow(
    String profileId,
    String library,
    LibraryDisplays displays,
  ) => ViewPreferencesCompanion(
    profileId: Value(profileId),
    library: Value(library),
    layout: Value(LibraryLayout.grid.name),
    sort: Value(encodeSort(const LibrarySort())),
    filters: Value(jsonEncode(displays.toJson())),
    instanceScope: const Value(null),
  );

  Future<CalendarOptions> calendarOptions(String profileId) async {
    final row =
        await (_database.select(_database.viewPreferences)..where(
              (row) =>
                  row.profileId.equals(profileId) &
                  row.library.equals(_calendarOptionsLibrary),
            ))
            .getSingleOrNull();
    if (row == null) return const CalendarOptions();
    return CalendarOptions.fromJson(decodeObject(row.filters));
  }

  Future<void> saveCalendarOptions(String profileId, CalendarOptions options) =>
      _database
          .into(_database.viewPreferences)
          .insertOnConflictUpdate(_calendarOptionsRow(profileId, options));

  ViewPreferencesCompanion _calendarOptionsRow(
    String profileId,
    CalendarOptions options,
  ) => ViewPreferencesCompanion(
    profileId: Value(profileId),
    library: const Value(_calendarOptionsLibrary),
    layout: Value(LibraryLayout.grid.name),
    sort: Value(encodeSort(const LibrarySort())),
    filters: Value(jsonEncode(options.toJson())),
    instanceScope: const Value(null),
  );

  CalendarOptions _mapCalendarOptions(
    CalendarOptions options,
    String? Function(String instanceId) replace,
  ) => options.copyWith(
    tags: {
      for (final id in options.tags)
        if (replace(id.instanceId) case final instanceId?)
          InstanceOptionId(instanceId, id.optionId),
    },
  );

  Future<void> removeInstanceFromViews(
    String instanceId,
  ) => _database.transaction(() async {
    final rows = await _database.select(_database.viewPreferences).get();
    for (final row in rows) {
      if (row.library == _calendarOptionsLibrary) {
        final options = CalendarOptions.fromJson(decodeObject(row.filters));
        final without = _mapCalendarOptions(
          options,
          (id) => id == instanceId ? null : id,
        );
        if (without != options) {
          await _database
              .into(_database.viewPreferences)
              .insertOnConflictUpdate(
                _calendarOptionsRow(row.profileId, without),
              );
        }
        continue;
      }
      if (row.library == _recentSearchesLibrary) continue;
      if (row.library == _seenAlertsLibrary) {
        final marks = _marks(row);
        final without = {
          for (final mark in marks)
            if (mark.instanceId != instanceId) mark,
        };
        if (without.length != marks.length) {
          await _database
              .into(_database.viewPreferences)
              .insertOnConflictUpdate(_seenAlertsRow(row.profileId, without));
        }
        continue;
      }
      if (_isDisplay(row)) continue;
      if (_isSaved(row)) {
        final saved = SavedFilters.fromJson(decodeObject(row.filters));
        final without = saved.mapInstances(
          (id) => id == instanceId ? null : id,
        );
        if (without != saved) {
          await _database
              .into(_database.viewPreferences)
              .insertOnConflictUpdate(
                _savedRow(row.profileId, row.library, without),
              );
        }
        continue;
      }
      final view = _view(row);
      final without = view.mapInstances((id) => id == instanceId ? null : id);
      if (without == view) continue;
      await _database
          .update(_database.viewPreferences)
          .replace(_row(row.profileId, row.library, without));
    }
  });

  Future<void> copyViews({
    required String fromProfileId,
    required String toProfileId,
    required Map<String, String> instanceIds,
  }) => _database.transaction(() async {
    final rows = await (_database.select(
      _database.viewPreferences,
    )..where((row) => row.profileId.equals(fromProfileId))).get();
    for (final row in rows) {
      if (row.library == _calendarOptionsLibrary) {
        final options = CalendarOptions.fromJson(decodeObject(row.filters));
        await _database
            .into(_database.viewPreferences)
            .insertOnConflictUpdate(
              _calendarOptionsRow(
                toProfileId,
                _mapCalendarOptions(options, (id) => instanceIds[id]),
              ),
            );
        continue;
      }
      if (row.library == _seenAlertsLibrary ||
          row.library == _recentSearchesLibrary ||
          row.library == _homeLastLookLibrary ||
          row.library == _savedTitlesLibrary ||
          row.library == _hiddenTitlesLibrary ||
          row.library == _followedPeopleLibrary) {
        continue;
      }
      if (_isDisplay(row)) {
        await _database
            .into(_database.viewPreferences)
            .insertOnConflictUpdate(
              _displayRow(
                toProfileId,
                row.library,
                LibraryDisplays.fromJson(decodeObject(row.filters)),
              ),
            );
        continue;
      }
      if (_isSaved(row)) {
        await _database
            .into(_database.viewPreferences)
            .insertOnConflictUpdate(
              _savedRow(
                toProfileId,
                row.library,
                SavedFilters.fromJson(decodeObject(row.filters))
                    .mapInstances((id) => instanceIds[id]),
              ),
            );
        continue;
      }
      final copy = _view(row).mapInstances((id) => instanceIds[id]);
      await _database
          .into(_database.viewPreferences)
          .insertOnConflictUpdate(_row(toProfileId, row.library, copy));
    }
    final calendar = await calendarView(fromProfileId);
    if (calendar != null) await saveCalendarView(toProfileId, calendar);
  });

  Future<AddChoices?> lastAddChoices(String instanceId) async {
    final row = await (_database.select(
      _database.lastAddChoices,
    )..where((row) => row.instanceId.equals(instanceId))).getSingleOrNull();
    return row == null ? null : decodeAddChoices(row.choices);
  }

  Future<void> saveLastAddChoices(String instanceId, AddChoices choices) =>
      _database
          .into(_database.lastAddChoices)
          .insertOnConflictUpdate(
            LastAddChoicesCompanion.insert(
              instanceId: instanceId,
              choices: encodeAddChoices(choices),
            ),
          );

  Future<void> _write(AppPreferencesCompanion values) => _database
      .into(_database.appPreferences)
      .insert(values, onConflict: DoUpdate((_) => values));

  Preferences _preferences(PreferencesRow? row) {
    if (row == null) return const Preferences();
    return Preferences(
      activeProfileId: row.activeProfileId,
      themeMode:
          AppThemeMode.values.asNameMap()[row.themeMode] ?? AppThemeMode.system,
      trueBlack: row.trueBlack,
      dynamicColor: row.dynamicColor,
      loadThirdPartyArtwork: row.loadThirdPartyArtwork,
      appLock: AppLock(
        enabled: row.appLockEnabled,
        delaySeconds: row.appLockDelaySeconds,
      ),
      display: DisplayPreferences(
        relativeDates: row.relativeDates,
        timeFormat:
            TimeFormat.values.asNameMap()[row.timeFormat] ?? TimeFormat.system,
        firstWeekday:
            FirstWeekday.values.asNameMap()[row.firstWeekday] ??
            FirstWeekday.system,
      ),
    );
  }

  LibraryView _view(ViewPreferenceRow row) => LibraryView(
    layout: LibraryLayout.values.asNameMap()[row.layout] ?? LibraryLayout.grid,
    sort: decodeSort(row.sort),
    filters: decodeFilters(row.filters),
    instanceScope: row.instanceScope,
  );

  ViewPreferencesCompanion _row(
    String profileId,
    String library,
    LibraryView view,
  ) => ViewPreferencesCompanion(
    profileId: Value(profileId),
    library: Value(library),
    layout: Value(view.layout.name),
    sort: Value(encodeSort(view.sort)),
    filters: Value(encodeFilters(view.filters)),
    instanceScope: Value(view.instanceScope),
  );
}

final class _ProfileSavedTitles implements SavedTitlesScope {
  _ProfileSavedTitles(this._repository, this._profileId);

  final PreferencesRepository _repository;
  final String _profileId;

  @override
  Future<List<SavedTitle>> read() => _repository.savedTitles(_profileId);

  @override
  Future<List<SavedTitle>> add(SavedTitle title) async {
    final next = savedWith(await read(), title);
    await _repository.saveSavedTitles(_profileId, next);
    return next;
  }

  @override
  Future<List<SavedTitle>> remove(DiscoveryMediaType type, int tmdbId) async {
    final next = savedWithout(await read(), type, tmdbId);
    await _repository.saveSavedTitles(_profileId, next);
    return next;
  }

  @override
  Stream<List<SavedTitle>> changes() => _repository._savedChanges.stream
      .where((profile) => profile == _profileId)
      .asyncMap((_) => read());
}

final class _ProfileHiddenTitles implements HiddenTitlesScope {
  _ProfileHiddenTitles(this._repository, this._profileId);

  final PreferencesRepository _repository;
  final String _profileId;

  @override
  Future<List<HiddenTitle>> read() => _repository.hiddenTitles(_profileId);

  @override
  Future<List<HiddenTitle>> add(HiddenTitle title) async {
    final next = hiddenWith(await read(), title);
    await _repository.saveHiddenTitles(_profileId, next);
    return next;
  }

  @override
  Future<List<HiddenTitle>> remove(DiscoveryMediaType type, int tmdbId) async {
    final next = hiddenWithout(await read(), type, tmdbId);
    await _repository.saveHiddenTitles(_profileId, next);
    return next;
  }

  @override
  Stream<List<HiddenTitle>> changes() => _repository._hiddenChanges.stream
      .where((profile) => profile == _profileId)
      .asyncMap((_) => read());
}

final class _ProfileFollowedPeople implements FollowedPeopleScope {
  _ProfileFollowedPeople(this._repository, this._profileId);

  final PreferencesRepository _repository;
  final String _profileId;

  @override
  Future<List<FollowedPerson>> read() => _repository.followedPeople(_profileId);

  @override
  Future<List<FollowedPerson>> add(FollowedPerson person) async {
    final next = followedWith(await read(), person);
    await _repository.saveFollowedPeople(_profileId, next);
    return next;
  }

  @override
  Future<List<FollowedPerson>> remove(int id) async {
    final next = followedWithout(await read(), id);
    await _repository.saveFollowedPeople(_profileId, next);
    return next;
  }

  @override
  Stream<List<FollowedPerson>> changes() => _repository._followedChanges.stream
      .where((profile) => profile == _profileId)
      .asyncMap((_) => read());
}

final class _ProfileEpisodeColumns implements EpisodeColumnsScope {
  _ProfileEpisodeColumns(this._repository, this._profileId);

  final PreferencesRepository _repository;
  final String _profileId;

  @override
  Future<Set<EpisodeColumn>> read() => _repository.episodeColumns(_profileId);

  @override
  Future<void> save(Set<EpisodeColumn> columns) =>
      _repository.saveEpisodeColumns(_profileId, columns);
}

final class _ProfileWatchRegion implements WatchRegionScope {
  _ProfileWatchRegion(this._repository, this._profileId);

  final PreferencesRepository _repository;
  final String _profileId;

  @override
  Future<String?> read() => _repository.watchRegion(_profileId);

  @override
  Future<void> save(String region) =>
      _repository.saveWatchRegion(_profileId, region);
}

final class _ProfileDiscoverLayout implements DiscoverLayoutScope {
  _ProfileDiscoverLayout(this._repository, this._profileId);

  final PreferencesRepository _repository;
  final String _profileId;

  @override
  Future<LibraryLayout> read() => _repository.discoverLayout(_profileId);

  @override
  Future<void> save(LibraryLayout layout) =>
      _repository.saveDiscoverLayout(_profileId, layout);
}

final class _ProfileCoversLayout implements CoversLayoutScope {
  _ProfileCoversLayout(
    this._repository,
    this._profileId,
    this._library,
    this._fallback,
  );

  final PreferencesRepository _repository;
  final String _profileId;
  final String _library;
  final CoversLayout _fallback;

  @override
  Future<CoversLayout> read() =>
      _repository._coversLayout(_profileId, _library, fallback: _fallback);

  @override
  Future<void> save(CoversLayout layout) =>
      _repository._saveCoversLayout(_profileId, _library, layout);
}
