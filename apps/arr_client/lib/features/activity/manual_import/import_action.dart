/// Confirming an import, sending it and saying how that went.
library;

import 'package:flutter/widgets.dart';
import 'package:ui/ui.dart';

import '../../../src/l10n/generated/app_localizations.dart';
import 'import_file.dart';
import 'import_labels.dart';
import 'manual_import_controller.dart';

/// Shows what importing [files] will do and, once confirmed, sends it.
Future<void> confirmImport(
  BuildContext context, {
  required String instanceName,
  required ManualImportState state,
  required List<ImportFile> files,
  required ManualImportController controller,
}) async {
  final strings = AppLocalizations.of(context);

  String describe(ImportFile file) {
    final candidate = file.candidate;
    return [
      file.name,
      importMatchLabel(strings, state, candidate),
      ...switch (state.kind) {
        ImportKind.movie => const <String>[],
        ImportKind.series => [
          importEpisodesLabel(context, strings, state, candidate),
        ],
        ImportKind.music => [
          importChildLabel(strings, state, candidate),
          strings.manualImportReleaseLine(
            importReleaseLabel(strings, state, candidate),
          ),
          ?importReleaseNote(strings, state, candidate),
          importTracksLabel(strings, state, candidate),
        ],
        ImportKind.book => [
          importChildLabel(strings, state, candidate),
          ?importBookFilesNote(strings, state, candidate),
        ],
      },
      [
        importQualityLabel(strings, candidate),
        if (candidate.languages.isNotEmpty)
          importLanguagesLabel(strings, candidate),
      ].join(' · '),
      if (candidate.rejections.isNotEmpty) ...[
        strings.manualImportRejected,
        ...candidate.rejections,
      ],
      if (file.earlierRejections.isNotEmpty) ...[
        strings.manualImportRejectedBefore,
        ...file.earlierRejections,
      ],
    ].join('\n');
  }

  final rejected = files.where((file) => file.isRejected).length;
  // The server may remove these with the rest of the download.
  final unchosen = (state.files?.length ?? files.length) - files.length;
  final removal = unchosen > 0
      ? strings.manualImportConsequenceUnchosen(unchosen)
      : strings.manualImportConsequenceRemoval;

  // What two files must not both be: a movie, an episode of a series, a track
  // or a book.
  final taken = <Object>{};
  var same = false;
  for (final file in files) {
    final match = file.candidate.matchedRef;
    final keys = switch (state.kind) {
      ImportKind.movie => [match],
      ImportKind.series => [
        for (final id in file.candidate.episodeIds) (match, id),
      ],
      ImportKind.music => [
        for (final id in file.candidate.trackIds) (match, id),
      ],
      ImportKind.book => [(match, file.candidate.bookId)],
    };
    for (final key in keys) {
      if (!taken.add(key ?? file)) same = true;
    }
  }

  final confirmed = await showConfirmDialog(
    context,
    title: strings.manualImportConfirmTitle(files.length),
    // Short, so that what will happen is in sight before any scrolling.
    target: strings.manualImportSummary(files.length, instanceName),
    // What is deleted comes first, so that it is in sight.
    consequence: [
      ...switch (state.kind) {
        ImportKind.movie => [
          strings.manualImportConsequenceMovie(instanceName),
          removal,
          strings.manualImportConsequenceVideoFolder,
          strings.manualImportConsequence(instanceName),
        ],
        ImportKind.series => [
          strings.manualImportConsequenceSeries(instanceName),
          removal,
          strings.manualImportConsequenceVideoFolder,
          strings.manualImportConsequence(instanceName),
        ],
        ImportKind.music => [
          strings.manualImportConsequenceMusic(instanceName),
          removal,
          strings.manualImportConsequenceMusicFolder,
        ],
        ImportKind.book => [
          strings.manualImportConsequenceBook(instanceName),
          removal,
          strings.manualImportConsequenceBookFolder,
        ],
      },
      if (rejected > 0) strings.manualImportConsequenceRejected(rejected),
      if (files.any((file) => file.unchecked))
        strings.manualImportConsequenceUnchecked,
      if (same)
        switch (state.kind) {
          ImportKind.movie ||
          ImportKind.series => strings.manualImportConsequenceSame,
          ImportKind.music => strings.manualImportConsequenceSameTrack,
          ImportKind.book => strings.manualImportConsequenceSameBook,
        },
      if (state.outcomeUnknown) strings.manualImportConsequenceUnknown,
    ].join('\n\n'),
    options: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final file in files)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(describe(file)),
          ),
      ],
    ),
    confirmLabel: strings.manualImportAction(files.length),
    // What is deleted does not fit every screen at every text size.
    readFirst: true,
  );
  if (!confirmed || !context.mounted) return;

  await runAction(
    context,
    action: () =>
        controller.importFiles([for (final file in files) file.candidate]),
    acceptedMessage: strings.manualImportAccepted(instanceName),
    describeFailure: (message) => strings.queueFailureOn(instanceName, message),
    onRefresh: controller.reload,
    onGone: controller.reload,
  );
}
