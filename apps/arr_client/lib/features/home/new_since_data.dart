library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../calendar/service_answer.dart';
import '../calendar/today.dart';
import 'rails_data.dart';

const newSinceMinGap = Duration(hours: 3);

const newSinceMaxDays = 30;

const newSinceDwell = Duration(seconds: 10);

const newSinceEveningHour = 17;

const newSinceHeadingLines = 24;

DateTime? newSinceStart(DateTime? marker, DateTime now) {
  if (marker == null) return null;
  if (now.difference(marker) < newSinceMinGap) return null;
  final oldest = now.subtract(const Duration(days: newSinceMaxDays));
  return marker.isBefore(oldest) ? oldest : marker;
}

bool newSinceMayMove(DateTime? marker, DateTime now) =>
    marker == null ||
    marker.isAfter(now) ||
    now.difference(marker) >= newSinceMinGap;

DateTime? completeReadAt(ServiceAnswers<ImportedItem>? answers) {
  if (answers == null || answers.isEmpty) return null;
  DateTime? oldest;
  for (final answer in answers) {
    final at = answer.fetchedAt;
    if (answer.loading ||
        answer.failure != null ||
        answer.value == null ||
        at == null) {
      return null;
    }
    if (oldest == null || at.isBefore(oldest)) oldest = at;
  }
  return oldest;
}

bool arrivedMayBeMore(ServiceAnswers<ImportedItem> answers) {
  for (final answer in answers) {
    if (answer.value case final RecentImports imports when imports.partial) {
      return true;
    }
  }
  return false;
}

enum SinceWord {
  morning,
  afternoon,
  evening,
  yesterday,
  yesterdayEvening,
  weekday,
  date,
}

SinceWord sinceWordOf(DateTime since, DateTime now, {required bool relative}) {
  final then = since.toLocal();
  final thenDay = dayOf(then);
  final today = dayOf(now);
  if (thenDay == today) {
    if (then.hour < 12) return SinceWord.morning;
    if (then.hour < newSinceEveningHour) return SinceWord.afternoon;
    return SinceWord.evening;
  }
  if (relative && thenDay == addDays(today, -1)) {
    return then.hour >= newSinceEveningHour
        ? SinceWord.yesterdayEvening
        : SinceWord.yesterday;
  }
  if (!thenDay.isBefore(addDays(today, -6))) return SinceWord.weekday;
  return SinceWord.date;
}

List<ImportGroup> newSinceGroups(
  ServiceAnswers<ImportedItem> answers,
  DateTime? marker,
  DateTime now,
) {
  final start = newSinceStart(marker, now);
  return start == null ? const [] : arrivedSinceGroups(answers, start);
}

Object _keyOf(ImportGroup group) =>
    group.target ?? (group.latest.instanceId, group.latest.value.title);

List<ImportGroup> withoutArrived(
  List<ImportGroup> groups,
  List<ImportGroup> arrived,
) {
  if (arrived.isEmpty) return groups;
  final taken = {for (final group in arrived) _keyOf(group)};
  return [
    for (final group in groups)
      if (!taken.contains(_keyOf(group))) group,
  ];
}

@immutable
final class NewSinceState {
  const NewSinceState({this.read = false, this.baseline});

  final bool read;

  final DateTime? baseline;

  @override
  bool operator ==(Object other) =>
      other is NewSinceState &&
      other.read == read &&
      other.baseline == baseline;

  @override
  int get hashCode => Object.hash(read, baseline);
}

final newSinceProvider = NotifierProvider<NewSinceNotifier, NewSinceState>(
  NewSinceNotifier.new,
);

class NewSinceNotifier extends Notifier<NewSinceState> {
  String? _profile;
  DateTime? _stored;
  var _saving = false;

  @override
  NewSinceState build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    _stored = null;
    _saving = false;
    if (profile != null) unawaited(_load(profile));
    return const NewSinceState();
  }

  Future<void> _load(String profile) async {
    final services = ref.read(appServicesProvider);
    try {
      final at = await services.preferences.homeLastLook(profile);
      if (!ref.mounted || _profile != profile) return;
      _stored = at;
      state = NewSinceState(read: true, baseline: at);
    } on Object catch (error) {
      services.log.log(
        LogLevel.warning,
        'The last look at Home was not read (${error.runtimeType})',
      );
    }
  }

  void returned() {
    if (!state.read || state.baseline == _stored) return;
    state = NewSinceState(read: true, baseline: _stored);
  }

  Future<void> settle(ServiceAnswers<ImportedItem>? answers) async {
    final profile = _profile;
    if (profile == null || !state.read || _saving) return;
    final readAt = completeReadAt(answers);
    if (readAt == null) return;
    final now = ref.read(clockProvider)();
    if (!newSinceMayMove(_stored, now)) return;
    final to = readAt.isAfter(now) ? now : readAt;
    final services = ref.read(appServicesProvider);
    _saving = true;
    try {
      await services.preferences.saveHomeLastLook(profile, to);
      if (!ref.mounted || _profile != profile) return;
      _stored = to;
    } on Object catch (error) {
      services.log.log(
        LogLevel.warning,
        'The last look at Home was not saved (${error.runtimeType})',
      );
    } finally {
      _saving = false;
    }
  }
}
