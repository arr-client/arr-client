import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:readarr/readarr_module.dart';
import 'package:readarr/src/screens/labels.dart';

void main() {
  testWidgets('every kind of event has a name of its own', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en'),
        delegates: const [
          ReadarrLocalizations.delegate,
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
    final strings = ReadarrLocalizations.of(context);

    final names = {
      for (final type in HistoryEventType.values)
        type: eventLook(strings, type).label,
    };

    expect(names[HistoryEventType.ignored], 'Download ignored');
    expect(names[HistoryEventType.retagged], 'File retagged');
    expect(names[HistoryEventType.downloadImported], 'Download imported');
    expect(names[HistoryEventType.importIncomplete], 'Import incomplete');
    expect(
      [
        HistoryEventType.retagged,
        HistoryEventType.importIncomplete,
        HistoryEventType.other,
      ].map((type) => eventLook(strings, type).icon).toSet(),
      hasLength(3),
    );
    expect(names[HistoryEventType.other], 'Other event');
    expect(names.values.toSet(), hasLength(names.length));
  });
}
