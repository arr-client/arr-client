import '../../models/add_candidate.dart';
import '../../models/add_choices.dart';
import '../../models/add_options.dart';
import '../../models/item_ref.dart';
import '../../models/media_kind.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class LookupProvider implements Capability {
  Set<MediaKind> get itemKinds;

  ServiceResult<List<AddCandidate>> lookup(String term);

  ServiceResult<AddCandidate> find(AddCandidate candidate);

  ServiceResult<AddOptions> addOptions(MediaKind kind);

  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices);
}
