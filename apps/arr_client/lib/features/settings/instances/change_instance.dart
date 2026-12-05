import 'package:core/core.dart';

Future<RuleViolation?> changeInstance(
  ProfileRepository profiles,
  String id, {
  String? name,
  bool? enabled,
  List<InstanceLink>? links,
}) async {
  final saved = await profiles.instance(id);
  if (saved == null) return null;
  final result = await profiles.updateInstance(
    id,
    InstanceDraft(
      name: name ?? saved.name,
      serviceType: saved.serviceType,
      url: saved.url,
      authKind: saved.authKind,
      customCa: saved.customCa,
      enabled: enabled ?? saved.enabled,
      links: links ?? saved.links,
    ),
  );
  return switch (result) {
    Ok() => null,
    Err(:final error) => error,
  };
}
