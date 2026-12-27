import '../../models/discovery_category.dart';
import '../../models/discovery_facet.dart';
import '../../models/discovery_media_type.dart';
import '../../models/discovery_ref.dart';
import '../../models/discovery_title.dart';
import '../../models/result_page.dart';
import '../capability.dart';
import '../module_route.dart';
import '../service_result.dart';

abstract interface class DiscoveryProvider implements Capability {
  ServiceResult<ResultPage<DiscoveryTitle>> discover(
    DiscoveryCategory category, {
    int page = 1,
  });

  ServiceResult<ResultPage<DiscoveryTitle>> search(String term, {int page = 1});

  ServiceResult<ResultPage<DiscoveryTitle>> related(
    DiscoveryRef ref, {
    int page = 1,
  });

  ServiceResult<ResultPage<DiscoveryTitle>> similar(
    DiscoveryRef ref, {
    int page = 1,
  });

  ServiceResult<List<DiscoveryFacet>> genres(DiscoveryMediaType mediaType);

  ServiceResult<ResultPage<DiscoveryTitle>> browse(
    DiscoveryMediaType mediaType,
    DiscoveryFacet facet, {
    int page = 1,
  });

  ServiceResult<DiscoveryTitle> detail(DiscoveryRef ref);

  ModuleRoute entryRoute();

  ModuleRoute categoryRoute(DiscoveryCategory category);

  ModuleRoute facetRoute(DiscoveryMediaType mediaType, DiscoveryFacet facet);

  ModuleRoute detailRoute(DiscoveryTitle title);
}
