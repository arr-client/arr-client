/// Export and import of the app's setup (spec story 13; FR-062).
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';
import 'export_screen.dart';
import 'import_screen.dart';

/// Where the user starts an export, or picks a file to import.
class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  var _choosing = false;

  void _export() => unawaited(
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (context) => const ExportScreen())),
  );

  Future<void> _import() async {
    final strings = AppLocalizations.of(context);
    final log = ref.read(appServicesProvider).log;
    final documents = ref.read(appServicesProvider).documents;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _choosing = true);
    try {
      final bytes = await documents.open();
      if (bytes == null || !mounted) return;
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (context) => ImportScreen(bytes: bytes),
          ),
        ),
      );
    } catch (error) {
      // The type only: the error may name the user's file.
      log.log(
        LogLevel.warning,
        'A setup file could not be read (${error.runtimeType})',
      );
      if (messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(strings.importFileUnreadable)),
        );
      }
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.backupTitle)),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final padding = EdgeInsets.symmetric(
            horizontal: screenMargin(constraints.maxWidth),
          );
          return ListView(
            children: [
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.file_upload_outlined),
                title: Text(strings.exportTitle),
                subtitle: Text(strings.exportSummary),
                onTap: _export,
              ),
              ListTile(
                contentPadding: padding,
                enabled: !_choosing,
                leading: const Icon(Icons.file_download_outlined),
                title: Text(strings.importTitle),
                subtitle: Text(strings.importSummary),
                onTap: () => unawaited(_import()),
              ),
            ],
          );
        },
      ),
    );
  }
}
