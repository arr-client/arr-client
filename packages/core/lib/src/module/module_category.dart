enum ModuleCategory {
  movies(label: 'Movies', isLinkTarget: true),

  series(label: 'Series', isLinkTarget: true),

  music(label: 'Music'),

  books(label: 'Books'),

  indexers(label: 'Indexer search'),

  subtitles(label: 'Subtitles', linksToTargets: true),

  requests(label: 'Requests'),

  downloadClient(label: 'Download progress');

  const ModuleCategory({
    required this.label,
    this.isLinkTarget = false,
    this.linksToTargets = false,
  });

  final String label;

  final bool isLinkTarget;

  final bool linksToTargets;
}
