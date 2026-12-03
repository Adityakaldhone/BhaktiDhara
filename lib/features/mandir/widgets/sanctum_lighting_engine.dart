import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Real-time volumetric point-light and specular radiance engine.
///
/// Tracks the circling Aarti Thali flame [thaliPos] and the Akhand Diya wick,
/// painting physically-coupled directional rim illumination, wet abhishek
/// specular sheen on the Murti, sweeping metallic glints along the Prabhavali
/// arch, dynamic opposite cast shadow on the Sinhasan, and floor light bounce.
class SanctumLightingLayer extends StatelessWidget {
  const SanctumLightingLayer({
    super.key,
    required this.clock,
    required this.thaliPos,
    required this.murtiRect,
    required this.archRect,
    required this.sinhasanRect,
    required this.diyaWick,
    required this.diyaIntensity,
    this.wetness = 0,
    this.dhyanaGlow = 0,
    this.lightRendering = false,
  });

  final ValueListenable<double> clock;
  final ValueListenable<Offset?> thaliPos;
  final Rect murtiRect;
  final Rect archRect;
  final Rect sinhasanRect;
  final Offset diyaWick;
  final double diyaIntensity;
  final double wetness;
  final double dhyanaGlow;
  final bool lightRendering;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _SanctumLightingPainter(
            clock: clock,
            thaliPos: thaliPos,
            murtiRect: murtiRect,
            archRect: archRect,
            sinhasanRect: sinhasanRect,
            diyaWick: diyaWick,
            diyaIntensity: diyaIntensity,
            wetness: wetness,
            dhyanaGlow: dhyanaGlow,
            lightRendering: lightRendering,
          ),
        ),
      ),
    );
  }
}

class _SanctumLightingPainter extends CustomPainter {
  _SanctumLightingPainter({
    required this.clock,
    required this.thaliPos,
    required this.murtiRect,
    required this.archRect,
    required this.sinhasanRect,
    required this.diyaWick,
    required this.diyaIntensity,
    required this.wetness,
    required this.dhyanaGlow,
    required this.lightRendering,
  }) : super(repaint: Listenable.merge([clock, thaliPos]));

  final ValueListenable<double> clock;
  final ValueListenable<Offset?> thaliPos;
  final Rect murtiRect;
  final Rect archRect;
  final Rect sinhasanRect;
  final Offset diyaWick;
  final double diyaIntensity;
  final double wetness;
  final double dhyanaGlow;
  final bool lightRendering;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final flicker = 0.92 + 0.08 * math.sin(t * 7.4) * math.cos(t * 4.1);
    final light = thaliPos.value;

    // 1. Subtle warm bounce rising from the Akhand Diya onto the Murti & Arch.
    if (diyaIntensity > 0.02) {
      final diyaPulse = diyaIntensity * flicker;
      final murtiWarmCenter = Offset(
        ui.lerpDouble(diyaWick.dx, murtiRect.center.dx, 0.52)!,
        ui.lerpDouble(diyaWick.dy, murtiRect.bottom, 0.45)!,
      );
      canvas.drawCircle(
        murtiWarmCenter,
        murtiRect.height * 0.65,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            murtiWarmCenter,
            murtiRect.height * 0.65,
            [
              const Color(0xFFFFB74D).withValues(alpha: (0.14 * diyaPulse).clamp(0.0, 0.24)),
              const Color(0x00FF8F00),
            ],
          ),
      );
    }

    // 2. Live Aarti Thali dynamic point-light physics.
    if (light != null) {
      final mc = murtiRect.center;
      final toLight = light - mc;
      final dist = math.max(1.0, toLight.distance);
      final dir = toLight / dist;
      final angle = math.atan2(dir.dy, dir.dx);
      final proximity = (1.0 - (dist / (size.shortestSide * 0.72))).clamp(0.25, 1.0);
      final energy = proximity * flicker;

      // Dynamic cast shadow on the Sinhasan opposite the moving flame.
      final shadowShift = Offset(-dir.dx * 14.0, -dir.dy * 6.0);
      final shadowRect = Rect.fromCenter(
        center: sinhasanRect.center.translate(shadowShift.dx, shadowShift.dy * 0.4 + 2),
        width: sinhasanRect.width * 0.95,
        height: sinhasanRect.height * 0.55,
      );
      canvas.drawOval(
        shadowRect,
        Paint()
          ..shader = ui.Gradient.radial(
            shadowRect.center,
            shadowRect.width * 0.5,
            [
              Colors.black.withValues(alpha: 0.34 * energy),
              Colors.black.withValues(alpha: 0.14 * energy),
              const Color(0x00000000),
            ],
            const [0.0, 0.55, 1.0],
          ),
      );

      // Direct radial fire radiance around the thali flame + floor bounce.
      final glowRadius = murtiRect.width * 1.15;
      canvas.drawCircle(
        light,
        glowRadius,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            light,
            glowRadius,
            [
              const Color(0xFFFFE57F).withValues(alpha: 0.24 * energy),
              const Color(0xFFFF9100).withValues(alpha: 0.11 * energy),
              const Color(0x00FF6D00),
            ],
            const [0.0, 0.42, 1.0],
          ),
      );

      // Directional rim-light arc kissing the Murti silhouette on the flame-facing side.
      final rimOrigin = Offset(
        mc.dx + dir.dx * murtiRect.width * 0.34,
        mc.dy + dir.dy * murtiRect.height * 0.28,
      );
      final rimPaint = Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          rimOrigin,
          murtiRect.height * 0.68,
          [
            Color.lerp(
              const Color(0xFFFFCC66),
              const Color(0xFFFFF5CC),
              wetness.clamp(0.0, 1.0),
            )!
                .withValues(alpha: (0.28 + 0.16 * wetness) * energy),
            const Color(0xFFFF9100).withValues(alpha: 0.10 * energy),
            const Color(0x00FF9100),
          ],
          const [0.0, 0.48, 1.0],
        );
      canvas.drawOval(murtiRect.inflate(murtiRect.width * 0.08), rimPaint);

      // Wet abhishek specular highlights across crown & shoulders when damp.
      if (wetness > 0.04 && !lightRendering) {
        final specRect = Rect.fromCenter(
          center: Offset(mc.dx, murtiRect.top + murtiRect.height * 0.24),
          width: murtiRect.width * 0.56,
          height: murtiRect.height * 0.36,
        );
        final specGlow = Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.4
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF8E1).withValues(alpha: 0.16 * wetness * energy);
        final specCore = Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFF8E1).withValues(alpha: 0.40 * wetness * energy);
        canvas.drawArc(specRect, angle - 0.55, 1.1, false, specGlow);
        canvas.drawArc(specRect, angle - 0.55, 1.1, false, specCore);
      }

      // Sweeping molten-gold specular arc along the Prabhavali Arch.
      final archCenter = archRect.center;
      final archSpecRect = Rect.fromLTWH(
        archRect.left + archRect.width * 0.10,
        archRect.top + archRect.height * 0.08,
        archRect.width * 0.80,
        archRect.height * 0.78,
      );
      final archGlowPos = Offset(
        archCenter.dx + math.cos(angle) * archRect.width * 0.36,
        archCenter.dy + math.sin(angle) * archRect.height * 0.34,
      );
      canvas.drawArc(
        archSpecRect,
        angle - 0.48,
        0.96,
        false,
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = lightRendering ? 4.0 : 7.0
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.radial(
            archGlowPos,
            archRect.width * 0.35,
            [
              const Color(0xFFFFEE99).withValues(alpha: 0.48 * energy),
              const Color(0x00FFD54F),
            ],
          ),
      );
    }

    // 3. Serene breathing Dhyana aureole boost when in Pranayama mode.
    if (dhyanaGlow > 0.01) {
      final center = Offset(murtiRect.center.dx, murtiRect.top + murtiRect.height * 0.36);
      final radius = murtiRect.height * (0.62 + 0.18 * dhyanaGlow);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            center,
            radius,
            [
              const Color(0xFFFFE082).withValues(alpha: 0.18 * dhyanaGlow),
              const Color(0xFFFF8F00).withValues(alpha: 0.08 * dhyanaGlow),
              const Color(0x00FF8F00),
            ],
            const [0.0, 0.5, 1.0],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_SanctumLightingPainter oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.thaliPos != thaliPos ||
      oldDelegate.murtiRect != murtiRect ||
      oldDelegate.archRect != archRect ||
      oldDelegate.diyaIntensity != diyaIntensity ||
      oldDelegate.wetness != wetness ||
      oldDelegate.dhyanaGlow != dhyanaGlow ||
      oldDelegate.lightRendering != lightRendering;
}
