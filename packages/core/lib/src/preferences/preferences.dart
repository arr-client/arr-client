import 'app_lock.dart';
import 'app_theme_mode.dart';

final class Preferences {
  const Preferences({
    this.activeProfileId,
    this.themeMode = AppThemeMode.system,
    this.trueBlack = false,
    this.dynamicColor = true,
    this.loadThirdPartyArtwork = true,
    this.appLock = const AppLock(),
  });

  final String? activeProfileId;

  final AppThemeMode themeMode;

  final bool trueBlack;

  final bool dynamicColor;

  final bool loadThirdPartyArtwork;

  final AppLock appLock;

  @override
  bool operator ==(Object other) =>
      other is Preferences &&
      other.activeProfileId == activeProfileId &&
      other.themeMode == themeMode &&
      other.trueBlack == trueBlack &&
      other.dynamicColor == dynamicColor &&
      other.loadThirdPartyArtwork == loadThirdPartyArtwork &&
      other.appLock == appLock;

  @override
  int get hashCode => Object.hash(
    activeProfileId,
    themeMode,
    trueBlack,
    dynamicColor,
    loadThirdPartyArtwork,
    appLock,
  );
}
