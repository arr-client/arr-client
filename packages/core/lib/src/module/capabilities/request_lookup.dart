import 'package:flutter/widgets.dart';

import '../../models/discovery_ref.dart';
import '../../models/title_requests.dart';
import '../service_result.dart';
import 'request_provider.dart';

abstract interface class RequestLookup implements RequestProvider {
  static const readTimeout = Duration(seconds: 8);

  ServiceResult<TitleRequests> requestsOf(DiscoveryRef ref);

  Widget requestLines(TitleRequests found, {String? service});
}
