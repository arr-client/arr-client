import 'package:material_ui/material_ui.dart';

@immutable
class ServiceStatusColor {
  const ServiceStatusColor({
    required this.container,
    required this.onContainer,
    required this.accent,
  });

  final Color container;
  final Color onContainer;
  final Color accent;

  static ServiceStatusColor lerp(
    ServiceStatusColor a,
    ServiceStatusColor b,
    double t,
  ) => ServiceStatusColor(
    container: Color.lerp(a.container, b.container, t)!,
    onContainer: Color.lerp(a.onContainer, b.onContainer, t)!,
    accent: Color.lerp(a.accent, b.accent, t)!,
  );
}

@immutable
class ServiceStatusColors extends ThemeExtension<ServiceStatusColors> {
  const ServiceStatusColors({
    required this.connected,
    required this.warning,
    required this.problem,
    required this.unauthorised,
    required this.neutral,
  });

  final ServiceStatusColor connected;
  final ServiceStatusColor warning;
  final ServiceStatusColor problem;
  final ServiceStatusColor unauthorised;

  final ServiceStatusColor neutral;

  static const light = ServiceStatusColors(
    connected: ServiceStatusColor(
      container: Color(0xFFE3F4E5),
      onContainer: Color(0xFF0E3B12),
      accent: Color(0xFF2E7D32),
    ),
    warning: ServiceStatusColor(
      container: Color(0xFFFFF0D0),
      onContainer: Color(0xFF4A3000),
      accent: Color(0xFF9A6700),
    ),
    problem: ServiceStatusColor(
      container: Color(0xFFFCE4E1),
      onContainer: Color(0xFF5C0F08),
      accent: Color(0xFFB3261E),
    ),
    unauthorised: ServiceStatusColor(
      container: Color(0xFFFBE3EC),
      onContainer: Color(0xFF560B2B),
      accent: Color(0xFFA3224F),
    ),
    neutral: ServiceStatusColor(
      container: Color(0xFFECEFF1),
      onContainer: Color(0xFF1C2A30),
      accent: Color(0xFF546E7A),
    ),
  );

  static const dark = ServiceStatusColors(
    connected: ServiceStatusColor(
      container: Color(0xFF1B3A1F),
      onContainer: Color(0xFFC8E6C9),
      accent: Color(0xFF81C784),
    ),
    warning: ServiceStatusColor(
      container: Color(0xFF4A3A0A),
      onContainer: Color(0xFFFFE9A8),
      accent: Color(0xFFFFCA28),
    ),
    problem: ServiceStatusColor(
      container: Color(0xFF4A1A15),
      onContainer: Color(0xFFFFDAD6),
      accent: Color(0xFFFFB4AB),
    ),
    unauthorised: ServiceStatusColor(
      container: Color(0xFF4A1530),
      onContainer: Color(0xFFFFD9E6),
      accent: Color(0xFFFFB0CD),
    ),
    neutral: ServiceStatusColor(
      container: Color(0xFF263238),
      onContainer: Color(0xFFE0E6E9),
      accent: Color(0xFF90A4AE),
    ),
  );

  static ServiceStatusColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<ServiceStatusColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  ServiceStatusColors copyWith({
    ServiceStatusColor? connected,
    ServiceStatusColor? warning,
    ServiceStatusColor? problem,
    ServiceStatusColor? unauthorised,
    ServiceStatusColor? neutral,
  }) => ServiceStatusColors(
    connected: connected ?? this.connected,
    warning: warning ?? this.warning,
    problem: problem ?? this.problem,
    unauthorised: unauthorised ?? this.unauthorised,
    neutral: neutral ?? this.neutral,
  );

  @override
  ServiceStatusColors lerp(ServiceStatusColors? other, double t) =>
      other == null
      ? this
      : ServiceStatusColors(
          connected: ServiceStatusColor.lerp(connected, other.connected, t),
          warning: ServiceStatusColor.lerp(warning, other.warning, t),
          problem: ServiceStatusColor.lerp(problem, other.problem, t),
          unauthorised: ServiceStatusColor.lerp(
            unauthorised,
            other.unauthorised,
            t,
          ),
          neutral: ServiceStatusColor.lerp(neutral, other.neutral, t),
        );
}
