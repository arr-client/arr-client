import '../../models/discovery_title.dart';
import '../../models/issue.dart';
import '../../models/issue_status.dart';
import '../../models/issue_type.dart';
import '../../models/media_request.dart';
import '../../models/quota.dart';
import '../../models/request_board.dart';
import '../../models/request_send.dart';
import '../../models/request_status.dart';
import '../../models/result_page.dart';
import '../../models/session_user.dart';
import '../capability.dart';
import '../module_route.dart';
import '../service_result.dart';

abstract interface class RequestProvider implements Capability {
  ServiceResult<SessionUser> session();

  ServiceResult<Quota> quota();

  ServiceResult<MediaRequest> request(
    DiscoveryTitle title, {
    required bool is4k,
    List<int> seasons = const [],
  });

  Stream<RequestSend> get sends;

  ServiceResult<ResultPage<MediaRequest>> list({
    int page = 1,
    bool pendingOnly = false,
    bool ownOnly = false,
    bool failedOnly = false,
  });

  ServiceResult<RequestStatus> approve(int requestId);

  ServiceResult<RequestStatus> decline(int requestId);

  ServiceResult<RequestStatus> retry(int requestId);

  ServiceResult<void> delete(int requestId);

  ServiceResult<ResultPage<Issue>> issues({int page = 1});

  ServiceResult<Issue> issueDetail(int issueId);

  ServiceResult<Issue> reportIssue(
    DiscoveryTitle title,
    IssueType type,
    String message, {
    int? season,
    int? episode,
  });

  ServiceResult<void> comment(int issueId, String message);

  ServiceResult<void> setIssueStatus(int issueId, IssueStatus status);

  ModuleRoute requestRoute(DiscoveryTitle title, {required bool is4k});

  ModuleRoute requestsRoute({
    RequestStateFilter? state,
    RequestScope? scope,
    int? counted,
  });

  ModuleRoute issuesRoute({bool openOnly = false});
}
