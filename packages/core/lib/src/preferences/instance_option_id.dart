final class InstanceOptionId {
  const InstanceOptionId(this.instanceId, this.optionId);

  final String instanceId;

  final int optionId;

  @override
  bool operator ==(Object other) =>
      other is InstanceOptionId &&
      other.instanceId == instanceId &&
      other.optionId == optionId;

  @override
  int get hashCode => Object.hash(instanceId, optionId);
}
