library;

import '../network/service_http_client.dart';
import 'result.dart';
import 'service_failure.dart';

final class QuickConnectCode {
  const QuickConnectCode({required this.code, required this.secret});

  final String code;

  final String secret;
}

sealed class QuickConnectFailure {
  const QuickConnectFailure();
}

final class QuickConnectUnsupported extends QuickConnectFailure {
  const QuickConnectUnsupported();
}

final class QuickConnectNotJellyfin extends QuickConnectFailure {
  const QuickConnectNotJellyfin();
}

final class QuickConnectUnavailable extends QuickConnectFailure {
  const QuickConnectUnavailable();
}

final class QuickConnectExpired extends QuickConnectFailure {
  const QuickConnectExpired();
}

final class QuickConnectDenied extends QuickConnectFailure {
  const QuickConnectDenied();
}

final class QuickConnectRefused extends QuickConnectFailure {
  const QuickConnectRefused();
}

final class QuickConnectTimedOut extends QuickConnectFailure {
  const QuickConnectTimedOut();
}

final class QuickConnectNetwork extends QuickConnectFailure {
  const QuickConnectNetwork(this.failure);

  final ServiceFailure failure;
}

final class QuickConnectMalformed extends QuickConnectFailure {
  const QuickConnectMalformed();
}

abstract interface class QuickConnectHandler {
  Future<Result<QuickConnectCode, QuickConnectFailure>> start(
    ServiceHttpClient http,
  );

  Future<Result<bool, QuickConnectFailure>> isApproved(
    ServiceHttpClient http,
    QuickConnectCode code,
  );

  Future<Result<String, QuickConnectFailure>> complete(
    ServiceHttpClient http,
    QuickConnectCode code,
  );
}
