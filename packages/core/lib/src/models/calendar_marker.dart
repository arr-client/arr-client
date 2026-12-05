enum CalendarMarker {
  seriesPremiere,

  seasonPremiere,

  midseasonFinale,

  seasonFinale,

  seriesFinale,

  special,

  cutoffNotMet,

  missingAbsoluteNumber,

  sceneNumberingNotVerified;

  bool get isPremiere => this == seriesPremiere || this == seasonPremiere;
}
