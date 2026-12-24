enum NotificationEventType {
  imported,

  downloadProblem,

  healthIssue,

  pendingRequest,

  ownRequestUpdate,

  failedRequest;

  bool get isTrouble => switch (this) {
    downloadProblem || healthIssue || failedRequest => true,
    imported || pendingRequest || ownRequestUpdate => false,
  };
}
