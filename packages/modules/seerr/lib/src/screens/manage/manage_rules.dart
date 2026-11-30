/// What the signed-in user is offered to change. The servers check the same
/// again with each change (contracts/upstream-apis.md).
library;

import 'package:core/core.dart';

/// Whether [user] is offered to approve or decline [request].
bool mayDecide(MediaRequest request, SessionUser user) =>
    user.permissions.contains(ServicePermission.manageRequests) &&
    request.status == RequestStatus.pending;

/// Whether [user] is offered to have [request], which failed, tried again.
bool mayRetry(MediaRequest request, SessionUser user) =>
    user.permissions.contains(ServicePermission.manageRequests) &&
    request.status == RequestStatus.failed;

/// Whether [user] may report a problem with a title.
bool mayReport(SessionUser user) =>
    user.permissions.contains(ServicePermission.reportIssues);

/// Whether [user] may see issues at all. Without it nothing about them is
/// read.
bool maySeeIssues(SessionUser user) =>
    user.permissions.contains(ServicePermission.viewIssues);

/// Whether [user] is offered to comment on [issue], and to resolve or reopen
/// it: who manages issues any, who may report them their own.
bool mayChangeIssue(Issue issue, SessionUser user) =>
    user.permissions.contains(ServicePermission.manageIssues) ||
    mayReport(user) && issue.createdBy.id == user.id;
