import '../../models/request_board.dart';
import '../service_result.dart';
import 'request_provider.dart';

abstract interface class RequestOverview implements RequestProvider {
  ServiceResult<RequestBoard> board();
}
