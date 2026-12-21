import 'package:flutter/widgets.dart';

class Breakpoints {
  const Breakpoints._();

  static const double compact = 700;
  static const double medium = 1100;
}

bool isCompactLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width < Breakpoints.compact;

bool isMediumLayout(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return width >= Breakpoints.compact && width < Breakpoints.medium;
}

bool isExpandedLayout(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= Breakpoints.medium;
