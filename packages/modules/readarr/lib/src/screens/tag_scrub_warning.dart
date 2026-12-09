library;

import '../l10n/generated/readarr_localizations.dart';
import '../models/unmapped_record.dart';

String? scrubWarning(ReadarrLocalizations strings, TagScrub scrub) =>
    switch (scrub) {
      TagScrub.off => null,
      TagScrub.on => strings.tagScrubs,
      TagScrub.unknown => strings.tagScrubUnknown,
    };
