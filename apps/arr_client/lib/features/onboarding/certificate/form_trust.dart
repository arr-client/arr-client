library;

import 'package:core/core.dart';

final class FormTrust {
  FormTrust(Instance? instance) : customCa = instance?.customCa {
    if (instance case Instance(:final certPin?, :final url)) {
      _pins[url.origin] = certPin;
    }
  }

  String? customCa;

  final _pins = <String, String>{};

  final _replaced = <String, String>{};

  final _proven = <String, String>{};

  String? pinFor(Uri url) => url.isScheme('https') ? _pins[url.origin] : null;

  String? pinShown(Uri? url) =>
      url == null ? _pins.values.firstOrNull : _pins[url.origin];

  String? unprovenPin(Uri url) {
    if (!url.isScheme('https')) return null;
    final ca = customCa;
    if (ca != null && _proven[url.origin] == ca) return null;
    return _replaced[url.origin];
  }

  void accept(Uri url, String pin) {
    _pins[url.origin] = pin;
    _replaced.remove(url.origin);
  }

  void useAuthority(Uri? url, String pem) {
    for (final origin in url == null ? [..._pins.keys] : [url.origin]) {
      if (_pins.remove(origin) case final pin?) _replaced[origin] = pin;
    }
    customCa = pem;
  }

  void removeAuthority() {
    customCa = null;
    for (final MapEntry(:key, :value) in _replaced.entries) {
      _pins.putIfAbsent(key, () => value);
    }
    _replaced.clear();
  }

  void forgetPin(Uri? url) {
    if (url == null) {
      _pins.clear();
      _replaced.clear();
    } else {
      _pins.remove(url.origin);
      _replaced.remove(url.origin);
    }
  }

  void testPassed(Uri url, {String? certPin, String? authority}) {
    if (url.isScheme('https') && certPin == null && authority != null) {
      _proven[url.origin] = authority;
    }
  }

  bool gaveUpSavedPin(Instance? instance) => switch (instance) {
    Instance(certPin: _?, :final url) => !_pins.containsKey(url.origin),
    _ => false,
  };
}
