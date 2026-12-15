import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Glyphs from the redesign's icon set, drawn on a 24-unit grid.
enum BhaktiGlyphKind { mala, rashi, kalash, panchang, aarti }

/// One of the redesign's line glyphs, in [color] with an accent in [tone].
/// [filled] fills the main shape (the kalash and the aarti book use it).
class BhaktiGlyph extends StatelessWidget {
  const BhaktiGlyph(
    this.kind, {
    super.key,
    this.size = 32,
    required this.color,
    Color? tone,
    this.filled = false,
  }) : tone = tone ?? color;

  final BhaktiGlyphKind kind;
  final double size;
  final Color color;
  final Color tone;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(kind, color, tone, filled),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.kind, this.color, this.tone, this.filled);

  final BhaktiGlyphKind kind;
  final Color color;
  final Color tone;
  final bool filled;

  static Path _circle(double x, double y, double r) =>
      Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r));

  static Path _line(double x1, double y1, double x2, double y2) => Path()
    ..moveTo(x1, y1)
    ..lineTo(x2, y2);

  static final _potBody = Path()
    ..moveTo(8.6, 10.5)
    ..cubicTo(6.0, 11.9, 5.0, 14.1, 5.0, 16.1)
    ..cubicTo(5.0, 18.9, 7.2, 20.5, 9.8, 20.5)
    ..lineTo(14.2, 20.5)
    ..cubicTo(16.8, 20.5, 19.0, 18.9, 19.0, 16.1)
    ..cubicTo(19.0, 14.1, 18.0, 11.9, 15.4, 10.5)
    ..close();

  static final _bookLeft = Path()
    ..moveTo(12, 6.6)
    ..cubicTo(9.4, 5, 6.6, 4.6, 3.5, 5.3)
    ..lineTo(3.5, 18.5)
    ..cubicTo(6.6, 17.8, 9.4, 18.2, 12, 19.8)
    ..close();

  static final _bookRight = Path()
    ..moveTo(12, 6.6)
    ..cubicTo(14.6, 5.0, 17.4, 4.6, 20.5, 5.3)
    ..lineTo(20.5, 18.5)
    ..cubicTo(17.4, 17.8, 14.6, 18.2, 12, 19.8)
    ..close();

  static final _calendar = Path()
    ..addRRect(RRect.fromLTRBR(4, 4.5, 20, 21, const Radius.circular(2.5)));

  static final _moon = Path()
    ..moveTo(13.6, 12.3)
    ..arcToPoint(
      const Offset(13.6, 17.9),
      radius: const Radius.circular(3.1),
      largeArc: true,
      clockwise: false,
    )
    ..arcToPoint(const Offset(13.6, 12.3), radius: const Radius.circular(3.5))
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final fill = Paint()..color = color;
    final toneFill = Paint()..color = tone;
    Paint stroke(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final line = stroke(color);

    switch (kind) {
      case BhaktiGlyphKind.mala:
        canvas.drawPath(_line(12, 19.2, 12, 22), line);
        canvas.drawPath(_line(10.6, 22, 13.4, 22), line);
        for (var k = 0; k < 10; k++) {
          if (k == 5) continue;
          final t = (-90 + k * 36) * math.pi / 180;
          canvas.drawPath(
            _circle(12 + 6.6 * math.cos(t), 10.4 + 6.6 * math.sin(t), 1.45),
            fill,
          );
        }
        canvas.drawPath(_circle(12, 17.3, 1.9), fill);
      case BhaktiGlyphKind.rashi:
        canvas.drawPath(_circle(12, 12, 2.2), toneFill);
        canvas.drawPath(_circle(12, 12, 8.6), line);
        canvas.drawPath(_circle(12, 12, 4.4), line);
        for (var k = 0; k < 12; k++) {
          final t = k * math.pi / 6;
          canvas.drawPath(
            _line(
              12 + 4.4 * math.cos(t),
              12 + 4.4 * math.sin(t),
              12 + 8.6 * math.cos(t),
              12 + 8.6 * math.sin(t),
            ),
            line,
          );
        }
      case BhaktiGlyphKind.kalash:
        if (filled) canvas.drawPath(_potBody, fill);
        canvas.drawPath(_circle(12, 6.2, 2.3), toneFill);
        canvas.drawPath(_line(7.6, 10.5, 16.4, 10.5), line);
        canvas.drawPath(_potBody, line);
        canvas.drawPath(
          Path()
            ..moveTo(9.5, 10.5)
            ..lineTo(9.5, 9)
            ..lineTo(14.5, 9)
            ..lineTo(14.5, 10.5),
          line,
        );
        canvas.drawPath(_line(9.7, 7.4, 6.6, 5.6), line);
        canvas.drawPath(_line(14.3, 7.4, 17.4, 5.6), line);
      case BhaktiGlyphKind.panchang:
        if (filled) {
          canvas.drawPath(
            Path()..addRRect(
              RRect.fromLTRBAndCorners(
                4,
                4.5,
                20,
                9.5,
                topLeft: const Radius.circular(2.5),
                topRight: const Radius.circular(2.5),
              ),
            ),
            fill,
          );
        }
        canvas.drawPath(_moon, toneFill);
        canvas.drawPath(_calendar, line);
        canvas.drawPath(_line(4, 9.5, 20, 9.5), line);
        canvas.drawPath(_line(8.5, 2.75, 8.5, 6.25), line);
        canvas.drawPath(_line(15.5, 2.75, 15.5, 6.25), line);
      case BhaktiGlyphKind.aarti:
        if (filled) {
          canvas.drawPath(_bookLeft, fill);
          canvas.drawPath(_bookRight, fill);
        }
        canvas.drawPath(_bookLeft, line);
        canvas.drawPath(_bookRight, line);
        if (filled) {
          canvas.drawPath(_line(12, 6.9, 12, 19.3), stroke(Colors.white));
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.kind != kind ||
      old.color != color ||
      old.tone != tone ||
      old.filled != filled;
}
