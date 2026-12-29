library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

enum WantedLayout { wall, list }

final wantedLayoutProvider =
    NotifierProvider<WantedLayoutController, WantedLayout>(
      WantedLayoutController.new,
    );

class WantedLayoutController extends Notifier<WantedLayout> {
  @override
  WantedLayout build() => WantedLayout.wall;

  void choose(WantedLayout layout) => state = layout;
}
