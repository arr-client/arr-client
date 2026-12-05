import 'service_result.dart';

abstract interface class SessionAuthenticator {
  ServiceResult<void> login();
}
