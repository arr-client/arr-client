import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final tonightHandledProvider = NotifierProvider<TonightHandled, String?>(
  TonightHandled.new,
);

class TonightHandled extends Notifier<String?> {
  @override
  String? build() => null;

  void take(String visit) => state = visit;
}

class TonightRequest extends ConsumerStatefulWidget {
  const TonightRequest({
    required this.visit,
    required this.ready,
    required this.open,
    required this.child,
    super.key,
  });

  final String? visit;

  final bool ready;

  final VoidCallback open;

  final Widget child;

  @override
  ConsumerState<TonightRequest> createState() => _TonightRequestState();
}

class _TonightRequestState extends ConsumerState<TonightRequest> {
  @override
  Widget build(BuildContext context) {
    final visit = widget.visit;
    if (visit != null && widget.ready) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ref.read(tonightHandledProvider) == visit) return;
        ref.read(tonightHandledProvider.notifier).take(visit);
        widget.open();
      });
    }
    return widget.child;
  }
}
