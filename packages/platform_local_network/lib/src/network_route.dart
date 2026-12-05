import 'dart:typed_data';

final class NetworkRoute {
  const NetworkRoute(this.address, this.prefixLength, {this.excluded = false});

  final Uint8List address;

  final int prefixLength;

  final bool excluded;
}
