import '../../models/add_candidate.dart';
import '../../models/add_choices.dart';
import '../../models/add_options.dart';
import '../../models/item_ref.dart';
import '../../models/media_kind.dart';
import '../capability.dart';
import '../localized_text.dart';
import '../result.dart';
import '../service_failure.dart';
import '../service_result.dart';

abstract interface class LookupProvider implements Capability {
  Set<MediaKind> get itemKinds;

  ServiceResult<List<AddCandidate>> lookup(String term);

  ServiceResult<AddCandidate> find(AddCandidate candidate);

  ServiceResult<AddOptions> addOptions(MediaKind kind);

  ServiceResult<ItemRef> add(AddCandidate candidate, AddChoices choices);
}

abstract interface class ExplainedLookup implements LookupProvider {
  LocalizedText get emptyAnswerNote;

  Uri get helpPage;
}

final class LookupFound {
  const LookupFound(
    this.candidates, {
    this.failure,
    this.failedKinds = const {},
  });

  final List<AddCandidate> candidates;

  final ServiceFailure? failure;

  final Set<MediaKind> failedKinds;
}

final class AddedItem {
  const AddedItem(this.item, {this.searchFailure});

  final ItemRef item;

  final ServiceFailure? searchFailure;
}

abstract interface class SearchAfterAdd implements LookupProvider {
  ServiceResult<AddedItem> addThenSearch(
    AddCandidate candidate,
    AddChoices choices,
  );
}

ServiceResult<AddedItem> addItem(
  LookupProvider provider,
  AddCandidate candidate,
  AddChoices choices,
) async {
  if (provider case final SearchAfterAdd searching) {
    return searching.addThenSearch(candidate, choices);
  }
  return switch (await provider.add(candidate, choices)) {
    Ok(:final value) => Ok(AddedItem(value)),
    Err(:final error) => Err(error),
  };
}

abstract interface class PartialLookup implements LookupProvider {
  ServiceResult<LookupFound> lookupFound(String term);
}

ServiceResult<LookupFound> lookupFound(
  LookupProvider provider,
  String term,
) async {
  if (provider case final PartialLookup partial) {
    return partial.lookupFound(term);
  }
  return switch (await provider.lookup(term)) {
    Ok(:final value) => Ok(LookupFound(value)),
    Err(:final error) => Err(error),
  };
}
