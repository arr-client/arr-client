enum ItemState {
  downloading,

  needsAttention,

  downloaded,

  partial,

  unmonitored,

  unreleased,

  missing;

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
