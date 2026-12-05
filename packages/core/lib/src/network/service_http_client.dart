import '../module/result.dart';
import 'http_error.dart';
import 'service_request.dart';
import 'service_response.dart';

abstract interface class ServiceHttpClient {
  Future<Result<ServiceResponse, HttpError>> send(ServiceRequest request);
}
