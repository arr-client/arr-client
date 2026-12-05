import 'candidate_facts.dart';
import 'external_ids.dart';
import 'item_ref.dart';
import 'json_object.dart';
import 'media_image.dart';
import 'media_kind.dart';

final class AddCandidate {
  const AddCandidate({
    required this.kind,
    required this.title,
    required this.externalIds,
    this.year,
    this.parentTitle,
    this.overview,
    this.images = const [],
    this.existingRefs = const [],
    this.sourceByInstance = const {},
    this.facts = const CandidateFacts(),
  });

  final MediaKind kind;

  final String title;

  final String? parentTitle;

  final ExternalIds externalIds;

  final int? year;

  final String? overview;

  final List<MediaImage> images;

  final List<ItemRef> existingRefs;

  final Map<String, JsonObject> sourceByInstance;

  final CandidateFacts facts;
}
