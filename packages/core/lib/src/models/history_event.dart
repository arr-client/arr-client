import 'history_event_type.dart';
import 'item_ref.dart';
import 'queue_episode.dart';

/// An entry of the history.
final class HistoryEvent {
  /// Creates a [HistoryEvent].
  const HistoryEvent({
    required this.id,
    required this.eventType,
    required this.date,
    required this.sourceTitle,
    this.itemRef,
    this.downloadId,
    this.episode,
    this.details = const {},
  });

  /// The server's id of the event.
  final int id;

  /// What happened.
  final HistoryEventType eventType;

  /// When, from the server.
  final DateTime date;

  /// The item concerned.
  final ItemRef? itemRef;

  /// The download concerned.
  final String? downloadId;

  /// The episode concerned, where the service embeds it and was asked to; null
  /// for anything but a series' episode.
  final QueueEpisode? episode;

  /// The release's title.
  final String sourceTitle;

  /// Further values the server gives.
  final Map<String, String> details;
}
