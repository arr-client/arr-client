import '../../models/calendar_event.dart';
import '../../models/imported_item.dart';
import '../capability.dart';
import '../service_result.dart';

abstract interface class CalendarProvider implements Capability {
  ServiceResult<List<CalendarEvent>> events(
    DateTime from,
    DateTime to, {
    bool unmonitored = false,
  });

  ServiceResult<List<ImportedItem>> recentlyAdded();

  ServiceResult<List<ImportedItem>> importedOn(DateTime day);
}
