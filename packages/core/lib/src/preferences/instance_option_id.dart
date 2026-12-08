final class InstanceOptionId {
  const InstanceOptionId(this.instanceId, this.optionId);

  final String instanceId;

  final int optionId;

  String get facetValue => '$optionId@$instanceId';

  static InstanceOptionId? ofFacetValue(String value) {
    final at = value.indexOf('@');
    if (at < 0) return null;
    final optionId = int.tryParse(value.substring(0, at));
    final instanceId = value.substring(at + 1);
    if (optionId == null || instanceId.isEmpty) return null;
    return InstanceOptionId(instanceId, optionId);
  }

  @override
  bool operator ==(Object other) =>
      other is InstanceOptionId &&
      other.instanceId == instanceId &&
      other.optionId == optionId;

  @override
  int get hashCode => Object.hash(instanceId, optionId);
}
