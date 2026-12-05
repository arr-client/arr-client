import '../module/service_failure.dart';
import 'service_response.dart';

final class HttpError {
  const HttpError(this.failure, {this.response});

  final ServiceFailure failure;

  final ServiceResponse? response;
}
