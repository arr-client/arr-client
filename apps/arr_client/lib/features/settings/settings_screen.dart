library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

import '../../app/navigation/locations.dart';
import '../../src/l10n/generated/app_localizations.dart';
import 'artwork/third_party_artwork_tile.dart';
import 'display/display_settings.dart';
import 'lock/app_lock_tiles.dart';
import 'settings_heading.dart';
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
              SettingsHeading(strings.settingsGroupLook, padding: padding),
              ThemeSettings(padding: padding),
              DisplaySettings(padding: padding),
              ThirdPartyArtworkTile(contentPadding: padding),
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.visibility_off_outlined),
                title: Text(strings.suggestionsSettingsTitle),
                subtitle: Text(strings.suggestionsSettingsSummary),
                onTap: () => context.go(suggestionsSettingsLocation),
              ),
              SettingsHeading(strings.settingsGroupTells, padding: padding),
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
              SettingsHeading(strings.settingsGroupPrivacy, padding: padding),
              AppLockTile(contentPadding: padding),
              AppLockDelayTile(contentPadding: padding),
              SettingsHeading(strings.settingsGroupData, padding: padding),
              ClearCacheTile(contentPadding: padding),
              ListTile(
                contentPadding: padding,
                leading: const Icon(Icons.people_outline),
                title: Text(strings.followedSettingsTitle),
                subtitle: Text(strings.followedSettingsSummary),
                onTap: () => context.go(followedPeopleLocation),
              ),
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
              SettingsHeading(strings.settingsGroupApp, padding: padding),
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
