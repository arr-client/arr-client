library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../calendar/service_answer.dart';
import '../calendar/service_read_notifier.dart';

final importListsProvider = NotifierProvider.autoDispose
    .family<ImportListsRead, ServiceAnswers<ImportList>?, String>(
      ImportListsRead.new,
    );

class ImportListsRead extends ServiceReadNotifier<LookupProvider, ImportList> {
  ImportListsRead(this.instanceId);

  final String instanceId;

  @override
  CapabilityKind<LookupProvider> get kind => CapabilityKind.lookup;

  @override
  bool asks(ActiveInstance active) => active.instance.id == instanceId;

  @override
  bool offers(LookupProvider provider) => provider is ImportLists;

  @override
  ServiceResult<List<ImportList>> read(LookupProvider provider) =>
      (provider as ImportLists).importLists();
}
