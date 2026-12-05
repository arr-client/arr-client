import 'monitor_option.dart';
import 'server_option.dart';

final class AddOptions {
  const AddOptions({
    required this.serverOptions,
    required this.monitorOptions,
    this.monitorNewItemsOptions = const [],
  });

  final List<ServerOption> serverOptions;

  final List<MonitorOption> monitorOptions;

  final List<MonitorOption> monitorNewItemsOptions;
}
