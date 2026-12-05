import 'language.dart';
import 'quality.dart';

final class ImportChoices {
  const ImportChoices({required this.qualities, this.languages = const []});

  final List<Quality> qualities;

  final List<Language> languages;
}
