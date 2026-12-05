import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../src/l10n/generated/app_localizations.dart';

Future<void> switchProfile(
  BuildContext context,
  WidgetRef ref,
  String profileId,
) async {
  final services = ref.read(appServicesProvider);
  final messenger = ScaffoldMessenger.of(context);
  final failed = AppLocalizations.of(context).switchFailed;
  try {
    await services.registry.switchTo(profileId);
  } catch (error) {
    services.log.log(
      LogLevel.warning,
      'The profile could not be switched (${error.runtimeType})',
    );
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }
}
