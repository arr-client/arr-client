bool versionAtLeast(String? version, int major) {
  final found = int.tryParse(version?.split('.').first ?? '');
  return found != null && found >= major;
}
