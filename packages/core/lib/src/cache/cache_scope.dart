import '../models/item_ref.dart';
import '../models/media_kind.dart';
import '../models/server_option.dart';
import 'cache_entry.dart';
import 'cache_snapshot.dart';
import 'cached.dart';

abstract interface class CacheScope {
  Future<CacheSnapshot?> read(MediaKind kind, {int? parentRemoteId});

  Future<CacheEntry?> entry(MediaKind kind, int remoteId);

  Future<void> replace(
    MediaKind kind,
    List<CacheEntry> entries, {
    int? parentRemoteId,
  });

  Future<void> put(CacheEntry entry);

  Future<void> remove(MediaKind kind, int remoteId);

  Stream<ItemRef> get removals;

  Stream<ItemRef> get changes;

  Future<Cached<List<ServerOption>>?> readOptions();

  Future<void> replaceOptions(List<ServerOption> options);

  Future<Cached<String>?> readDocument(String name);

  Future<void> writeDocument(String name, String body);
}
