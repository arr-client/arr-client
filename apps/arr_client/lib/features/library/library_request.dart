library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'books_section.dart';

final class LibraryRequest {
  LibraryRequest({
    required this.serial,
    required this.kind,
    required this.instanceId,
    required this.filters,
  });

  final int serial;
  final MediaKind kind;
  final String instanceId;
  final LibraryFilters filters;

  var consumed = false;
}

final libraryRequestProvider =
    NotifierProvider<LibraryRequestController, LibraryRequest?>(
      LibraryRequestController.new,
    );

class LibraryRequestController extends Notifier<LibraryRequest?> {
  var _serial = 0;

  @override
  LibraryRequest? build() => null;

  void open({
    required MediaKind kind,
    required String instanceId,
    LibraryFilters filters = const LibraryFilters(),
  }) {
    ref.read(booksSectionProvider.notifier).follow(kind);
    state = LibraryRequest(
      serial: ++_serial,
      kind: kind,
      instanceId: instanceId,
      filters: filters,
    );
  }
}
