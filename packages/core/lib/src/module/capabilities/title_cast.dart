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

final class WatchProvider {
  const WatchProvider({required this.id, required this.name, this.logo});

  final int id;

  final String name;

  final MediaImage? logo;
}

final class WatchRegion {
  const WatchRegion({
    required this.code,
    this.link,
    this.stream = const [],
    this.buy = const [],
  });

  final String code;

  final Uri? link;

  final List<WatchProvider> stream;

  final List<WatchProvider> buy;

  bool get isListed => stream.isNotEmpty || buy.isNotEmpty;
}

final class TitleCastAndTrailer {
  const TitleCastAndTrailer({
    this.cast = const [],
    this.trailer,
    this.watch = const [],
  });

  final List<CastCredit> cast;

  final Uri? trailer;

  final List<WatchRegion> watch;
}

abstract interface class TitleCast {
  ServiceResult<TitleCastAndTrailer> castAndTrailer(DiscoveryRef ref);
}
