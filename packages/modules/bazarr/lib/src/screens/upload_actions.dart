library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../l10n/generated/bazarr_localizations.dart';
import '../models/upload_rules.dart';
import 'bazarr_source.dart';
import 'labels.dart';
import 'read_controllers.dart';
import 'requests.dart';
import 'title_actions.dart';

typedef _Choice = ({UploadLanguage language, bool forced, bool hi});

Future<void> uploadSubtitle(
  BuildContext context,
  WidgetRef ref,
  MediaKey target,
  String name,
  String video,
) async {
  final files = target.source.files;
  if (files == null) return;
  final strings = BazarrLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  final requests = ref.read(requestsProvider.notifier);
  final confirming = (target.source.instanceId, target.media, 'upload');
  if (!requests.beginConfirm(confirming)) return;
  try {
    final picked = await files.choose(
      extensions: uploadExtensions,
      mimeTypes: uploadMimeTypes,
      maxBytes: uploadMaxBytes,
    );
    if (picked == null) return;
    final file = serverText(picked.name) ?? strings.untitled;
    final bytes = switch (picked) {
      FileTooLarge() => null,
      ChosenFile(:final bytes) => bytes,
    };
    if (bytes == null) {
      say(strings.uploadTooLarge(file, '${uploadMaxBytes ~/ (1024 * 1024)}'));
      return;
    }
    if (!isUploadName(picked.name)) {
      say(strings.uploadWrongType(file, uploadExtensions.join(' ')));
      return;
    }
    if (bytes.isEmpty) {
      say(strings.uploadEmpty(file));
      return;
    }
    if (!context.mounted) {
      say(strings.serviceChanged(name));
      return;
    }
    final choice = await showDialog<_Choice>(
      context: context,
      builder: (context) => _ChoiceDialog(source: target.source, file: file),
    );
    if (choice == null) return;
    if (!context.mounted) {
      say(strings.serviceChanged(name));
      return;
    }

    final language = SubtitleLanguage(
      code: choice.language.code,
      forced: choice.forced,
      hi: choice.hi,
    );
    final label = languageLabel(
      strings,
      SubtitleLanguage(
        code: choice.language.name,
        forced: choice.forced,
        hi: choice.hi,
      ),
    );
    final listed = switch (ref.read(titleProvider(target))) {
      ViewData(:final value, staleness: null) => value.files.any(
        (existing) => sameSubtitleLanguage(existing.language, language),
      ),
      _ => null,
    };
    final consequence = [
      strings.uploadConfirmBody(
        file,
        '${(bytes.length / 1024).ceil()}',
        name,
        video,
        label,
      ),
      switch (listed) {
        true => strings.uploadConfirmReplace(video, label),
        null => strings.uploadConfirmReplaceUnknown(video, label),
        false => strings.uploadConfirmNew(video, label),
      },
      strings.uploadConfirmContent,
    ].join('\n\n');
    final confirmed = await showConfirmDialog(
      context,
      title: strings.uploadConfirmTitle,
      target: strings.uploadConfirmTarget(file, label, video),
      consequence: consequence,
      confirmLabel: listed == false
          ? strings.uploadConfirmButton
          : strings.uploadReplaceButton,
      destructive: false,
    );
    if (!confirmed) return;
    if (!context.mounted) {
      say(strings.serviceChanged(name));
      return;
    }
    await sendRequest(
      context,
      ref,
      target,
      name,
      () => target.source.provider.upload(
        target.media,
        SubtitleUpload(filename: picked.name, bytes: bytes, language: language),
      ),
      queued: true,
      acceptedMessage: strings.uploadSent(name),
    );
  } finally {
    requests.endConfirm(confirming);
  }
}

class _ChoiceDialog extends StatefulWidget {
  const _ChoiceDialog({required this.source, required this.file});

  final BazarrSource source;

  final String file;

  @override
  State<_ChoiceDialog> createState() => _ChoiceDialogState();
}

class _ChoiceDialogState extends State<_ChoiceDialog> {
  List<UploadLanguage>? _languages;
  ServiceFailure? _failure;
  UploadLanguage? _language;
  var _forced = false;
  var _hi = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    setState(() {
      _languages = null;
      _failure = null;
    });
    final answer = await widget.source.enabledLanguages();
    if (!mounted) return;
    setState(() {
      switch (answer) {
        case Ok(:final value):
          _languages = value;
        case Err(:final error):
          _failure = error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = BazarrLocalizations.of(context);
    final theme = Theme.of(context);
    final languages = _languages;
    final failure = _failure;
    final chosen = _language;
    final Widget body;
    if (failure != null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              '${strings.uploadLanguagesFailed}\n'
              '${failureMessage(context, failure)}',
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => unawaited(_read()),
            icon: const Icon(Icons.refresh),
            label: Text(strings.refresh),
          ),
        ],
      );
    } else if (languages == null) {
      body = LinearProgressIndicator(semanticsLabel: strings.uploadReading);
    } else if (languages.isEmpty) {
      body = Text(strings.uploadLanguagesNone);
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              strings.uploadLanguageHeading,
              style: theme.textTheme.titleSmall,
            ),
          ),
          RadioGroup<UploadLanguage>(
            groupValue: chosen,
            onChanged: (value) => setState(() => _language = value),
            child: Column(
              children: [
                for (final language in languages)
                  RadioListTile<UploadLanguage>(
                    contentPadding: EdgeInsets.zero,
                    value: language,
                    title: Text(
                      serverText(language.name) ?? strings.unknownLanguage,
                    ),
                    subtitle: Text(language.code),
                  ),
              ],
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _forced,
            onChanged: (value) => setState(() => _forced = value ?? false),
            title: Text(strings.uploadForced),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _hi,
            onChanged: (value) => setState(() => _hi = value ?? false),
            title: Text(strings.uploadHearingImpaired),
          ),
        ],
      );
    }
    return AlertDialog(
      scrollable: true,
      title: Text(strings.uploadChooseTitle),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(strings.uploadFileLine(widget.file)),
          const SizedBox(height: 16),
          body,
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(UiLocalizations.of(context).cancel),
        ),
        FilledButton(
          onPressed: chosen == null
              ? null
              : () => Navigator.pop<_Choice>(context, (
                  language: chosen,
                  forced: _forced,
                  hi: _hi,
                )),
          child: Text(strings.uploadContinue),
        ),
      ],
    );
  }
}
