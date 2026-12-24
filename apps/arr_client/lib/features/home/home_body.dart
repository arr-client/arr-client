import 'package:core/core.dart';
import 'package:flutter/widgets.dart';

import 'tonight_feed.dart';

class HomeBody extends StatelessWidget {
  const HomeBody({required this.instances, super.key});

  final List<Instance> instances;

  @override
  Widget build(BuildContext context) => TonightFeed(instances: instances);
}
