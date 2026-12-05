import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

/// The three colours of one item state.
///
/// [onContainer] is for text and [accent] for icons and edge bars, both on
/// [container]. The pairs are fixed (not from the dynamic colour scheme) so
/// that red, purple and green always mean missing, downloading and downloaded.
/// docs/design/state-colours.md lists the values and their contrast.
@immutable
class StateTone {
  /// Creates a [StateTone].
  const StateTone({
    required this.container,
    required this.onContainer,
    required this.accent,
  });

  /// The tint behind a row or chip.
  final Color container;

  /// Text and icons on [container]: at least 4.5:1.
  final Color onContainer;

  /// The edge bar and icons: at least 4.5:1 on [container].
  final Color accent;

  /// The tone between this one and [other].
  static StateTone lerp(StateTone a, StateTone b, double t) => StateTone(
    container: Color.lerp(a.container, b.container, t)!,
    onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
    accent: Color.lerp(a.accent, b.accent, t)!,
  );
}

/// The colours of every [ItemState], as a theme extension.
///
/// Missing is red, downloading purple, downloaded green, partly downloaded
/// amber, needs attention orange, unreleased blue-grey and unmonitored grey.
/// The colour only helps: every surface also shows the state's icon and word.
@immutable
class ItemStateColors extends ThemeExtension<ItemStateColors> {
  /// Creates [ItemStateColors] from the tone of each state.
  const ItemStateColors({
    required this.missing,
    required this.downloading,
    required this.downloaded,
    required this.partial,
    required this.needsAttention,
    required this.unreleased,
    required this.unmonitored,
  });

  /// For the light theme.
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
  );

  /// For the dark theme.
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
  );

  /// Wanted and absent: red.
  final StateTone missing;

  /// In the queue: purple.
  final StateTone downloading;

  /// All wanted files present: green.
  final StateTone downloaded;

  /// Some files present: amber.
  final StateTone partial;

  /// Blocked, failed or stuck: orange.
  final StateTone needsAttention;

  /// Not yet released: blue-grey.
  final StateTone unreleased;

  /// Not monitored: grey.
  final StateTone unmonitored;

  /// The tone of [state].
  StateTone of(ItemState state) => switch (state) {
    ItemState.missing => missing,
    ItemState.downloading => downloading,
    ItemState.downloaded => downloaded,
    ItemState.partial => partial,
    ItemState.needsAttention => needsAttention,
    ItemState.unreleased => unreleased,
    ItemState.unmonitored => unmonitored,
  };

  /// The colours of the theme in [context]: the light ones without any.
  static ItemStateColors ofContext(BuildContext context) =>
      Theme.of(context).extension<ItemStateColors>() ?? light;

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
    );
  }
}
