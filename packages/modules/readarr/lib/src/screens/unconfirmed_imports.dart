library;

import 'package:flutter/foundation.dart';

import '../models/unmapped_record.dart';

final class UnconfirmedImports extends ChangeNotifier {
  final _held = <(int, String)>{};

  bool holds(UnmappedFile file) => _held.contains((file.id, file.path));

  void add(UnmappedFile file) {
    if (_held.add((file.id, file.path))) notifyListeners();
  }

  void remove(UnmappedFile file) {
    if (_held.remove((file.id, file.path))) notifyListeners();
  }
}
