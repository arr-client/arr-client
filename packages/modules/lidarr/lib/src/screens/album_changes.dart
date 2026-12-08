library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/lidarr_localizations.dart';
import '../models/quality_choice.dart';
import 'edition_page.dart';
import 'labels.dart';
import 'lidarr_actions_controller.dart';
import 'lidarr_controllers.dart';
import 'lidarr_sources.dart';
import 'quality_page.dart';

Future<void> changeTrackQuality(
  BuildContext context,
  WidgetRef ref,
  LidarrSources sources,
  Track track,
  MediaFile file,
) async {
  final strings = LidarrLocalizations.of(context);
  final album = track.parent;
  if (album == null) return;
  final controller = ref.read(
    lidarrActionsProvider((sources, MediaTarget(album))).notifier,
  );
  if (!controller.claim()) return;
  try {
    final choice = await Navigator.of(context).push<QualityChoice>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) =>
            QualityPage(sources: sources, current: file.quality),
      ),
    );
    if (choice == null || !context.mounted) return;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.qualityConfirmTitle,
      target: file.path,
      consequence: strings.qualityConsequence(
        trackTitle(strings, track),
        choice.quality.name,
      ),
      confirmLabel: strings.changeQuality,
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;

    final stillListed = switch (ref.read(tracksProvider((sources, album)))) {
      ViewData(:final value, staleness: null) => value.any(
        (now) =>
            now.ref == track.ref &&
            now.file?.id == file.id &&
            now.file?.path == file.path &&
            now.file?.quality?.id == file.quality?.id,
      ),
      _ => false,
    };
    if (!stillListed) {
      _say(context, strings.qualityOutdated);
      return;
    }
    await _send(
      context,
      controller,
      () => sources.editor.setQuality(album, file, choice),
      accepted: strings.qualityChanged,
      outdated: strings.qualityOutdated,
    );
  } finally {
    controller.release();
  }
}

Future<void> changeAlbumEdition(
  BuildContext context,
  WidgetRef ref,
  LidarrSources sources,
  Album album,
) async {
  final strings = LidarrLocalizations.of(context);
  final controller = ref.read(
    lidarrActionsProvider((sources, MediaTarget(album.ref))).notifier,
  );
  if (!controller.claim()) return;
  try {
    final choice = await Navigator.of(context).push<EditionChoice>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => EditionPage(editions: album.editions),
      ),
    );
    if (choice == null || !context.mounted) return;
    final name = editionName(strings, choice.edition);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.editionConfirmTitle,
      target: album.title,
      consequence: choice.switchesEditions
          ? strings.editionConsequenceSwitching(name)
          : strings.editionConsequenceKept(name),
      confirmLabel: strings.changeEdition,
    );
    if (!confirmed || !context.mounted) return;

    int? inUse(Album of) =>
        of.editions.where((edition) => edition.monitored).firstOrNull?.id;
    final current = inUse(album);
    final unchanged = switch (ref.read(albumProvider((sources, album.ref)))) {
      ViewData(:final value, staleness: null) => inUse(value) == current,
      _ => false,
    };
    if (!unchanged) {
      _say(context, strings.editionOutdated);
      return;
    }
    await _send(
      context,
      controller,
      () => sources.editor.setEdition(
        album.ref,
        editionId: choice.edition.id,
        currentId: current,
        switchesEditions: choice.switchesEditions,
      ),
      accepted: strings.editionChanged,
      outdated: strings.editionOutdated,
    );
  } finally {
    controller.release();
  }
}

void _say(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

Future<void> _send(
  BuildContext context,
  LidarrActionsController controller,
  ServiceResult<void> Function() request, {
  required String accepted,
  required String outdated,
}) async {
  var changedMeanwhile = false;
  await runAction<void>(
    context,
    action: () async {
      final result = await controller.change(request);
      changedMeanwhile =
          result is Err<void, ServiceFailure> && result.error is Conflict;
      return result;
    },
    acceptedMessage: accepted,
    onRefresh: () {},
    onGone: () {},
    describeFailure: (message) => changedMeanwhile ? outdated : message,
  );
}
