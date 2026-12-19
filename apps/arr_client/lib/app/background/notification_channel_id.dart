enum NotificationChannelId {
  imported,
  pendingRequest,
  ownRequestUpdate,
  serviceHealth,

  summary;

  bool get quiet => this == serviceHealth;

  static const retired = ['downloadProblem', 'healthIssue', 'failedRequest'];
}
