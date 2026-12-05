import 'package:material_ui/material_ui.dart';

import 'app/bootstrap.dart';
import 'app/composition.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Bootstrap(start: startOnDevice));
}
