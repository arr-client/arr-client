library;

import 'package:core/core.dart';

bool mayDecide(MediaRequest request, SessionUser user) =>
    user.permissions.contains(ServicePermission.manageRequests) &&
    request.status == RequestStatus.pending;

bool mayRetry(MediaRequest request, SessionUser user) =>
    user.permissions.contains(ServicePermission.manageRequests) &&
    request.status == RequestStatus.failed;

bool mayReport(SessionUser user) =>
    user.permissions.contains(ServicePermission.reportIssues);

bool maySeeIssues(SessionUser user) =>
    user.permissions.contains(ServicePermission.viewIssues);

bool mayChangeIssue(Issue issue, SessionUser user) =>
    user.permissions.contains(ServicePermission.manageIssues) ||
    mayReport(user) && issue.createdBy.id == user.id;
