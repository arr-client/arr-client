import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const maxContentWidth = 840.0;

double screenMargin(double width) => width < 600 ? 16 : 24;

double contentMargin(double width, [double? minimum]) =>
    math.max(minimum ?? screenMargin(width), (width - maxContentWidth) / 2);

double pageMargin(BuildContext context) =>
    contentMargin(MediaQuery.sizeOf(context).width);
