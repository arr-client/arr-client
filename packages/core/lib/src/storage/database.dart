/// The tables for what data-model.md persists, except credentials, which are
/// only in secure storage.
///
/// To change the schema, raise [AppDatabase.schemaVersion], add the upgrade
/// step with a test, and export the new schema from `packages/core`:
///
///     dart run drift_dev schema dump lib/src/storage/database.dart drift_schemas/
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
// Experimental in drift, but there is no other way to see what a database in
// another isolate threw. The tests with two connections would show a change.
// ignore: experimental_member_use
import 'package:drift/remote.dart' show DriftRemoteException;
import 'package:sqlite3/common.dart' show CommonDatabase, SqliteException;

import '../instances/auth_kind.dart';
import '../instances/instance_link_type.dart';
import '../models/item_state.dart';
import '../models/media_kind.dart';

part 'database.g.dart';

/// Whether [error] is what reading a stored value that cannot be understood
/// throws, as in a damaged database. A failure of the database itself is not.
bool isDamagedValue(Object error) {
  final cause = _thrown(error);
  // An ArgumentError is an unknown name of an enum.
  return cause is FormatException || cause is ArgumentError;
}

/// What was thrown: a database in another isolate wraps it.
Object _thrown(Object error) =>
    error is DriftRemoteException ? error.remoteCause : error;

/// A text column as the bytes stored, which a damaged value cannot fail to be
/// read as, unlike text that is not UTF-8. Read them with [textOf].
Expression<Uint8List> storedBytes(Expression<String> column) =>
    column.cast<Uint8List>(DriftSqlType.blob);

/// The text of [bytes], with a mark for what is none.
String textOf(Uint8List bytes) => utf8.decode(bytes, allowMalformed: true);

/// A number column as whatever number SQLite makes of what is stored, so that
/// a damaged value cannot fail the read.
Expression<int> storedNumber(Expression<int> column) =>
    column.cast<int>(DriftSqlType.int);

/// Stores a list of ids as a JSON array, which SQL can search with `json_each`.
class IdListConverter extends TypeConverter<List<int>, String> {
  /// Creates an [IdListConverter].
  const IdListConverter();

  @override
  List<int> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List<Object?>).cast<int>().toList();

  @override
  String toSql(List<int> value) => jsonEncode(value);
}

/// data-model.md Profile.
@DataClassName('ProfileRow')
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// data-model.md Instance, without its links.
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

  /// A JSON object: product, version, capabilities, permissions and
  /// newerThanTested.
  TextColumn get lastProbe => text().nullable()();
  TextColumn get unsupportedVersion => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// data-model.md Instance.links.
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

/// The app-wide part of data-model.md Preferences, in at most one row, whose id
/// is 0.
@DataClassName('PreferencesRow')
class AppPreferences extends Table {
  IntColumn get id => integer().withDefault(const Constant(0))();
  TextColumn get activeProfileId => text().nullable().references(
    Profiles,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  BoolColumn get trueBlack => boolean().withDefault(const Constant(false))();
  BoolColumn get dynamicColor => boolean().withDefault(const Constant(true))();
  BoolColumn get loadThirdPartyArtwork =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get appLockEnabled =>
      boolean().withDefault(const Constant(false))();
  IntColumn get appLockDelaySeconds =>
      integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  // An integer primary key of a rowid table is numbered by SQLite, which would
  // ignore the default.
  @override
  bool get withoutRowId => true;

  @override
  List<String> get customConstraints => ['CHECK (id = 0)'];
}

/// data-model.md Preferences.view, one row per profile and library.
@DataClassName('ViewPreferenceRow')
class ViewPreferences extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();
  TextColumn get library => text()();
  TextColumn get layout => text()();
  TextColumn get sort => text()();

  /// JSON.
  TextColumn get filters => text()();

  /// The one instance shown, or null for all. Not a foreign key: a scope that
  /// no longer resolves is dropped when read.
  TextColumn get instanceScope => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {profileId, library};
}

/// The view the calendar was left on, one row per profile.
@DataClassName('CalendarViewRow')
class CalendarViews extends Table {
  TextColumn get profileId =>
      text().references(Profiles, #id, onDelete: KeyAction.cascade)();

  /// The name of the view; one that is not known any more is ignored.
  TextColumn get view => text()();

  @override
  Set<Column<Object>> get primaryKey => {profileId};
}

/// data-model.md Preferences.lastAddChoices.
@DataClassName('LastAddChoicesRow')
class LastAddChoices extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();

  /// A JSON object.
  TextColumn get choices => text()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId};
}

/// data-model.md NotificationSubscription.
@DataClassName('NotificationSubscriptionRow')
class NotificationSubscriptions extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get eventType => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, eventType};
}

/// data-model.md EventMarker.
@DataClassName('EventMarkerRow')
class EventMarkers extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get eventType => text()();
  TextColumn get lastSeenCursor => text().nullable()();

  /// A JSON object: condition key to severity.
  TextColumn get openKeys => text().withDefault(const Constant('{}'))();

  /// A JSON object: request id to status and availability.
  TextColumn get requestSnapshot => text().withDefault(const Constant('{}'))();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, eventType};
}

/// data-model.md CacheEntry.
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

/// When a whole list was last fetched. It tells a list never fetched from one
/// fetched and empty.
@DataClassName('CacheFetchRow')
class CacheFetches extends Table {
  /// The [parentRemoteId] of a fetch of all entries of a kind. A null would not
  /// do: SQLite treats nulls in a primary key as distinct.
  static const noParent = -1;

  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();
  TextColumn get kind => textEnum<MediaKind>()();
  IntColumn get parentRemoteId => integer()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId, kind, parentRemoteId};
}

/// data-model.md CacheOptions.
@DataClassName('CacheOptionsRow')
class CacheOptions extends Table {
  TextColumn get instanceId =>
      text().references(Instances, #id, onDelete: KeyAction.cascade)();

  /// A JSON array.
  TextColumn get options => text()();
  DateTimeColumn get fetchedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {instanceId};
}

/// data-model.md PendingSecretDeletion. Keys only, never a secret.
@DataClassName('PendingSecretDeletionRow')
class PendingSecretDeletions extends Table {
  /// A key of secure storage. Not a foreign key: what it belonged to is gone.
  TextColumn get secretKey => text()();

  @override
  Set<Column<Object>> get primaryKey => {secretKey};
}

/// The app's database, for the repositories in core.
///
/// Times are stored as ISO 8601 text; write them in UTC. Deleting a profile or
/// an instance deletes the rows that belong to it.
///
/// The background isolate has its own connection. What finds the database
/// locked by the other one waits, and what is asked for meanwhile waits behind
/// it, so that everything is done in the order asked. A transaction takes the
/// write lock as it begins, so those of two connections never interleave. A
/// file is to be opened with [prepareConnection] as its `setup`.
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
    PendingSecretDeletions,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// The app chooses where the database lives.
  AppDatabase(QueryExecutor executor) : super(_waiting(executor));

  static QueryExecutor _waiting(QueryExecutor executor) {
    // Not sticky: what is inside a transaction has had its turn.
    final wait = _WaitWhileBusy();
    // A connection keeps its stream queries, which a bare executor would not.
    return executor is DatabaseConnection
        ? executor.withExecutor(
            executor.executor.interceptWith(wait, sticky: false),
          )
        : executor.interceptWith(wait, sticky: false);
  }

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (migrator, from, to) async {
      if (from < 2) await migrator.createTable(cacheOptions);
      if (from < 3) await migrator.createTable(calendarViews);
    },
    beforeOpen: (details) async {
      // Off by default in SQLite, and the cascades depend on it.
      await customStatement('PRAGMA foreign_keys = ON');
      // SQLite's own waiting for the other connection. Short, as it blocks the
      // thread; the longer waiting is done outside SQLite.
      await customStatement('PRAGMA busy_timeout = 100');
    },
  );
}

/// How long the other connection is waited for.
const _lockWait = Duration(seconds: 5);

const _retryAfter = Duration(milliseconds: 20);

/// The `setup` of a file's [AppDatabase], which waits while the other
/// connection keeps even reading from it. Opening reads the schema version,
/// and a database that could not is of no further use. It blocks its thread,
/// so the database is to have one of its own.
///
/// It gives up after [_lockWait] too, and an [AppDatabase] that then could not
/// be opened stays unusable. That is accepted: the app says that it could not
/// start, and its Retry makes a new one.
void prepareConnection(CommonDatabase database) {
  // What opening itself waits, until `beforeOpen` shortens it.
  database.execute('PRAGMA busy_timeout = ${_lockWait.inMilliseconds}');
  // SQLite's waiting is cut short by the signals of the Dart profiler, so the
  // time is also kept here.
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
  // 5 is SQLITE_BUSY.
  return cause is SqliteException && cause.resultCode == 5;
}

/// Gives one caller at a time its turn, in the order asked.
class _Turns {
  /// Completes when the last one asked for has ended; null while none is.
  Completer<void>? _last;

  /// How long, all told, whoever had its turn has been refused.
  Duration refused = Duration.zero;

  /// Runs [run], whose turn it is, again while the other connection keeps it
  /// from the database. It was asked for when [refused] was [since].
  ///
  /// It gives up once refusals have kept it waiting for [_lockWait] since then,
  /// its own and those of what was ahead of it: a lock that is never given up
  /// does not add up over the queue. Time behind what was not refused does not
  /// count, so a long transaction of this connection leaves what follows it its
  /// whole wait.
  ///
  /// The bound is not exact. What counts is the delays and the tries that were
  /// refused, not the try that finally gives up. And whatever is asked for
  /// after the budget is spent is still tried once, which SQLite itself waits
  /// for up to its `busy_timeout`, 100 ms. So with a lock that is never given
  /// up, N items queued together take about [_lockWait] plus N times 100 ms, not
  /// [_lockWait].
  ///
  /// The waiting is here and not SQLite's, which would block the thread, and is
  /// cut short by the signals of the Dart profiler.
  Future<T> whileBusy<T>(Duration since, Future<T> Function() run) async {
    while (true) {
      final tried = Stopwatch()..start();
      try {
        return await run();
      } on Exception catch (error) {
        if (!_isBusy(error) || refused - since >= _lockWait) rethrow;
        await Future<void>.delayed(_retryAfter);
        refused += tried.elapsed;
      }
    }
  }

  /// Completes when it is the caller's turn, with what ends it. Ending it again
  /// does nothing.
  Future<void Function()> take() async {
    final previous = _last;
    final own = _last = Completer<void>();
    if (previous != null) await previous.future;
    return () {
      if (own.isCompleted) return;
      // Nothing is kept for a later zone to wait on.
      if (identical(_last, own)) _last = null;
      own.complete();
    };
  }
}

/// Has statements and transactions outside a transaction take turns, and
/// repeats the one whose turn it is while the database is locked. A statement
/// refused for that by itself has had no effect.
///
/// A read waits its turn too, also where SQLite would let it past a refused
/// write, so that it sees what was written before it was asked for.
class _WaitWhileBusy extends QueryInterceptor {
  final _turns = _Turns();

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

  /// Also that of a batch.
  @override
  TransactionExecutor beginTransaction(QueryExecutor parent) =>
      _TransactionInTurn(parent, _turns);

  /// What waits is done first.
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

/// A transaction that has its turn from before it begins until it has ended.
/// Only its beginning is repeated: nothing in it is done twice.
///
/// A refused `COMMIT`, as while the other connection is reading, is not
/// repeated either, and the transaction fails. SQLite waits for that only as
/// long as its `busy_timeout`. The reads it can meet are short.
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
        // One that could not begin cannot be tried again.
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
    // After a failure, the rollback that follows ends the turn.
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
