library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
// ignore: experimental_member_use
import 'package:drift/remote.dart' show DriftRemoteException;
import 'package:sqlite3/common.dart' show CommonDatabase, SqliteException;

import '../instances/auth_kind.dart';
import '../instances/instance_link_type.dart';
import '../models/item_state.dart';
import '../models/media_kind.dart';

part 'database.g.dart';

bool isDamagedValue(Object error) {
  final cause = _thrown(error);
  return cause is FormatException || cause is ArgumentError;
}

Object _thrown(Object error) =>
    error is DriftRemoteException ? error.remoteCause : error;

Expression<Uint8List> storedBytes(Expression<String> column) =>
    column.cast<Uint8List>(DriftSqlType.blob);

String textOf(Uint8List bytes) => utf8.decode(bytes, allowMalformed: true);

Expression<int> storedNumber(Expression<int> column) =>
    column.cast<int>(DriftSqlType.int);

class IdListConverter extends TypeConverter<List<int>, String> {
  const IdListConverter();

  @override
  List<int> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List<Object?>).cast<int>().toList();

  @override
  String toSql(List<int> value) => jsonEncode(value);
}

@DataClassName('ProfileRow')
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('InstanceRow')
@TableIndex(name: 'instances_profile', columns: {#profileId})
class Instances extends Table {
  TextColumn get id => text()();
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get serviceType => text()();
  TextColumn get url => text()();
  TextColumn get authKind => textEnum<AuthKind>()();
  BoolColumn get authFailed => boolean().withDefault(const Constant(false))();
  TextColumn get certPin => text().nullable()();
  TextColumn get customCa => text().nullable()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get detectedVersion => text().nullable()();

  TextColumn get lastProbe => text().nullable()();
  TextColumn get unsupportedVersion => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('InstanceLinkRow')
@TableIndex(name: 'instance_links_target', columns: {#targetInstanceId})
class InstanceLinks extends Table {
  @ReferenceName('links')
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => textEnum<InstanceLinkType>()();
  @ReferenceName('linkedFrom')
  TextColumn get targetInstanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, type, targetInstanceId};
}

@DataClassName('PreferencesRow')
class AppPreferences extends Table {
  IntColumn get id => integer().withDefault(const Constant(0))();
  TextColumn get activeProfileId => text().nullable().references(
    Profiles,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get themeMode => text()
      .withDefault(const Constant('system'))
      .clientDefault(() => 'dark')();
  BoolColumn get trueBlack => boolean().withDefault(const Constant(false))();
  BoolColumn get dynamicColor => boolean().withDefault(const Constant(true))();
  BoolColumn get loadThirdPartyArtwork =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get appLockEnabled =>
      boolean().withDefault(const Constant(false))();
  IntColumn get appLockDelaySeconds =>
      integer().withDefault(const Constant(0))();
  BoolColumn get relativeDates => boolean().withDefault(const Constant(true))();
  TextColumn get timeFormat => text().withDefault(const Constant('system'))();
  TextColumn get firstWeekday => text().withDefault(const Constant('system'))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  bool get withoutRowId => true;

  @override
  List<String> get customConstraints => ['CHECK (id = 0)'];
}

@DataClassName('ViewPreferenceRow')
class ViewPreferences extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get library => text()();
  TextColumn get layout => text()();
  TextColumn get sort => text()();

  TextColumn get filters => text()();

  TextColumn get instanceScope => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {profileId, library};
}

@DataClassName('CalendarViewRow')
class CalendarViews extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();

  TextColumn get view => text()();

  @override
  Set<Column<Object>> get primaryKey => {profileId};
}

@DataClassName('LastAddChoicesRow')
class LastAddChoices extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();

  TextColumn get choices => text()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId};
}

@DataClassName('NotificationSubscriptionRow')
class NotificationSubscriptions extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get eventType => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, eventType};
}

@DataClassName('EventMarkerRow')
class EventMarkers extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get eventType => text()();
  TextColumn get lastSeenCursor => text().nullable()();

  TextColumn get openKeys => text().withDefault(const Constant('{}'))();

  TextColumn get requestSnapshot => text().withDefault(const Constant('{}'))();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, eventType};
}

@DataClassName('CacheEntryRow')
@TableIndex(
  name: 'cache_entries_parent',
  columns: {#instanceId, #kind, #parentRemoteId},
)
@TableIndex(
  name: 'cache_entries_title',
  columns: {#instanceId, #kind, #sortTitle},
)
class CacheEntries extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => textEnum<MediaKind>()();
  IntColumn get remoteId => integer()();
  IntColumn get parentRemoteId => integer().nullable()();
  TextColumn get sortTitle => text()();
  TextColumn get state => textEnum<ItemState>()();
  BoolColumn get monitored => boolean()();
  IntColumn get qualityProfileId => integer().nullable()();
  TextColumn get tagIds => text().map(const IdListConverter())();
  DateTimeColumn get addedAt => dateTime().nullable()();
  TextColumn get rawJson => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, kind, remoteId};
}

@DataClassName('CacheFetchRow')
class CacheFetches extends Table {
  static const noParent = -1;

  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => textEnum<MediaKind>()();
  IntColumn get parentRemoteId => integer()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, kind, parentRemoteId};
}

@DataClassName('CacheOptionsRow')
class CacheOptions extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();

  TextColumn get options => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId};
}

@DataClassName('CacheDocumentRow')
class CacheDocuments extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get body => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, name};
}

@DataClassName('SeenSeriesRow')
class SeenSeries extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  IntColumn get seriesId => integer()();
  DateTimeColumn get seenAt => dateTime()();
  IntColumn get fileCount => integer()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, seriesId};
}

@DataClassName('PendingSecretDeletionRow')
class PendingSecretDeletions extends Table {
  TextColumn get secretKey => text()();

  @override
  Set<Column<Object>> get primaryKey => {secretKey};
}

@DriftDatabase(
  tables: [
    Profiles,
    Instances,
    InstanceLinks,
    AppPreferences,
    ViewPreferences,
    LastAddChoices,
    CalendarViews,
    NotificationSubscriptions,
    EventMarkers,
    CacheEntries,
    CacheFetches,
    CacheOptions,
    SeenSeries,
    PendingSecretDeletions,
    CacheDocuments,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(QueryExecutor executor) : this._(executor, _WaitWhileBusy());

  AppDatabase._(QueryExecutor executor, this._wait)
    : super(_waiting(executor, _wait));

  final _WaitWhileBusy _wait;

  Future<void> nextRefusal() => _wait.turns.nextRefusal();

  static QueryExecutor _waiting(QueryExecutor executor, _WaitWhileBusy wait) {
    return executor is DatabaseConnection
        ? executor.withExecutor(
            executor.executor.interceptWith(wait, sticky: false),
          )
        : executor.interceptWith(wait, sticky: false);
  }

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (migrator, from, to) async {
      if (from < 2) await migrator.createTable(cacheOptions);
      if (from < 3) await migrator.createTable(calendarViews);
      if (from < 4) await migrator.createTable(seenSeries);
      if (from < 5) {
        await migrator.addColumn(appPreferences, appPreferences.relativeDates);
        await migrator.addColumn(appPreferences, appPreferences.timeFormat);
        await migrator.addColumn(appPreferences, appPreferences.firstWeekday);
      }
      if (from < 6) await migrator.createTable(cacheDocuments);
      if (from < 7) {
        await customStatement(
          'UPDATE notification_subscriptions SET enabled = 0 '
          "WHERE event_type IN ('downloadProblem', 'healthIssue', "
          "'failedRequest')",
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA busy_timeout = 100');
    },
  );
}

const _lockWait = Duration(seconds: 5);

const _retryAfter = Duration(milliseconds: 20);

void prepareConnection(CommonDatabase database) {
  database.execute('PRAGMA busy_timeout = ${_lockWait.inMilliseconds}');
  final waited = Stopwatch()..start();
  while (true) {
    try {
      database.select('PRAGMA user_version');
      return;
    } on SqliteException catch (error) {
      if (!_isBusy(error) || waited.elapsed > _lockWait) rethrow;
      sleep(_retryAfter);
    }
  }
}

bool _isBusy(Exception error) {
  final cause = _thrown(error);
  return cause is SqliteException && cause.resultCode == 5;
}

class _Turns {
  Completer<void>? _last;

  Duration refused = Duration.zero;

  final _refusals = <Completer<void>>[];

  Future<void> nextRefusal() {
    final next = Completer<void>();
    _refusals.add(next);
    return next.future;
  }

  void _refuse() {
    final waiting = List.of(_refusals);
    _refusals.clear();
    for (final next in waiting) {
      next.complete();
    }
  }

  Future<T> whileBusy<T>(Duration since, Future<T> Function() run) async {
    while (true) {
      final tried = Stopwatch()..start();
      try {
        return await run();
      } on Exception catch (error) {
        if (!_isBusy(error)) rethrow;
        _refuse();
        if (refused - since >= _lockWait) rethrow;
        await Future<void>.delayed(_retryAfter);
        refused += tried.elapsed;
      }
    }
  }

  Future<void Function()> take() async {
    final previous = _last;
    final own = _last = Completer<void>();
    if (previous != null) await previous.future;
    return () {
      if (own.isCompleted) return;
      if (identical(_last, own)) _last = null;
      own.complete();
    };
  }
}

class _WaitWhileBusy extends QueryInterceptor {
  final _turns = _Turns();

  _Turns get turns => _turns;

  Future<T> _inTurn<T>(Future<T> Function() run) async {
    final since = _turns.refused;
    final end = await _turns.take();
    try {
      return await _turns.whileBusy(since, run);
    } finally {
      end();
    }
  }

  @override
  Future<void> runCustom(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _inTurn(() => executor.runCustom(statement, args));

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _inTurn(() => executor.runInsert(statement, args));

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _inTurn(() => executor.runUpdate(statement, args));

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _inTurn(() => executor.runDelete(statement, args));

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => _inTurn(() => executor.runSelect(statement, args));

  @override
  TransactionExecutor beginTransaction(QueryExecutor parent) =>
      _TransactionInTurn(parent, _turns);

  @override
  Future<void> close(QueryExecutor inner) async {
    final end = await _turns.take();
    try {
      await inner.close();
    } finally {
      end();
    }
  }
}

class _TransactionInTurn extends TransactionExecutor {
  _TransactionInTurn(this._parent, this._turns);

  final QueryExecutor _parent;
  final _Turns _turns;

  Future<bool>? _opened;
  TransactionExecutor? _begun;
  void Function()? _end;

  TransactionExecutor get _inner =>
      _begun ?? (throw StateError('The transaction has not begun'));

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) => _opened ??= _begin(user);

  Future<bool> _begin(QueryExecutorUser user) async {
    final since = _turns.refused;
    final end = _end = await _turns.take();
    try {
      return await _turns.whileBusy(since, () async {
        final transaction = _parent.beginTransaction();
        final opened = await transaction.ensureOpen(user);
        _begun = transaction;
        return opened;
      });
    } catch (_) {
      end();
      rethrow;
    }
  }

  @override
  Future<void> send() async {
    await _begun?.send();
    _end?.call();
  }

  @override
  Future<void> rollback() async {
    try {
      await _begun?.rollback();
    } finally {
      _end?.call();
    }
  }

  @override
  SqlDialect get dialect => _parent.dialect;

  @override
  bool get supportsNestedTransactions => _inner.supportsNestedTransactions;

  @override
  TransactionExecutor beginTransaction() => _inner.beginTransaction();

  @override
  QueryExecutor beginExclusive() => _inner.beginExclusive();

  @override
  Future<void> runBatched(BatchedStatements statements) =>
      _inner.runBatched(statements);

  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) =>
      _inner.runCustom(statement, args);

  @override
  Future<int> runInsert(String statement, List<Object?> args) =>
      _inner.runInsert(statement, args);

  @override
  Future<int> runUpdate(String statement, List<Object?> args) =>
      _inner.runUpdate(statement, args);

  @override
  Future<int> runDelete(String statement, List<Object?> args) =>
      _inner.runDelete(statement, args);

  @override
  Future<List<Map<String, Object?>>> runSelect(
    String statement,
    List<Object?> args,
  ) => _inner.runSelect(statement, args);
}
