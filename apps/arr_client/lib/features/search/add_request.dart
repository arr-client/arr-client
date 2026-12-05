import 'package:core/core.dart';

final class AddRequest {
  const AddRequest(this.candidate, {this.artworkInstanceId});

  final AddCandidate candidate;

  final String? artworkInstanceId;
}
