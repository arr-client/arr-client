library;

import 'package:drift/drift.dart';

import '../storage/database.dart';
import 'series_news.dart';

typedef SeenMarks = Map<String, Map<int, SeenMark>>;

abstract interface class SeenScope {
  Future<SeenMark?> read(int seriesId);

  Future<void> mark(int seriesId, SeenMark mark);
}

final class SeenRepository {
  SeenRepository(this._database);

  final AppDatabase _database;

  SeenScope scope(String instanceId) => _InstanceSeen(_database, instanceId);

  Stream<SeenMarks> watch() =>
      _database.select(_database.seenSeries).watch().map((rows) {
        final marks = <String, Map<int, SeenMark>>{};
        for (final row in rows) {
          (marks[row.instanceId] ??= {})[row.seriesId] = SeenMark(
            seenAt: row.seenAt.toUtc(),
            fileCount: row.fileCount,
          );
        }
        return marks;
      });
}

final class _InstanceSeen implements SeenScope {
  _InstanceSeen(this._database, this._instanceId);

  final AppDatabase _database;
  final String _instanceId;

  @override
  Future<SeenMark?> read(int seriesId) async {
    final row =
        await (_database.select(_database.seenSeries)..where(
              (row) =>
                  row.instanceId.equals(_instanceId) &
                  row.seriesId.equals(seriesId),
            ))
            .getSingleOrNull();
    return row == null
        ? null
        : SeenMark(seenAt: row.seenAt.toUtc(), fileCount: row.fileCount);
  }

  @override
  Future<void> mark(int seriesId, SeenMark mark) => _database
      .into(_database.seenSeries)
      .insertOnConflictUpdate(
        SeenSeriesCompanion.insert(
          instanceId: _instanceId,
          seriesId: seriesId,
          seenAt: mark.seenAt,
          fileCount: mark.fileCount,
        ),
      );
}
