import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The pixel width to decode a network image at when it spans the screen.
///
/// Decoding at the source size can make one image 20–40 MB of GPU memory,
/// which crashes 32-bit and low-memory phones while allocating the texture.
/// [scale] leaves room for zooming in; the result never exceeds [max].
int screenDecodeWidth(BuildContext context, {double scale = 1, int max = 1440}) {
  final px = MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * scale;
  return math.min(max, math.max(1, px.round()));
}
