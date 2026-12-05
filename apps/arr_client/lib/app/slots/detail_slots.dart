library;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import 'download_progress_slot.dart';
import 'subtitles_slot.dart';

Widget buildDetailSlot(BuildContext context, DetailSlot slot) =>
    switch (slot.name) {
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
