/// The app's notification channels, one for each kind of event, so that the
/// system's settings can silence one. Names are the channels' ids, which the
/// system keeps.
enum NotificationChannelId {
  imported,
  downloadProblem,
  healthIssue,
  pendingRequest,
  ownRequestUpdate,

  /// Many events of one service at once.
  summary,
}
