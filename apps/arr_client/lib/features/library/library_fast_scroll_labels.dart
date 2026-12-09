library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../../src/l10n/generated/app_localizations.dart';
import 'library_entry.dart';
import 'library_facts.dart';
import 'library_fast_scroll_index.dart';
import 'library_query.dart';

enum FastScrollGroup {
  letter,
  year,
  month,
  size,
  group;

  static FastScrollGroup of(LibrarySortField field) => switch (field) {
    LibrarySortField.title ||
    LibrarySortField.network ||
    LibrarySortField.qualityProfile ||
    LibrarySortField.metadataProfile ||
    LibrarySortField.path ||
    LibrarySortField.tags ||
    LibrarySortField.lastName ||
    LibrarySortField.author => letter,
    LibrarySortField.year => year,
    LibrarySortField.added ||
    LibrarySortField.nextAiring ||
    LibrarySortField.previousAiring ||
    LibrarySortField.nextAlbum ||
    LibrarySortField.lastAlbum ||
    LibrarySortField.digitalRelease ||
    LibrarySortField.inCinemas ||
    LibrarySortField.physicalRelease ||
    LibrarySortField.nextBook ||
    LibrarySortField.lastBook ||
    LibrarySortField.releaseDate => month,
    LibrarySortField.size => size,
    _ => group,
  };
}

const _gigabyte = 1024 * 1024 * 1024;

const _episodeBand = 50;

const _runtimeBand = 30;

final _letters = RegExp(r'^\p{L}+$', unicode: true);

String fastScrollLetter(String key) {
  if (key.isEmpty) return '#';
  final first = String.fromCharCode(key.runes.first).toUpperCase();
  return _letters.hasMatch(first) ? first : '#';
}

String fastScrollPathLabel(String path) {
  final parts = [
    for (final part in path.split(RegExp(r'[\\/]')))
      if (part.trim().isNotEmpty) part.trim(),
  ];
  if (parts.isEmpty) return '#';
  if (parts.length == 1) return fastScrollLetter(parts.single.toLowerCase());
  return '${parts.first.toLowerCase()} · ${fastScrollLetter(parts.last.toLowerCase())}';
}

FastScrollLabel Function(LibraryEntry entry) fastScrollLabeler(
  BuildContext context,
  LibrarySortField field,
  LibraryNames Function(String instanceId) names,
) {
  final strings = AppLocalizations.of(context);
  final material = MaterialLocalizations.of(context);
  final none = (shown: '–', spoken: strings.libraryFastScrollNone);

  FastScrollLabel letter(String key) {
    final found = fastScrollLetter(key);
    return (
      shown: found,
      spoken: found == '#' ? strings.libraryFastScrollSymbols : found,
    );
  }

  FastScrollLabel same(String text) => (shown: text, spoken: text);

  FastScrollLabel size(int bytes) {
    final text = switch (bytes) {
      <= 0 => null,
      < _gigabyte => strings.libraryFastScrollSizeUnder1,
      < 10 * _gigabyte => strings.libraryFastScrollSize1To10,
      < 50 * _gigabyte => strings.libraryFastScrollSize10To50,
      < 100 * _gigabyte => strings.libraryFastScrollSize50To100,
      _ => strings.libraryFastScrollSizeOver100,
    };
    return text == null ? none : same(text);
  }

  return (entry) {
    if (field == LibrarySortField.title) return letter(entry.sortKey);
    final fact = factOf(entry, field, names(entry.instanceId));
    return switch (fact) {
      null => none,
      TextFact(:final text) when field == LibrarySortField.path => same(
        fastScrollPathLabel(text),
      ),
      TextFact(:final text) => letter(text.toLowerCase()),
      DateFact(:final date) => same(material.formatMonthYear(date.toLocal())),
      CountFact(:final count) when field == LibrarySortField.episodeCount =>
        same(
          strings.libraryFastScrollRange(
            count ~/ _episodeBand * _episodeBand,
            count ~/ _episodeBand * _episodeBand + _episodeBand - 1,
          ),
        ),
      CountFact(:final count) when field == LibrarySortField.runtime => same(
        strings.libraryFastScrollRange(
          count ~/ _runtimeBand * _runtimeBand,
          count ~/ _runtimeBand * _runtimeBand + _runtimeBand - 1,
        ),
      ),
      CountFact(:final count) => same('$count'),
      BytesFact(:final bytes) => size(bytes),
      RatingFact(:final value) => (
        shown: '${value.floor()}+',
        spoken: strings.libraryFastScrollRatingFrom(value.floor()),
      ),
      ProgressFact(:final percent) => same(
        '${percent >= 100 ? 100 : percent ~/ 10 * 10}%',
      ),
      StatusFact() ||
      MovieStatusFact() => same(factText(context, field, fact) ?? ''),
    };
  };
}
