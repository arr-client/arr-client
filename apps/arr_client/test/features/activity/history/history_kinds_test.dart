import 'package:arr_client/features/activity/history/history_kinds.dart';
import 'package:arr_client/src/l10n/generated/app_localizations_en.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every kind of event has its own word, icon and tone', () {
    final strings = AppLocalizationsEn();
    final styles = {
      for (final type in HistoryEventType.values)
        type: historyKindStyle(strings, type),
    };

    expect(styles[HistoryEventType.grabbed]!.state, ItemState.downloading);
    expect(styles[HistoryEventType.imported]!.state, ItemState.downloaded);
    expect(styles[HistoryEventType.failed]!.state, ItemState.missing);
    expect(styles[HistoryEventType.renamed]!.state, isNull);
    expect(styles[HistoryEventType.deleted]!.state, isNull);
    expect(styles[HistoryEventType.ignored]!.state, ItemState.unmonitored);
    expect(styles[HistoryEventType.other]!.state, isNull);
    final downloadImported = styles[HistoryEventType.downloadImported]!;
    expect(downloadImported.label, 'Download imported');
    expect(downloadImported.icon, Icons.download_done);
    expect(downloadImported.state, ItemState.downloaded);
    final incomplete = styles[HistoryEventType.importIncomplete]!;
    expect(incomplete.label, 'Import incomplete');
    expect(incomplete.icon, Icons.warning_amber_outlined);
    expect(incomplete.state, ItemState.needsAttention);
    expect(
      styles.values.map((style) => style.label).toSet(),
      hasLength(styles.length),
    );
  });
}
