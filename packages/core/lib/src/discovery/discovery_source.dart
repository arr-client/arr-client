import '../models/discovery_facet.dart';
import '../module/module_route.dart';
import '../module/service_result.dart';
import 'discovery_shelf.dart';

abstract interface class DiscoverySource {
  String get id;

  String get instanceId;

  List<DiscoveryShelfSpec> shelves(List<DiscoverySeed> library);

  ServiceResult<List<DiscoveryFacet>> facets();

  ServiceResult<List<DiscoveryEntry>> load(DiscoveryShelfSpec spec);

  ModuleRoute? detailRoute(DiscoveryEntry entry);

  ModuleRoute? requestRoute(DiscoveryEntry entry);
}
