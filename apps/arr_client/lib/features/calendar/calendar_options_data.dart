import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

final calendarOptionsProvider =
    NotifierProvider<CalendarOptionsNotifier, CalendarOptions>(
      CalendarOptionsNotifier.new,
    );

class CalendarOptionsNotifier extends Notifier<CalendarOptions> {
  String? _profile;

  @override
  CalendarOptions build() {
    final profile = ref.watch(
      scopeProvider.select((scope) => scope?.profileId),
    );
    _profile = profile;
    if (profile != null) unawaited(_load(profile));
    return const CalendarOptions();
  }

  Future<void> _load(String profile) async {
    final saved = await ref
        .read(appServicesProvider)
        .preferences
        .calendarOptions(profile);
    if (!ref.mounted || _profile != profile) return;
    if (saved != state) state = saved;
  }

  Future<void> change(CalendarOptions options) async {
    state = options;
    final profile = _profile;
    if (profile == null) return;
    await ref
        .read(appServicesProvider)
        .preferences
        .saveCalendarOptions(profile, options);
  }
}
