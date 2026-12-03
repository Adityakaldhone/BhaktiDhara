import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Phases of the 4-4-6-2 Vedic Pranayama breath cadence in Dhyana mode.
enum DhyanaPhase {
  inhale,
  holdIn,
  exhale,
  rest;

  String localizedPrompt(String lang) => switch (this) {
    inhale => switch (lang) {
      'hi' => 'श्वास लें · सोऽहम्',
      'mr' => 'श्वास घ्या · सोऽहम्',
      _ => 'Breathe in · So’ham',
    },
    holdIn => switch (lang) {
      'hi' => 'रोकें · स्थिर मन',
      'mr' => 'रोखा · स्थिर मन',
      _ => 'Hold gently · Still mind',
    },
    exhale => switch (lang) {
      'hi' => 'छोड़ें · शान्तिः',
      'mr' => 'सोडा · शांतीः',
      _ => 'Release · Shanti',
    },
    rest => switch (lang) {
      'hi' => 'मौन विश्राम',
      'mr' => 'मौन विश्रांती',
      _ => 'Silent stillness',
    },
  };
}

/// Computes the 16-second Vedic Pranayama state at [elapsedSeconds].
({DhyanaPhase phase, double expansion, double cycleProgress}) computeDhyanaBreath(
  double elapsedSeconds,
) {
  const total = 16.0; // 4s inhale + 4s hold + 6s exhale + 2s rest
  final t = elapsedSeconds % total;
  if (t < 4.0) {
    final u = Curves.easeInOutSine.transform(t / 4.0);
    return (phase: DhyanaPhase.inhale, expansion: u, cycleProgress: t / total);
  }
  if (t < 8.0) {
    return (phase: DhyanaPhase.holdIn, expansion: 1.0, cycleProgress: t / total);
  }
  if (t < 14.0) {
    final u = 1.0 - Curves.easeInOutSine.transform((t - 8.0) / 6.0);
    return (phase: DhyanaPhase.exhale, expansion: u, cycleProgress: t / total);
  }
  return (phase: DhyanaPhase.rest, expansion: 0.0, cycleProgress: t / total);
}

/// Nada-Brahma Cymatic Harmonic Mandala rendered behind the Murti.
///
/// Generates real-time Chladni/polar standing-wave interference contours:
/// `r(θ) = R * (1 + a1 * cos(8θ + ω1 t) + a2 * cos(12θ - ω2 t))`
/// modulated by live bell resonance, shankh vibration, aarti singing, and
/// Dhyana pranayama breath expansion.
class CymaticMandalaPainter extends CustomPainter {
  CymaticMandalaPainter({
    required this.clock,
    required this.center,
    required this.baseRadius,
    required this.resonance,
    this.breathExpansion = 0.0,
    this.breathExpansionProvider,
    this.dhyanaActive = false,
    this.lightRendering = false,
  }) : super(repaint: clock);

  final ValueListenable<double> clock;
  final Offset center;
  final double baseRadius;
  final double Function() resonance;
  final double breathExpansion;
  final double Function()? breathExpansionProvider;
  final bool dhyanaActive;
  final bool lightRendering;

  static final Map<int, _CymaticLookup> _lookupCache = {};

  static _CymaticLookup _lookupFor(int steps) =>
      _lookupCache[steps] ??= _CymaticLookup(steps);

  @override
  void paint(Canvas canvas, Size size) {
    final res = resonance().clamp(0.0, 1.5);
    final activeBreath = (breathExpansionProvider?.call() ?? breathExpansion).clamp(0.0, 1.0);
    final activeStrength = math.max(res, dhyanaActive ? 0.55 + 0.45 * activeBreath : 0.16);
    if (activeStrength <= 0.05 || baseRadius <= 8) return;

    final t = clock.value;
    final steps = lightRendering ? 72 : 120;
    final rings = lightRendering ? 2 : 3;
    final lookup = _lookupFor(steps);
    final cosTheta = lookup.cosTheta;
    final sinTheta = lookup.sinTheta;
    final strokePaint = Paint()
      ..blendMode = BlendMode.plus
      ..style = PaintingStyle.stroke;

    for (var ring = 0; ring < rings; ring++) {
      final f = ring / rings;
      final ringR = baseRadius * (0.62 + f * 0.34 + activeBreath * 0.14);
      final amp1 = (0.045 + 0.065 * res) * (1.0 - f * 0.2);
      final amp2 = (0.025 + 0.038 * res);
      final w1 = t * (0.55 + ring * 0.25) * (ring.isEven ? 1 : -1);
      final w2 = t * (0.85 - ring * 0.18);
      final cosW1 = math.cos(w1);
      final sinW1 = math.sin(w1);
      final cosW2 = math.cos(w2);
      final sinW2 = math.sin(w2);
      final cosM1 = lookup.cosHarmonic1[ring];
      final sinM1 = lookup.sinHarmonic1[ring];
      final cosM2 = lookup.cosHarmonic2[ring];
      final sinM2 = lookup.sinHarmonic2[ring];

      final path = Path();
      for (var i = 0; i <= steps; i++) {
        // cos(m1*theta + w1) and sin(m2*theta - w2) via cached harmonic tables.
        final c1 = cosM1[i] * cosW1 - sinM1[i] * sinW1;
        final s2 = sinM2[i] * cosW2 - cosM2[i] * sinW2;
        final r = ringR * (1.0 + amp1 * c1 + amp2 * s2);
        final x = center.dx + cosTheta[i] * r;
        final y = center.dy + sinTheta[i] * r;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      path.close();

      final alpha = ((0.09 + 0.22 * activeStrength) * (1.0 - f * 0.28)).clamp(0.0, 0.45);
      strokePaint
        ..strokeWidth = ring == 0 ? 1.5 : 1.05
        ..color = Color.lerp(
          const Color(0xFFFFD54F),
          const Color(0xFFFFF8E1),
          res.clamp(0.0, 1.0),
        )!
            .withValues(alpha: alpha);
      canvas.drawPath(path, strokePaint);
    }

    // Subtle sacred geometric bindu & rotating 8-fold lotus nodes during resonance/dhyana.
    if (res > 0.22 || dhyanaActive) {
      final dotPaint = Paint()
        ..blendMode = BlendMode.plus
        ..color = const Color(0xFFFFECB3).withValues(alpha: (0.34 * activeStrength).clamp(0.0, 0.5));
      final nodeRadius = baseRadius * (0.78 + activeBreath * 0.14);
      for (var k = 0; k < 8; k++) {
        final a = k * math.pi / 4 + t * 0.22;
        final p = center + Offset(math.cos(a) * nodeRadius, math.sin(a) * nodeRadius);
        canvas.drawCircle(p, 1.8 + 1.4 * activeStrength, dotPaint);
      }
    }

    // Subtle expanding pranayama ring during Dhyana mode.
    if (dhyanaActive) {
      final haloR = baseRadius * (0.56 + 0.48 * activeBreath);
      canvas.drawCircle(
        center,
        haloR,
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..shader = ui.Gradient.sweep(
            center,
            const [
              Color(0x66FFE082),
              Color(0xCCFFF8E1),
              Color(0x66FFB300),
              Color(0x66FFE082),
            ],
            const [0.0, 0.35, 0.7, 1.0],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(CymaticMandalaPainter oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.center != center ||
      oldDelegate.baseRadius != baseRadius ||
      oldDelegate.breathExpansion != breathExpansion ||
      oldDelegate.breathExpansionProvider != breathExpansionProvider ||
      oldDelegate.dhyanaActive != dhyanaActive ||
      oldDelegate.lightRendering != lightRendering;
}

class _CymaticLookup {
  _CymaticLookup(int steps)
      : cosTheta = Float64List(steps + 1),
        sinTheta = Float64List(steps + 1),
        cosHarmonic1 = List.generate(3, (_) => Float64List(steps + 1)),
        sinHarmonic1 = List.generate(3, (_) => Float64List(steps + 1)),
        cosHarmonic2 = List.generate(3, (_) => Float64List(steps + 1)),
        sinHarmonic2 = List.generate(3, (_) => Float64List(steps + 1)) {
    const m1 = [8, 12, 16];
    const m2 = [4, 6, 8];
    for (var i = 0; i <= steps; i++) {
      final theta = (i / steps) * math.pi * 2;
      cosTheta[i] = math.cos(theta);
      sinTheta[i] = math.sin(theta);
      for (var ring = 0; ring < 3; ring++) {
        final a1 = m1[ring] * theta;
        final a2 = m2[ring] * theta;
        cosHarmonic1[ring][i] = math.cos(a1);
        sinHarmonic1[ring][i] = math.sin(a1);
        cosHarmonic2[ring][i] = math.cos(a2);
        sinHarmonic2[ring][i] = math.sin(a2);
      }
    }
  }

  final Float64List cosTheta;
  final Float64List sinTheta;
  final List<Float64List> cosHarmonic1;
  final List<Float64List> sinHarmonic1;
  final List<Float64List> cosHarmonic2;
  final List<Float64List> sinHarmonic2;
}
