import 'package:material_ui/material_ui.dart';

import 'item_state_colors.dart';

typedef ServiceStatusColor = StateTone;

@immutable
class ServiceStatusColors extends ThemeExtension<ServiceStatusColors> {
  const ServiceStatusColors(this.items);

  static const light = ServiceStatusColors(ItemStateColors.light);

  static const dark = ServiceStatusColors(ItemStateColors.dark);

  final ItemStateColors items;

  StateTone get connected => items.downloaded;

  StateTone get warning => items.needsAttention;

  StateTone get problem => items.missing;

  StateTone get unauthorised => items.missing;

  StateTone get neutral => items.unmonitored;

  static ServiceStatusColors of(BuildContext context) =>
      ServiceStatusColors(ItemStateColors.ofContext(context));

  @override
  ServiceStatusColors copyWith() => this;

  @override
  ServiceStatusColors lerp(ServiceStatusColors? other, double t) =>
      other == null ? this : ServiceStatusColors(items.lerp(other.items, t));
}
