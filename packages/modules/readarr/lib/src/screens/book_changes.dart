library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../adapters/book_editor.dart';
import '../l10n/generated/readarr_localizations.dart';
import '../models/quality_choice.dart';
import 'edition_page.dart';
import 'labels.dart';
import 'quality_page.dart';
import 'readarr_actions_controller.dart';
import 'readarr_controllers.dart';
import 'readarr_sources.dart';

Future<void> changeFileQuality(
  BuildContext context,
  WidgetRef ref,
  ReadarrSources sources,
  Book book,
  MediaFile file,
) async {
  final strings = ReadarrLocalizations.of(context);
  final controller = ref.read(
    readarrActionsProvider((sources, MediaTarget(book.ref))).notifier,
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
        fileName(file.path),
        choice.quality.name,
      ),
      confirmLabel: strings.changeQuality,
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;

    final stillListed = switch (ref.read(filesProvider((sources, book.ref)))) {
      ViewData(:final value, staleness: null) => value.any(
        (now) =>
            now.id == file.id &&
            now.path == file.path &&
            now.quality?.id == file.quality?.id,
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
      () => sources.editor.setQuality(book.ref, file, choice),
      accepted: strings.qualityChanged,
      outdated: strings.qualityOutdated,
    );
  } finally {
    controller.release();
  }
}

Future<void> changeBookEdition(
  BuildContext context,
  WidgetRef ref,
  ReadarrSources sources,
  Book book,
) async {
  final strings = ReadarrLocalizations.of(context);
  final controller = ref.read(
    readarrActionsProvider((sources, MediaTarget(book.ref))).notifier,
  );
  if (!controller.claim()) return;
  try {
    final choice = await Navigator.of(context).push<EditionChoice>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => EditionPage(
          editions: book.editions,
          switchesEditions: book.switchesEditions,
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    final effect = await sources.editor.editionEffect();
    if (!context.mounted) return;
    final name = editionName(strings, choice.edition);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.editionConfirmTitle,
      target: book.title,
      consequence: [
        strings.editionConsequence(name),
        switch (effect) {
          EditionEffect.keepsFiles => strings.editionKeepsFiles,
          EditionEffect.movesFiles => strings.editionMovesFiles,
          EditionEffect.unknown => strings.editionEffectUnknown,
        },
        choice.switchesEditions
            ? strings.editionSwitchingOn
            : strings.editionSwitchingOff,
      ].join('\n\n'),
      confirmLabel: strings.changeEdition,
    );
    if (!confirmed || !context.mounted) return;

    int? inUse(Book of) =>
        of.editions.where((edition) => edition.monitored).firstOrNull?.id;
    final current = inUse(book);
    final unchanged = switch (ref.read(bookProvider((sources, book.ref)))) {
      ViewData(:final value, staleness: null) =>
        inUse(value) == current &&
            value.switchesEditions == book.switchesEditions,
      _ => false,
    };
    final chosenId = choice.edition.id;
    if (!unchanged || chosenId == null) {
      _say(context, strings.editionOutdated);
      return;
    }
    await _send(
      context,
      controller,
      () => sources.editor.setEdition(
        book.ref,
        editionId: chosenId,
        currentId: current,
        switched: book.switchesEditions,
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
  ReadarrActionsController controller,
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
