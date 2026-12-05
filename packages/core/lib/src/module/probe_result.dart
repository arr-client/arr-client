import '../models/session_info.dart';

final class ProbeResult {
  const ProbeResult({
    required this.product,
    required this.version,
    this.session,
    this.newerThanTested = false,
  });

  final String product;

  final String version;

  final bool newerThanTested;

  final SessionInfo? session;
}
