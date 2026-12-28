import 'package:material_ui/material_ui.dart';

double screenMargin(double width) => width < 600 ? 16 : 24;

double pageMargin(BuildContext context) =>
    screenMargin(MediaQuery.sizeOf(context).width);
