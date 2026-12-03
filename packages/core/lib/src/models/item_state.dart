/// A library item's state, declared from highest to lowest precedence.
enum ItemState {
  /// In the queue, being transferred.
  downloading,

  /// A finished download is waiting on the user or the server: it is blocked,
  /// failed, or yet to be imported. Nothing is being transferred.
  needsAttention,

  /// All wanted files are present.
  downloaded,

  /// Some files are present.
  partial,

  /// Not monitored.
  unmonitored,

  /// Nothing wanted is released yet.
  unreleased,

  /// Wanted and absent.
  missing;

  /// The state of an item to which the given facts apply: where several do, the
  /// one that comes first in this enum wins.
  ///
  /// Where the facts come from depends on the item. A movie, episode, track or
  /// book holds its own file, and is itself what is wanted. A series, artist,
  /// author or album is a container: what it wants is what the server counts in
  /// its statistics (`episodeCount`, `trackCount`, `bookCount`), which is the
  /// parts that are released and monitored plus any with a file. The
  /// container's own monitored flag does not change that count.
  ///
  /// | Fact | Item with its own file | Container |
  /// |---|---|---|
  /// | [allWantedPresent] | has its file | wants some, and all have files |
  /// | [anyPresent] | has its file | some part has a file |
  /// | [monitored] | its own flag | its own flag |
  /// | [released] | is released | wants at least one released part |
  ///
  /// A track is monitored when its album is.
  ///
  /// So a movie with its file is downloaded whether or not it is monitored. A
  /// container that wants nothing has no files either: it is unmonitored if its
  /// flag is off, and otherwise unreleased if nothing of it has been released.
  /// A container whose released parts are all unmonitored is for the caller to
  /// report as not monitored, unless a monitored part is yet to be released
  /// (then it is unreleased): the count does not say whether any part has been
  /// released or is awaited, so the caller judges that and passes the facts.
  static ItemState resolve({
    required bool downloading,
    required bool allWantedPresent,
    required bool anyPresent,
    required bool monitored,
    required bool released,
    bool needsAttention = false,
  }) {
    if (downloading) return ItemState.downloading;
    if (needsAttention) return ItemState.needsAttention;
    if (allWantedPresent) return ItemState.downloaded;
    if (anyPresent) return ItemState.partial;
    if (!monitored) return ItemState.unmonitored;
    if (!released) return ItemState.unreleased;
    return ItemState.missing;
  }
}
