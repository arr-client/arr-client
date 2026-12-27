import '../../models/discovery_ref.dart';
import '../../models/media_image.dart';
import '../module_route.dart';
import '../service_result.dart';

final class CastCredit {
  const CastCredit({
    required this.name,
    required this.route,
    this.character,
    this.photo,
  });

  final String name;

  final String? character;

  final MediaImage? photo;

  final ModuleRoute route;
}

final class TitleCastAndTrailer {
  const TitleCastAndTrailer({this.cast = const [], this.trailer});

  final List<CastCredit> cast;

  final Uri? trailer;
}

abstract interface class TitleCast {
  ServiceResult<TitleCastAndTrailer> castAndTrailer(DiscoveryRef ref);
}
