abstract interface class WatchRegionScope {
  Future<String?> read();

  Future<void> save(String region);
}

final _regionCode = RegExp(r'^[A-Z]{2}$');

bool isRegionCode(String? value) =>
    value != null && _regionCode.hasMatch(value);
