final class RemoveOptions {
  const RemoveOptions({
    required this.removeFromClient,
    required this.blocklist,
    this.searchReplacement = false,
  });

  final bool removeFromClient;

  final bool blocklist;

  final bool searchReplacement;
}
