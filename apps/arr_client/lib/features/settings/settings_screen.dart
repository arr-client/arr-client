library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'artwork/third_party_artwork_tile.dart';
import 'display/display_settings.dart';
import 'lock/app_lock_tiles.dart';
import 'storage/clear_cache_tile.dart';
import 'theme/theme_settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.moreSettings)),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final padding = EdgeInsets.symmetric(
            horizontal: contentMargin(constraints.maxWidth),
          );
          return ListView(
            children: [
              ThemeSettings(padding: padding),
              const Divider(),
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.notifications_outlined),
                title: Text(strings.notificationSettings),
                subtitle: Text(strings.notificationSettingsSummary),
                onTap: () => context.go(notificationSettingsLocation),
              ),
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.monitor_heart_outlined),
                title: Text(strings.serviceHealthTitle),
                subtitle: Text(strings.serviceHealthSummary),
                onTap: () => context.go(serviceHealthLocation),
              ),
              ThirdPartyArtworkTile(contentPadding: padding),
              ClearCacheTile(contentPadding: padding),
              const Divider(),
              DisplaySettings(padding: padding),
              const Divider(),
              AppLockTile(contentPadding: padding),
              AppLockDelayTile(contentPadding: padding),
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.import_export),
                title: Text(strings.backupTitle),
                subtitle: Text(strings.backupSummary),
                onTap: () => context.go(backupLocation),
              ),
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.article_outlined),
                title: Text(strings.diagnosticLog),
                subtitle: Text(strings.diagnosticLogSummary),
                onTap: () => context.go(diagnosticLogLocation),
              ),
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.info_outline),
                title: Text(strings.aboutTitle),
                onTap: () => context.go(aboutLocation),
              ),
            ],
          );
        },
      ),
    );
  }
}
