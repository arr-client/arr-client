import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radarr/radarr_module.dart';
import 'package:radarr/src/screens/movie_detail_sections.dart';

void main() {
  testWidgets('every kind of event has a name of its own', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en'),
        delegates: const [
          RadarrLocalizations.delegate,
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
    final strings = RadarrLocalizations.of(context);

    final names = {
      for (final type in HistoryEventType.values)
        if (type != HistoryEventType.retagged &&
            type != HistoryEventType.downloadImported &&
            type != HistoryEventType.importIncomplete)
          type: movieEventLook(strings, type).$1,
    };

    expect(names[HistoryEventType.ignored], 'Download ignored');
    expect(names[HistoryEventType.other], 'Other event');
    expect(names.values.toSet(), hasLength(names.length));
  });
}
