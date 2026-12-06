import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class StateTone {
  const StateTone({
    required this.container,
    required this.onContainer,
    required this.accent,
  });

  final Color container;

  final Color onContainer;

  final Color accent;

  static StateTone lerp(StateTone a, StateTone b, double t) => StateTone(
    container: Color.lerp(a.container, b.container, t)!,
    onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
    accent: Color.lerp(a.accent, b.accent, t)!,
  );
}

@immutable
class ItemStateColors extends ThemeExtension<ItemStateColors> {
  const ItemStateColors({
    required this.missing,
    required this.downloading,
    required this.downloaded,
    required this.partial,
    required this.needsAttention,
    required this.unreleased,
    required this.unmonitored,
    required this.onAir,
  });

  static const light = ItemStateColors(
    missing: StateTone(
      container: Color(0xFFFFDAD6),
      onContainer: Color(0xFF410002),
      accent: Color(0xFFBA1A1A),
    ),
    downloading: StateTone(
      container: Color(0xFFEADDFF),
      onContainer: Color(0xFF21005D),
      accent: Color(0xFF6750A4),
    ),
    downloaded: StateTone(
      container: Color(0xFFC8EFCB),
      onContainer: Color(0xFF00210B),
      accent: Color(0xFF1B6B2A),
    ),
    partial: StateTone(
      container: Color(0xFFFFE2A6),
      onContainer: Color(0xFF261A00),
      accent: Color(0xFF7A5900),
    ),
    needsAttention: StateTone(
      container: Color(0xFFFFDCC2),
      onContainer: Color(0xFF2E1500),
      accent: Color(0xFFA23F00),
    ),
    unreleased: StateTone(
      container: Color(0xFFD6E4F5),
      onContainer: Color(0xFF0F1D2A),
      accent: Color(0xFF456179),
    ),
    unmonitored: StateTone(
      container: Color(0xFFE3E3E3),
      onContainer: Color(0xFF1B1B1B),
      accent: Color(0xFF5F6368),
    ),
    onAir: StateTone(
      container: Color(0xFFFFF0A0),
      onContainer: Color(0xFF221B00),
      accent: Color(0xFF6B5500),
    ),
  );

  static const dark = ItemStateColors(
    missing: StateTone(
      container: Color(0xFF5C1A17),
      onContainer: Color(0xFFFFDAD6),
      accent: Color(0xFFFFB4AB),
    ),
    downloading: StateTone(
      container: Color(0xFF3F2A6B),
      onContainer: Color(0xFFEADDFF),
      accent: Color(0xFFCFBCFF),
    ),
    downloaded: StateTone(
      container: Color(0xFF0F3D1A),
      onContainer: Color(0xFFB7F2B8),
      accent: Color(0xFF7FD98A),
    ),
    partial: StateTone(
      container: Color(0xFF4A3500),
      onContainer: Color(0xFFFFDF9E),
      accent: Color(0xFFF2BE4C),
    ),
    needsAttention: StateTone(
      container: Color(0xFF5A2A00),
      onContainer: Color(0xFFFFDCC2),
      accent: Color(0xFFFFB77C),
    ),
    unreleased: StateTone(
      container: Color(0xFF2A3744),
      onContainer: Color(0xFFD3E4F8),
      accent: Color(0xFF9FBAD6),
    ),
    unmonitored: StateTone(
      container: Color(0xFF3A3A3A),
      onContainer: Color(0xFFE3E3E3),
      accent: Color(0xFFA8ABAF),
    ),
    onAir: StateTone(
      container: Color(0xFF4A4000),
      onContainer: Color(0xFFFFF0A0),
      accent: Color(0xFFFFD23F),
    ),
  );

  final StateTone missing;

  final StateTone downloading;

  final StateTone downloaded;

  final StateTone partial;

  final StateTone needsAttention;

  final StateTone unreleased;

  final StateTone unmonitored;

  final StateTone onAir;

  StateTone of(ItemState state) => switch (state) {
    ItemState.missing => missing,
    ItemState.downloading => downloading,
    ItemState.downloaded => downloaded,
    ItemState.partial => partial,
    ItemState.needsAttention => needsAttention,
    ItemState.unreleased => unreleased,
    ItemState.unmonitored => unmonitored,
  };

  static ItemStateColors ofContext(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<ItemStateColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  ItemStateColors copyWith() => this;

  @override
  ItemStateColors lerp(ItemStateColors? other, double t) {
    if (other == null) return this;
    return ItemStateColors(
      missing: StateTone.lerp(missing, other.missing, t),
      downloading: StateTone.lerp(downloading, other.downloading, t),
      downloaded: StateTone.lerp(downloaded, other.downloaded, t),
      partial: StateTone.lerp(partial, other.partial, t),
      needsAttention: StateTone.lerp(needsAttention, other.needsAttention, t),
      unreleased: StateTone.lerp(unreleased, other.unreleased, t),
      unmonitored: StateTone.lerp(unmonitored, other.unmonitored, t),
      onAir: StateTone.lerp(onAir, other.onAir, t),
    );
  }
}
