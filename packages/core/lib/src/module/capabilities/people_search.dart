import '../../models/discovery_title.dart';
import '../../models/media_image.dart';
import '../../models/result_page.dart';
import '../module_route.dart';
import '../service_result.dart';

final class PersonHit {
  const PersonHit({
    required this.id,
    required this.name,
    required this.route,
    this.knownFor,
    this.photo,
  });

  final int id;

  final String name;

  final String? knownFor;

  final MediaImage? photo;

  final ModuleRoute route;
}

final class DiscoverySearch {
  const DiscoverySearch({required this.titles, this.people = const []});

  final ResultPage<DiscoveryTitle> titles;

  final List<PersonHit> people;
}

abstract interface class PeopleSearch {
  ServiceResult<DiscoverySearch> searchWithPeople(String term, {int page = 1});
}
