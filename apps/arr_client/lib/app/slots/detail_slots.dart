library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'cast_and_trailer_slot.dart';
import 'download_progress_slot.dart';
import 'more_like_this_slot.dart';
import 'requested_in_seerr_slot.dart';
import 'subtitles_slot.dart';

Widget buildDetailSlot(BuildContext context, DetailSlot slot) =>
    switch (slot.name) {
      DetailSlotName.requestedInSeerr => RequestedInSeerrSlot(
        key: ValueKey((slot.item, slot.tmdbId)),
        item: slot.item,
        tmdbId: slot.tmdbId,
      ),
      DetailSlotName.moreLikeThis => MoreLikeThisSlot(
        key: ValueKey((slot.item, slot.tmdbId)),
        item: slot.item,
        tmdbId: slot.tmdbId,
      ),
      DetailSlotName.castAndTrailer => CastAndTrailerSlot(
        key: ValueKey((slot.item, slot.tmdbId)),
        item: slot.item,
        tmdbId: slot.tmdbId,
        title: slot.title,
      ),
      DetailSlotName.trailer => CastAndTrailerSlot(
        key: ValueKey((slot.item, slot.tmdbId, slot.name)),
        item: slot.item,
        tmdbId: slot.tmdbId,
        title: slot.title,
        part: CastAndTrailerPart.trailer,
      ),
      DetailSlotName.watchProviders => CastAndTrailerSlot(
        key: ValueKey((slot.item, slot.tmdbId, slot.name)),
        item: slot.item,
        tmdbId: slot.tmdbId,
        title: slot.title,
        part: CastAndTrailerPart.watchProviders,
      ),
      DetailSlotName.downloadProgress => DownloadProgressSlot(
        key: ValueKey(slot.item),
        item: slot.item,
      ),
      DetailSlotName.subtitles => SubtitlesSlot(
        key: ValueKey((slot.item, slot.parent)),
        item: slot.item,
        parent: slot.parent,
      ),
    };
