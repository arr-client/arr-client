import 'package:flutter/widgets.dart';

import 'instance_context.dart';

typedef ModuleScreenBuilder = Widget Function(
  BuildContext context,
  InstanceContext instance,
  Map<String, String> parameters,
);

final class ModuleScreen {
  const ModuleScreen({required this.path, required this.builder});

  final String path;

  final ModuleScreenBuilder builder;
}
