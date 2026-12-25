import 'package:flutter/painting.dart';

double fitFontSize({
  required String text,
  required TextStyle style,
  required Size box,
  double min = 40,
  double max = 104,
}) {
  final painter = TextPainter(
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  );
  bool fits(double size) {
    painter
      ..text = TextSpan(
        text: text,
        style: style.copyWith(fontSize: size),
      )
      ..layout(maxWidth: box.width);
    return painter.height <= box.height &&
        painter.minIntrinsicWidth <= box.width;
  }

  var low = min;
  var high = max;
  while (high - low > 1) {
    final middle = (low + high) / 2;
    if (fits(middle)) {
      low = middle;
    } else {
      high = middle;
    }
  }
  painter.dispose();
  return low.floorToDouble();
}
