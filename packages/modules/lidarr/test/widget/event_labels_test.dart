import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidarr/lidarr_module.dart';
import 'package:lidarr/src/screens/labels.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('every kind of event has a name of its own', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en'),
        delegates: const [
          LidarrLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: Builder(
          builder: (found) {
            context = found;
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    final strings = LidarrLocalizations.of(context);

    final names = {
      for (final type in HistoryEventType.values)
        type: eventLook(strings, type).label,
    };

    expect(names[HistoryEventType.ignored], 'Download ignored');
    expect(names[HistoryEventType.retagged], 'File retagged');
    expect(names[HistoryEventType.downloadImported], 'Download imported');
    expect(names[HistoryEventType.importIncomplete], 'Import incomplete');
    expect(names[HistoryEventType.other], 'Other event');
    expect(names.values.toSet(), hasLength(names.length));
    expect(
      eventLook(strings, HistoryEventType.downloadImported).icon,
      Icons.download_done,
    );
    expect(
      eventLook(strings, HistoryEventType.importIncomplete).icon,
      Icons.warning_amber_outlined,
    );
  });
}
