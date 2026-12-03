/// Importing a chosen file: its passphrase if it has one, the preview, and the
/// confirmation (spec story 13, scenario 2).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import '../../onboarding/certificate/certificate_widgets.dart';
import 'backup_page.dart';
import 'backup_text.dart';
import 'import_preview_view.dart';
import 'passphrase_field.dart';
import 'trust_change.dart';
import 'trust_warnings.dart';

/// Where the import of one file stands.
sealed class _Stage {
  const _Stage();
}

/// Reading, which for an encrypted file takes a while.
final class _Reading extends _Stage {
  const _Reading();
}

final class _Locked extends _Stage {
  const _Locked({this.wrong = false});

  /// Whether a passphrase was tried.
  final bool wrong;
}

final class _Refused extends _Stage {
  const _Refused(this.message);

  final String message;
}

final class _Previewing extends _Stage {
  const _Previewing(this.file, this.preview, this.localProfiles, {this.notice});

  final SetupFile file;
  final ImportPreview preview;
  final Map<String, String> localProfiles;

  /// Why the user is shown the preview again.
  final String? notice;
}

/// Shows what importing [bytes] would do, and imports once confirmed. Nothing
/// changes before that.
class ImportScreen extends ConsumerStatefulWidget {
  const ImportScreen({required this.bytes, super.key});

  final Uint8List bytes;

  @override
  ConsumerState<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends ConsumerState<ImportScreen> {
  final _passphrase = TextEditingController();
  _Stage _stage = const _Reading();
  var _importing = false;

  @override
  void initState() {
    super.initState();
    // After the first frame: the strings are needed.
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_read()));
  }

  @override
  void dispose() {
    _passphrase.dispose();
    super.dispose();
  }

  void _show(_Stage stage) {
    if (mounted) setState(() => _stage = stage);
  }

  Future<void> _read({String? passphrase}) async {
    if (!mounted) return;
    final strings = AppLocalizations.of(context);
    final services = ref.read(appServicesProvider);
    _show(const _Reading());
    try {
      switch (await services.backup.read(
        widget.bytes,
        passphrase: passphrase,
      )) {
        case Err(error: BackupProblem.passphraseRequired):
          _show(const _Locked());
        case Err(error: BackupProblem.wrongPassphraseOrDamaged):
          _show(const _Locked(wrong: true));
        case Err(:final error):
          _show(_Refused(importProblemText(strings, error)));
        case Ok(:final value):
          await _preview(value);
      }
    } catch (error) {
      _failed(services.log, error);
      _show(_Refused(strings.importFailed));
    }
  }

  /// Shows what importing [file] into what is saved now would do.
  Future<void> _preview(SetupFile file, {String? notice}) async {
    if (!mounted) return;
    final strings = AppLocalizations.of(context);
    final services = ref.read(appServicesProvider);
    try {
      // Before the preview, which an import checks against what is saved.
      final local = {
        for (final profile in await services.profiles.profiles())
          profile.id: profile.name,
      };
      _show(switch (await services.backup.preview(file)) {
        Ok(:final value) => _Previewing(file, value, local, notice: notice),
        Err(:final error) => _Refused(importProblemText(strings, error)),
      });
    } catch (error) {
      _failed(services.log, error);
      _show(_Refused(strings.importFailed));
    }
  }

  // The type only: the error may quote the file.
  void _failed(DiagnosticLog log, Object error) => log.log(
    LogLevel.warning,
    'A setup could not be imported (${error.runtimeType})',
  );

  void _unlock() {
    final passphrase = _passphrase.text;
    if (passphrase.isNotEmpty) unawaited(_read(passphrase: passphrase));
  }

  Future<void> _confirm(_Previewing shown) async {
    final strings = AppLocalizations.of(context);
    final preview = shown.preview;
    final trusting = trustingInstances(preview);
    String list(Iterable<InstanceImport> instances) =>
        instances.map((one) => listedName(strings, one)).join(', ');
    final kept = trusting.where((one) => one.signIn == SignInFate.kept);
    final confirmed = await showConfirmDialog(
      context,
      title: strings.importConfirmTitle,
      target: strings.importConfirmTarget(
        preview.instances.length,
        preview.profiles.length,
      ),
      consequence: [
        if (trusting.isNotEmpty) strings.importConfirmTrust(list(trusting)),
        if (kept.isNotEmpty) strings.importConfirmKept(list(kept)),
        strings.importConfirmConsequence,
      ].join('\n\n'),
      confirmLabel: trusting.isEmpty
          ? strings.importAction
          : strings.importTrustAction,
      destructive:
          trusting.isNotEmpty ||
          preview.instances.any((one) => one.action == ImportAction.replace),
    );
    if (confirmed && mounted) await _apply(shown);
  }

  /// Imports what was previewed, and says how it ended even if the screen was
  /// left meanwhile, which the bottom bar and the rail can do.
  Future<void> _apply(_Previewing shown) async {
    final strings = AppLocalizations.of(context);
    final services = ref.read(appServicesProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    // Not removed, nor on a tab other than the one shown.
    bool inSight() =>
        mounted && route.isActive && TickerMode.valuesOf(context).enabled;
    void say(String message, {bool lasting = false}) {
      if (messenger.mounted) {
        final snackBar = SnackBar(content: Text(message));
        // Importing closes the screen, and its message is for the next one.
        if (lasting) {
          showLastingSnackBar(messenger, snackBar);
          return;
        }
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    }

    setState(() => _importing = true);
    try {
      switch (await services.backup.apply(shown.preview)) {
        case Ok():
          // This screen, whatever is above it by now.
          if (route.isActive) {
            route.isCurrent ? navigator.pop() : navigator.removeRoute(route);
          }
          say(strings.importDone, lasting: true);
        case Err(error: BackupProblem.outdatedPreview):
          if (!inSight()) say(strings.importOutdatedLeft);
          await _preview(shown.file, notice: strings.importOutdated);
        case Err(:final error):
          final message = importProblemText(strings, error);
          if (!inSight()) say(message);
          _show(_Refused(message));
      }
    } catch (error) {
      _failed(services.log, error);
      if (!inSight()) say(strings.importFailed);
      _show(
        _Previewing(
          shown.file,
          shown.preview,
          shown.localProfiles,
          notice: strings.importFailed,
        ),
      );
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return PopScope(
      // The import goes on regardless; the user is told how it ends.
      canPop: !_importing,
      child: BackupPage(
        title: strings.importTitle,
        children: switch (_stage) {
          _Reading() => [BackupProgress(strings.importReading)],
          _Locked(:final wrong) => [
            Text(strings.importLocked),
            const SizedBox(height: 16),
            PassphraseField(
              controller: _passphrase,
              label: strings.backupPassphrase,
              error: wrong ? strings.importWrongPassphrase : null,
              onSubmitted: (_) => _unlock(),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _unlock, child: Text(strings.importUnlock)),
          ],
          _Refused(:final message) => [
            Semantics(
              container: true,
              liveRegion: true,
              child: CertificateWarning(message, danger: true),
            ),
          ],
          final _Previewing shown => [
            if (shown.notice case final notice?) ...[
              Semantics(
                container: true,
                liveRegion: true,
                child: CertificateWarning(notice, danger: true),
              ),
              const SizedBox(height: 16),
            ],
            ImportPreviewView(
              file: shown.file,
              preview: shown.preview,
              localProfiles: shown.localProfiles,
            ),
            const SizedBox(height: 24),
            if (_importing)
              BackupProgress(strings.importWorking)
            else
              FilledButton(
                onPressed: () => unawaited(_confirm(shown)),
                child: Text(strings.importAction),
              ),
          ],
        },
      ),
    );
  }
}
