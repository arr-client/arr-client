import 'server_option_kind.dart';

final class ServerOption {
  const ServerOption({
    required this.kind,
    required this.id,
    required this.label,
    this.freeSpace,
  });

  final ServerOptionKind kind;

  final int id;

  final String label;

  final int? freeSpace;
}
