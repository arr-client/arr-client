import 'credit_type.dart';
import 'media_image.dart';

final class Credit {
  const Credit({
    required this.person,
    required this.type,
    this.role,
    this.character,
    this.image,
  });

  final String person;

  final CreditType type;

  final String? role;

  final String? character;

  final MediaImage? image;
}
