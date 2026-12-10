library;

import 'package:core/core.dart';

const anyLanguageCutoff = 65535;

final class ProfileLanguage {
  const ProfileLanguage({
    required this.language,
    required this.skippedWithAudio,
  });

  final SubtitleLanguage language;

  final bool skippedWithAudio;
}

enum CutoffKind { none, anyLanguage, language }

final class LanguageProfile {
  const LanguageProfile({
    required this.id,
    required this.name,
    required this.languages,
    required this.cutoffKind,
    this.cutoff,
  });

  final int id;

  final String name;

  final List<ProfileLanguage> languages;

  final CutoffKind cutoffKind;

  final SubtitleLanguage? cutoff;
}

final _code = RegExp(r'^[A-Za-z]{2,3}([_-][A-Za-z]{2,4})?$');

bool _flag(Object? value) => value == 'True' || value == true;

ProfileLanguage _language(JsonObject item) {
  final code = switch (item['language']) {
    final String code when _code.hasMatch(code) => code,
    _ => '',
  };
  return ProfileLanguage(
    language: SubtitleLanguage(
      code: code,
      forced: _flag(item['forced']),
      hi: _flag(item['hi']),
    ),
    skippedWithAudio: _flag(item['audio_exclude']),
  );
}

LanguageProfile languageProfile(JsonObject record) {
  final id = switch (record['profileId']) {
    final int id when id >= 0 => id,
    _ => throw const FormatException('A profile has no number'),
  };
  final name = switch (record['name']) {
    final String name => name,
    _ => '',
  };
  final items = switch (record['items']) {
    final List<Object?> list => [
      for (final item in list)
        switch (item) {
          final JsonObject object => object,
          _ => throw const FormatException(
            'A profile language is not an object',
          ),
        },
    ],
    _ => throw const FormatException('A profile has no languages'),
  };
  final languages = [for (final item in items) _language(item)];
  final cutoff = record['cutoff'];
  if (cutoff == anyLanguageCutoff) {
    return LanguageProfile(
      id: id,
      name: name,
      languages: languages,
      cutoffKind: CutoffKind.anyLanguage,
    );
  }
  for (var index = 0; index < items.length; index++) {
    if (cutoff is int && items[index]['id'] == cutoff) {
      return LanguageProfile(
        id: id,
        name: name,
        languages: languages,
        cutoffKind: CutoffKind.language,
        cutoff: languages[index].language,
      );
    }
  }
  return LanguageProfile(
    id: id,
    name: name,
    languages: languages,
    cutoffKind: CutoffKind.none,
  );
}

List<LanguageProfile> readLanguageProfiles(Object? json) {
  final records = switch (json) {
    final List<Object?> list => list,
    _ => throw const FormatException('Not a list of language profiles'),
  };
  final profiles = [
    for (final record in records)
      languageProfile(switch (record) {
        final JsonObject object => object,
        _ => throw const FormatException('A profile is not an object'),
      }),
  ];
  return profiles..sort((a, b) => a.id.compareTo(b.id));
}

Map<int, LanguageProfile> profilesById(List<LanguageProfile> profiles) => {
  for (final profile in profiles) profile.id: profile,
};
