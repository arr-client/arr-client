import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../src/l10n/generated/app_localizations.dart';
import '../server_commands/server_commands_page.dart';
import 'agenda_view.dart';
import 'calendar_data.dart';
import 'calendar_sheets.dart';
import 'downloaded_view.dart';
import 'month_view.dart';
import 'today.dart';
import 'week_view.dart';

enum CalendarTab { agenda, month, week, downloaded }

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({this.initialTab, super.key});

  final CalendarTab? initialTab;

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen>
    with SingleTickerProviderStateMixin {
  DateTime? _monthDate;
  DateTime? _weekDate;
  DateTime? _importDate;

  late final TabController _tabs;

  late CalendarTab _remembered;

  @override
  void initState() {
    super.initState();
    _remembered = widget.initialTab ?? CalendarTab.agenda;
    _tabs = TabController(
      length: CalendarTab.values.length,
      initialIndex: _remembered.index,
      vsync: this,
    )..addListener(_remember);
    if (widget.initialTab == null) unawaited(_restore());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<String?> _profile() async =>
      (await ref.read(appServicesProvider).preferences.read()).activeProfileId;

  Future<void> _restore() async {
    final services = ref.read(appServicesProvider);
    final profile = await _profile();
    if (profile == null) return;
    final name = await services.preferences.calendarView(profile);
    final tab = CalendarTab.values.asNameMap()[name];
    if (!mounted || tab == null || _tabs.index != _remembered.index) return;
    _remembered = tab;
    _tabs.index = tab.index;
  }

  void _remember() {
    if (_tabs.indexIsChanging) return;
    final tab = CalendarTab.values[_tabs.index];
    if (tab == _remembered) return;
    _remembered = tab;
    unawaited(() async {
      final profile = await _profile();
      if (profile != null) {
        await ref
            .read(appServicesProvider)
            .preferences
            .saveCalendarView(profile, tab.name);
      }
    }());
  }

  var _hidden = <String>{};

  void _hide(Set<String> hidden) => setState(() => _hidden = hidden);

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final agendaDays = ref.watch(agendaDaysProvider);
    final monthDay = switch (_monthDate) {
      final date? => localDay(date),
      null => today,
    };
    final weekDay = switch (_weekDate) {
      final date? => localDay(date),
      null => today,
    };
    final importDay = switch (_importDate) {
      final date? when localDay(date).isBefore(today) => localDay(date),
      _ => today,
    };
    final commandServices = commandServicesOf([
      for (final (active, _)
          in ref.watch(scopeProvider)?.providers(CapabilityKind.calendar) ??
              const <(ActiveInstance, CalendarProvider)>[])
        active,
    ]);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.moreCalendar),
        actions: [
          if (commandServices != null)
            IconButton(
              icon: const Icon(Icons.sync),
              tooltip: strings.serverCommandsTitle,
              onPressed: () =>
                  unawaited(openServerCommands(context, commandServices)),
            ),
          IconButton(
            icon: const Icon(Icons.legend_toggle),
            tooltip: strings.calendarLegend,
            onPressed: () => unawaited(showCalendarLegend(context)),
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: strings.calendarOptions,
            onPressed: () => unawaited(showCalendarOptions(context)),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: strings.calendarRefresh,
            onPressed: () =>
                ref.read(calendarRefreshProvider.notifier).request(),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: strings.calendarTabAgenda),
            Tab(text: strings.calendarTabMonth),
            Tab(text: strings.calendarTabWeek),
            Tab(text: strings.calendarTabDownloaded),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          AgendaView(
            today: today,
            days: agendaDays,
            onMore: () => ref.read(agendaDaysProvider.notifier).extend(),
            hidden: _hidden,
            onHiddenChanged: _hide,
          ),
          MonthView(
            today: today,
            selected: monthDay,
            onSelected: (day) => setState(
              () => _monthDate = day == today ? null : calendarDate(day),
            ),
            hidden: _hidden,
            onHiddenChanged: _hide,
          ),
          WeekView(
            today: today,
            selected: weekDay,
            onSelected: (day) => setState(
              () => _weekDate = day == today ? null : calendarDate(day),
            ),
            hidden: _hidden,
            onHiddenChanged: _hide,
          ),
          DownloadedView(
            today: today,
            day: importDay,
            onDay: (day) => setState(
              () =>
                  _importDate = day.isBefore(today) ? calendarDate(day) : null,
            ),
            hidden: _hidden,
            onHiddenChanged: _hide,
          ),
        ],
      ),
    );
  }
}
