library;

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/readarr_localizations.dart';

String releaseDay(BuildContext context, DateTime date) =>
    formatDay(context, DateTime(date.year, date.month, date.day));

String? ratingText(ReadarrLocalizations strings, List<Rating> ratings) {
  final rating = ratings.where((rating) => rating.value > 0).firstOrNull;
  if (rating == null) return null;
  final value = rating.value.toStringAsFixed(1);
  return switch (rating.votes) {
    final votes? when votes > 0 => strings.ratingValue(value, votes),
    _ => strings.ratingValueOnly(value),
  };
}

int? bookPagesOf(Book book) {
  final pages =
      book.editions
          .where((edition) => edition.monitored)
          .firstOrNull
          ?.pageCount ??
      book.pageCount;
  return pages != null && pages > 0 ? pages : null;
}

List<(String, String)> bookFacts(
  BuildContext context,
  ReadarrLocalizations strings,
  Book book,
) {
  final pages = bookPagesOf(book);
  final genres = book.genres.join(strings.listSeparator);
  return [
    if (book.releaseDate case final date?)
      (strings.releaseDateFact, releaseDay(context, date)),
    if (ratingText(strings, book.ratings) case final rating?)
      (strings.ratingFact, rating),
    if (pages != null) (strings.pagesFact, '$pages'),
    if (genres.isNotEmpty) (strings.genresFact, genres),
    if (book.seriesTitle case final series?) (strings.seriesFact, series),
    if (book.disambiguation case final text?)
      (strings.disambiguationFact, text),
  ];
}

List<(String, String)> authorFacts(
  BuildContext context,
  ReadarrLocalizations strings,
  Author author,
  List<Book> books, {
  required DateTime now,
}) {
  final dated = [
    for (final book in books)
      if (book.releaseDate != null) book,
  ]..sort((a, b) => a.releaseDate!.compareTo(b.releaseDate!));
  final next = dated
      .where((book) => book.releaseDate!.isAfter(now))
      .firstOrNull;
  final last = dated
      .where((book) => !book.releaseDate!.isAfter(now))
      .lastOrNull;
  String named(Book book) =>
      strings.bookWithDate(book.title, releaseDay(context, book.releaseDate!));
  final genres = author.genres.join(strings.listSeparator);
  final status = switch (author.status) {
    SeriesStatus.continuing => strings.authorStatusContinuing,
    SeriesStatus.ended => strings.authorStatusEnded,
    _ => null,
  };
  return [
    if (status != null) (strings.statusFact, status),
    if (ratingText(strings, author.ratings) case final rating?)
      (strings.ratingFact, rating),
    if (genres.isNotEmpty) (strings.genresFact, genres),
    if (next != null) (strings.nextBookFact, named(next)),
    if (last != null) (strings.lastBookFact, named(last)),
  ];
}
