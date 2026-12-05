import '../instances/auth_kind.dart';
import '../instances/credential.dart';
import '../network/service_http_client.dart';
import '../network/service_response.dart';
import 'service_result.dart';

abstract interface class SessionHandler {
  ServiceResult<String> login({
    required AuthKind authKind,
    required Credential credential,
    required ServiceHttpClient http,
  });

  bool isSessionExpired(ServiceResponse response);
}
