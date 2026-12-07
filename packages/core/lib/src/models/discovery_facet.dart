enum DiscoveryFacetKind { genre, network, studio }

final class DiscoveryFacet {
  const DiscoveryFacet({
    required this.kind,
    required this.id,
    required this.name,
  });

  final DiscoveryFacetKind kind;

  final int id;

  final String name;

  @override
  bool operator ==(Object other) =>
      other is DiscoveryFacet &&
      other.kind == kind &&
      other.id == id &&
      other.name == name;

  @override
  int get hashCode => Object.hash(kind, id, name);
}

const knownNetworks = [
  DiscoveryFacet(kind: DiscoveryFacetKind.network, id: 213, name: 'Netflix'),
  DiscoveryFacet(kind: DiscoveryFacetKind.network, id: 49, name: 'HBO'),
  DiscoveryFacet(kind: DiscoveryFacetKind.network, id: 2739, name: 'Disney+'),
  DiscoveryFacet(
    kind: DiscoveryFacetKind.network,
    id: 1024,
    name: 'Prime Video',
  ),
  DiscoveryFacet(kind: DiscoveryFacetKind.network, id: 2552, name: 'Apple TV+'),
  DiscoveryFacet(kind: DiscoveryFacetKind.network, id: 453, name: 'Hulu'),
];

const knownStudios = [
  DiscoveryFacet(kind: DiscoveryFacetKind.studio, id: 420, name: 'Marvel'),
  DiscoveryFacet(kind: DiscoveryFacetKind.studio, id: 2, name: 'Disney'),
  DiscoveryFacet(kind: DiscoveryFacetKind.studio, id: 3, name: 'Pixar'),
  DiscoveryFacet(
    kind: DiscoveryFacetKind.studio,
    id: 174,
    name: 'Warner Bros.',
  ),
  DiscoveryFacet(kind: DiscoveryFacetKind.studio, id: 33, name: 'Universal'),
  DiscoveryFacet(kind: DiscoveryFacetKind.studio, id: 4, name: 'Paramount'),
];
