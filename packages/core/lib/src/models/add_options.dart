import 'monitor_option.dart';
import 'server_option.dart';

final class AddOptions {
  const AddOptions({required this.serverOptions, required this.monitorOptions});

  final List<ServerOption> serverOptions;

  final List<MonitorOption> monitorOptions;
}
