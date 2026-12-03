/// Exporting the setup (spec story 13, scenario 1).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../onboarding/certificate/certificate_widgets.dart';
import 'backup_page.dart';
import 'backup_text.dart';
import 'passphrase_field.dart';

/// The name offered for an export made on [date].
String setupFileName(DateTime date) {
  String two(int value) => '$value'.padLeft(2, '0');
  return 'arr-client-${date.year}-${two(date.month)}-${two(date.day)}'
      '.arrclient.json';
}

/// Asks whether to include sign-in details, and saves the file where the user
/// chooses.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  final _passphrase = TextEditingController();
  final _repeated = TextEditingController();
  var _withCredentials = false;
  var _working = false;
  String? _passphraseError;
  String? _repeatedError;
  String? _problem;

  @override
  void dispose() {
    _passphrase.dispose();
    _repeated.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final strings = AppLocalizations.of(context);
    String? passphrase;
    if (_withCredentials) {
      passphrase = _passphrase.text;
      // Counted in code points, as the format does.
      final short = passphrase.runes.length < 10;
      final differs = _repeated.text != passphrase;
      setState(() {
        _passphraseError = short ? strings.backupPassphraseShort : null;
        _repeatedError = !short && differs
            ? strings.exportPassphraseDiffers
            : null;
      });
      if (short || differs) return;
    }
    setState(() {
      _working = true;
      _problem = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final problem = await _write(strings, passphrase);
    if (!mounted) {
      if (problem != null && messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(problem)));
      }
      return;
    }
    setState(() {
      _working = false;
      _problem = problem;
    });
  }

  /// What went wrong, if anything did. Leaves the screen once the file is
  /// saved.
  Future<String?> _write(AppLocalizations strings, String? passphrase) async {
    final services = ref.read(appServicesProvider);
    final documents = ref.read(appServicesProvider).documents;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      switch (await services.backup.export(passphrase: passphrase)) {
        case Err(:final error):
          return exportProblemText(strings, error);
        case Ok(:final value):
          // Not over another screen, if the user has left this one.
          if (!mounted) return null;
          final saved = await documents.save(
            setupFileName(DateTime.now()),
            value,
          );
          if (saved && messenger.mounted) {
            if (mounted) navigator.pop();
            showLastingSnackBar(
              messenger,
              SnackBar(content: Text(strings.exportDone)),
            );
          }
          return null;
      }
    } catch (error) {
      // The type only: the error may name the user's file.
      services.log.log(
        LogLevel.warning,
        'The setup could not be exported (${error.runtimeType})',
      );
      return strings.exportFailed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return BackupPage(
      title: strings.exportTitle,
      children: [
        Text(strings.exportExplanation),
        const SizedBox(height: 16),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.exportCredentials),
          subtitle: Text(strings.exportCredentialsSummary),
          value: _withCredentials,
          onChanged: _working
              ? null
              : (value) => setState(() {
                  _withCredentials = value;
                  _problem = null;
                }),
        ),
        const SizedBox(height: 16),
        if (_withCredentials) ...[
          PassphraseField(
            key: const ValueKey('passphrase'),
            controller: _passphrase,
            label: strings.backupPassphrase,
            helper: strings.exportPassphraseHelper,
            error: _passphraseError,
            enabled: !_working,
          ),
          const SizedBox(height: 16),
          PassphraseField(
            key: const ValueKey('repeatedPassphrase'),
            controller: _repeated,
            label: strings.exportRepeatPassphrase,
            error: _repeatedError,
            enabled: !_working,
          ),
        ] else
          CertificateWarning(strings.exportPlainNotice),
        const SizedBox(height: 16),
        if (_problem case final problem?) ...[
          Semantics(
            container: true,
            liveRegion: true,
            child: CertificateWarning(problem, danger: true),
          ),
          const SizedBox(height: 16),
        ],
        if (_working)
          BackupProgress(strings.exportWorking)
        else
          FilledButton(
            onPressed: () => unawaited(_export()),
            child: Text(strings.exportAction),
          ),
      ],
    );
  }
}
