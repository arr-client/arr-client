final class AppLock {
  const AppLock({this.enabled = false, this.delaySeconds = 0});

  final bool enabled;

  final int delaySeconds;

  @override
  bool operator ==(Object other) =>
      other is AppLock &&
      other.enabled == enabled &&
      other.delaySeconds == delaySeconds;

  @override
  int get hashCode => Object.hash(enabled, delaySeconds);
}
