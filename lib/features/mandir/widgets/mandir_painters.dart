import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Time-of-day sacred temple atmosphere (Pratah, Madhyanha, Sandhya, Shayan).
enum SanctumPrahar {
  morning,
  midday,
  evening,
  night;

  static SanctumPrahar fromHour(int hour) {
    if (hour >= 5 && hour < 11) return morning;
    if (hour >= 11 && hour < 16) return midday;
    if (hour >= 16 && hour < 20) return evening;
    return night;
  }

  String localizedLabel(String lang) => switch (this) {
    morning => switch (lang) {
      'hi' => 'प्रातः दर्शन',
      'mr' => 'प्रातः दर्शन',
      _ => 'Pratah Darshan',
    },
    midday => switch (lang) {
      'hi' => 'मध्याह्न दर्शन',
      'mr' => 'मध्यान्ह दर्शन',
      _ => 'Madhyanha',
    },
    evening => switch (lang) {
      'hi' => 'संध्या आरती',
      'mr' => 'संध्या आरती',
      _ => 'Sandhya Aarti',
    },
    night => switch (lang) {
      'hi' => 'शयन दर्शन',
      'mr' => 'शयन दर्शन',
      _ => 'Shayan Darshan',
    },
  };

  Color get ambientTint => switch (this) {
    morning => const Color(0x18FFB74D),
    midday => const Color(0x12FFE082),
    evening => const Color(0x28FF6D00),
    night => const Color(0x5A0A0414),
  };

  double get rayStrength => switch (this) {
    morning => 1.25,
    midday => 1.1,
    evening => 0.95,
    night => 0.45,
  };
}

/// Optional photo-real layers. Each has a painted fallback, so a missing or
/// renamed file never breaks the sanctum.
abstract final class MandirAssets {
  static const sanctum = 'assets/mandir/garbhagriha_sanctum.webp';
  static const trilokSanctum = 'assets/mandir/trilok_sanctum.webp';
  static const prabhavaliArch = 'assets/mandir/golden_prabhavali_arch.webp';
  static const akhandDiya = 'assets/mandir/brass_akhand_diya.webp';
  static const gheeKalash = 'assets/mandir/brass_ghee_kalash.webp';
  static const templeBell = 'assets/mandir/brass_temple_bell.webp';
  static const charanSparshHands = 'assets/mandir/charan_sparsh_hands.webp';
  static const naivedyaBhogThali = 'assets/mandir/naivedya_bhog_thali.webp';
  static const naivedyaFruitThali = 'assets/mandir/naivedya_fruit_thali.webp';

  /// Alternates traditional bhog ↔ fruit thali by calendar day.
  static String naivedyaThaliForDay([DateTime? day]) {
    final d = day ?? DateTime.now();
    final index = DateTime(d.year, d.month, d.day).difference(DateTime(d.year)).inDays;
    return index.isEven ? naivedyaBhogThali : naivedyaFruitThali;
  }
}

/// [asset] when bundled, otherwise [fallback] painted at the same size.
class MandirAssetImage extends StatelessWidget {
  const MandirAssetImage(
    this.asset, {
    super.key,
    required this.fallback,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
    this.cacheWidth,
  });

  final String asset;
  final CustomPainter fallback;
  final BoxFit fit;
  final Alignment alignment;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      fit: fit,
      alignment: alignment,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => CustomPaint(painter: fallback, size: Size.infinite),
    );
  }
}

/// Stable pseudo-random 0..1 for particle [i].
double mandirHash(int i, [int salt = 0]) {
  final x = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
  return x - x.floorToDouble();
}

abstract final class Brass {
  static const highlight = Color(0xFFFFF1C1);
  static const light = Color(0xFFFFE7A0);
  static const gold = Color(0xFFE2B33C);
  static const mid = Color(0xFFC9962E);
  static const dark = Color(0xFF7A5414);
  static const deep = Color(0xFF4A2F0A);

  static Shader body(Rect r, {bool vertical = false}) => LinearGradient(
    begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
    end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
    colors: const [dark, light, gold, mid, deep],
    stops: const [0, 0.28, 0.5, 0.78, 1],
  ).createShader(r);

  static Shader dome(Offset c, double r) => RadialGradient(
    center: const Alignment(-0.35, -0.45),
    colors: const [highlight, gold, dark],
    stops: const [0, 0.5, 1],
  ).createShader(Rect.fromCircle(center: c, radius: r));
}

// ═══════════════════════════════════════════════════════════════════════════
//  BACKGROUND PLANE
// ═══════════════════════════════════════════════════════════════════════════

/// Deep maroon sanctum wall over a lamp-lit stone floor.
class SanctumWallPainter extends CustomPainter {
  const SanctumWallPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.35),
          radius: 1.1,
          colors: [Color(0xFF7A2A16), Color(0xFF4A140B), Color(0xFF1C0704)],
          stops: [0, 0.55, 1],
        ).createShader(rect),
    );
    final blocks = Paint()
      ..color = Colors.black.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    final rowH = size.height / 22;
    for (var r = 0; r < 17; r++) {
      final y = r * rowH;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), blocks);
      final off = r.isEven ? 0.0 : size.width / 10;
      for (var x = off; x < size.width; x += size.width / 5) {
        canvas.drawLine(Offset(x, y), Offset(x, y + rowH), blocks);
      }
    }
    final floor = Rect.fromLTWH(0, size.height * 0.76, size.width, size.height * 0.24);
    canvas.drawRect(
      floor,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5A3418), Color(0xFF2A160A)],
        ).createShader(floor),
    );
    final jali = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.05),
      width: size.width * 0.36,
      height: size.height * 0.04,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(jali, const Radius.circular(4)),
      Paint()
        ..color = const Color(0xFFFFD27A).withValues(alpha: 0.85)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  @override
  bool shouldRepaint(SanctumWallPainter oldDelegate) => false;
}

/// Live subtle cosmic shimmer layered over the Trilok sanctum backdrop:
/// twinkling Swarga Loka Nakshatras above, nebula breath at center, and
/// gentle Patala Loka sapphire-emerald ocean glints near the floor edge.
class TrilokCosmosPainter extends CustomPainter {
  TrilokCosmosPainter(
    this.clock, {
    required this.siderealRad,
    this.lightRendering = false,
  }) : super(repaint: clock);

  final ValueListenable<double> clock;
  final double siderealRad;
  final bool lightRendering;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = clock.value;

    // Confine cosmic shimmer inside the carved stone pillar aperture.
    final aperture = Rect.fromLTRB(w * 0.16, h * 0.11, w * 0.84, h * 0.74);
    canvas.save();
    canvas.clipRect(aperture);

    // 1. Soft Swarga galaxy nebula pulse behind upper cosmic vault.
    final nebulaPulse = 0.08 + 0.04 * math.sin(t * 0.65);
    final nebulaCenter = Offset(w * 0.50, h * 0.34);
    canvas.drawCircle(
      nebulaCenter,
      w * 0.24,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          nebulaCenter,
          w * 0.24,
          [
            const Color(0xFFB8D4FF).withValues(alpha: nebulaPulse),
            const Color(0xFFFFD88E).withValues(alpha: nebulaPulse * 0.45),
            const Color(0x00000000),
          ],
          const [0.0, 0.45, 1.0],
        ),
    );

    // 2. Twinkling Swarga Nakshatras slowly drifting with sidereal phase.
    final starCount = lightRendering ? 10 : 24;
    final starPaint = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < starCount; i++) {
      final rx = 0.20 + mandirHash(i, 11) * 0.60;
      final ry = 0.15 + mandirHash(i, 19) * 0.32;
      final drift = math.sin(siderealRad + i * 0.37) * 0.008;
      final pos = Offset((rx + drift) * w, ry * h);
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * (1.1 + mandirHash(i, 23) * 1.4) + i * 2.1));
      final r = 0.7 + mandirHash(i, 29) * 0.9;
      starPaint.color = const Color(0xFFFFF1C9).withValues(alpha: (0.48 * twinkle).clamp(0.0, 0.65));
      canvas.drawCircle(pos, r, starPaint);
    }

    // 3. Patala Loka emerald-sapphire ocean shimmer & mandala breath near floor.
    final patalaGlow = 0.09 + 0.04 * math.sin(t * 0.8 + 1.4);
    final patalaCenter = Offset(w * 0.50, h * 0.70);
    canvas.drawOval(
      Rect.fromCenter(center: patalaCenter, width: w * 0.38, height: h * 0.09),
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          patalaCenter,
          w * 0.20,
          [
            const Color(0xFF40E0D0).withValues(alpha: patalaGlow),
            const Color(0xFF00796B).withValues(alpha: patalaGlow * 0.4),
            const Color(0x00000000),
          ],
          const [0.0, 0.55, 1.0],
        ),
    );

    final rippleCount = lightRendering ? 3 : 6;
    final ripplePaint = Paint()
      ..blendMode = BlendMode.plus
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.2;
    for (var i = 0; i < rippleCount; i++) {
      final y = h * (0.61 + mandirHash(i, 41) * 0.10);
      final x = w * (0.28 + mandirHash(i, 43) * 0.44) + math.sin(t * 0.9 + i) * 5.0;
      final span = w * (0.04 + mandirHash(i, 47) * 0.05);
      final alpha = 0.06 + 0.08 * (0.5 + 0.5 * math.sin(t * 1.3 + i * 1.7));
      ripplePaint.color = const Color(0xFF80F4E8).withValues(alpha: alpha);
      canvas.drawLine(Offset(x - span, y), Offset(x + span, y), ripplePaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(TrilokCosmosPainter oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.siderealRad != siderealRad ||
      oldDelegate.lightRendering != lightRendering;
}

/// Slowly turning shafts of Surya light falling from the sanctum skylight.
class GodRaysPainter extends CustomPainter {
  GodRaysPainter(this.clock, {this.strength = 1.0}) : super(repaint: clock);

  final ValueListenable<double> clock;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final origin = Offset(size.width * 0.5, -size.height * 0.04);
    final length = size.height * 0.95;
    const rays = 9;
    final drift = math.sin(t * 0.15) * 0.12;
    for (var i = 0; i < rays; i++) {
      final base = math.pi / 2 + (i - (rays - 1) / 2) * 0.13 + drift;
      final width = 0.035 + mandirHash(i, 3) * 0.04;
      // Slow, soft pulse — never a hard blink.
      final pulse = (0.82 + 0.18 * math.sin(t * (0.18 + mandirHash(i, 5) * 0.12) + i)) * strength;
      final a = base - width;
      final b = base + width;
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(origin.dx + math.cos(a) * length, origin.dy + math.sin(a) * length)
        ..lineTo(origin.dx + math.cos(b) * length, origin.dy + math.sin(b) * length)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            origin,
            length,
            [
              const Color(0xFFFFD27A).withValues(alpha: (0.20 * pulse).clamp(0.0, 0.35)),
              const Color(0xFFFFB347).withValues(alpha: (0.07 * pulse).clamp(0.0, 0.16)),
              const Color(0x00FFB347),
            ],
            const [0, 0.55, 1],
          ),
      );
    }
  }

  @override
  bool shouldRepaint(GodRaysPainter oldDelegate) => oldDelegate.clock != clock || oldDelegate.strength != strength;
}

/// Flickering warm halos over the stone floor diyas in `garbhagriha_sanctum.webp`
/// and warm bounce light rising along the carved stone pillars.
class FloorDiyasGlowPainter extends CustomPainter {
  FloorDiyasGlowPainter(this.clock, {this.boost = 1.0}) : super(repaint: clock);

  final ValueListenable<double> clock;
  final double boost;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final w = size.width;
    final h = size.height;
    final spots = [
      (Offset(w * 0.10, h * 0.78), 0.0, w * 0.24),
      (Offset(w * 0.90, h * 0.78), 2.1, w * 0.24),
      (Offset(w * 0.18, h * 0.58), 1.1, w * 0.16),
      (Offset(w * 0.82, h * 0.58), 3.0, w * 0.16),
      (Offset(w * 0.50, h * 0.86), 0.7, w * 0.28),
    ];
    final paint = Paint()..blendMode = BlendMode.plus;
    for (final (pos, phase, radius) in spots) {
      final flicker = (0.94 + 0.06 * math.sin(t * 0.55 + phase)) * boost;
      paint.shader = ui.Gradient.radial(
        pos,
        radius,
        [
          const Color(0xFFFFC107).withValues(alpha: (0.34 * flicker).clamp(0.0, 0.52)),
          const Color(0xFFFF7043).withValues(alpha: (0.14 * flicker).clamp(0.0, 0.28)),
          const Color(0x00FF7043),
        ],
        const [0.0, 0.42, 1.0],
      );
      canvas.drawCircle(pos, radius, paint);
    }
  }

  @override
  bool shouldRepaint(FloorDiyasGlowPainter oldDelegate) => oldDelegate.clock != clock || oldDelegate.boost != boost;
}

/// Soft breathing divine aureole behind the deity's head and crown.
class DivineAuraPainter extends CustomPainter {
  DivineAuraPainter(this.clock, {this.intensity = 1.0}) : super(repaint: clock);

  final ValueListenable<double> clock;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final center = Offset(size.width * 0.5, size.height * 0.34);
    final r = size.shortestSide * 0.58;
    final pulse = (0.94 + 0.06 * math.sin(t * 0.55)) * intensity;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          center,
          r,
          [
            const Color(0xFFFFF59D).withValues(alpha: (0.20 * pulse).clamp(0.0, 0.32)),
            const Color(0xFFFFB300).withValues(alpha: (0.10 * pulse).clamp(0.0, 0.20)),
            const Color(0x00FF8F00),
          ],
          const [0.0, 0.42, 1.0],
        ),
    );
  }

  @override
  bool shouldRepaint(DivineAuraPainter oldDelegate) =>
      oldDelegate.clock != clock || oldDelegate.intensity != intensity;
}

/// Soft two-stage ambient contact shadow grounding the murti directly on
/// top of the photo-real golden Prabhavali lotus pedestal.
class MurtiSeatShadowPainter extends CustomPainter {
  const MurtiSeatShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outer = Rect.fromCenter(center: Offset(w * 0.5, h * 0.64), width: w * 0.94, height: h * 0.46);
    final contact = Rect.fromCenter(center: Offset(w * 0.5, h * 0.65), width: w * 0.72, height: h * 0.24);
    canvas.drawOval(
      outer,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.36)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawOval(
      contact,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.62)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
  }

  @override
  bool shouldRepaint(MurtiSeatShadowPainter oldDelegate) => false;
}

/// Sacred Padma Rangoli painted softly on the sanctum stone floor in front of the Chowki.
class PadmaRangoliPainter extends CustomPainter {
  const PadmaRangoliPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rx = size.width * 0.44;
    final ry = size.height * 0.42;
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 2.05, height: ry * 2.05),
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          rx,
          [
            const Color(0x33FFB300),
            const Color(0x00FFB300),
          ],
        ),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 2, height: ry * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.48),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 1.45, height: ry * 1.45),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..color = const Color(0xFFFF8A65).withValues(alpha: 0.4),
    );
    final petalPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFFFE082).withValues(alpha: 0.46);
    final fillPetal = Paint()..color = const Color(0x22FFCC80);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final tip = c + Offset(math.cos(a) * rx * 0.92, math.sin(a) * ry * 0.92);
      final n = Offset(-math.sin(a) * rx * 0.14, math.cos(a) * ry * 0.14);
      final mid = Offset.lerp(c, tip, 0.55)!;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..quadraticBezierTo((mid + n).dx, (mid + n).dy, tip.dx, tip.dy)
        ..quadraticBezierTo((mid - n).dx, (mid - n).dy, c.dx, c.dy);
      canvas.drawPath(path, fillPetal);
      canvas.drawPath(path, petalPaint);
    }
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 0.32, height: ry * 0.32),
      Paint()..color = const Color(0xFFD84315).withValues(alpha: 0.42),
    );
    canvas.drawOval(
      Rect.fromCenter(center: c, width: rx * 0.14, height: ry * 0.14),
      Paint()..color = const Color(0xFFFFE082).withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(PadmaRangoliPainter oldDelegate) => false;
}

/// Golden prana motes rising through the light.
class PranaDustPainter extends CustomPainter {
  PranaDustPainter(this.clock, {this.count = 38, this.intensity = 1.0}) : super(repaint: clock);

  final ValueListenable<double> clock;
  final int count;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final glow = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < count; i++) {
      final speed = 0.022 + mandirHash(i, 1) * 0.055;
      final phase = mandirHash(i, 2);
      final life = (t * speed + phase) % 1.0;
      final x = mandirHash(i) * size.width + math.sin(t * 0.7 + phase * 9) * 18;
      final y = size.height * (1.05 - life * 1.12);
      final r = 0.55 + mandirHash(i, 4) * 1.15;
      final twinkle = 0.5 + 0.5 * math.sin(t * 3 + i);
      final fade = math.sin(life * math.pi);
      final a = (0.78 * twinkle * fade * intensity).clamp(0.0, 1.0);
      glow.color = const Color(0xFFFFD27A).withValues(alpha: a * 0.32);
      canvas.drawCircle(Offset(x, y), r * 2.1, glow);
      glow.color = const Color(0xFFFFF3C4).withValues(alpha: a);
      canvas.drawCircle(Offset(x, y), r, glow);
    }
  }

  @override
  bool shouldRepaint(PranaDustPainter oldDelegate) =>
      oldDelegate.clock != clock || oldDelegate.count != count || oldDelegate.intensity != intensity;
}

/// Soft incense haze drifting across the sanctum — the “bhaktimay” air.
class SanctumHazePainter extends CustomPainter {
  SanctumHazePainter(this.clock, {this.intensity = 1.0}) : super(repaint: clock);

  final ValueListenable<double> clock;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final paint = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < 5; i++) {
      final phase = i * 1.37;
      final cx = size.width * (0.18 + 0.16 * i) + math.sin(t * 0.22 + phase) * size.width * 0.06;
      final cy = size.height * (0.42 + 0.08 * math.sin(t * 0.18 + phase * 0.7));
      final rx = size.width * (0.22 + mandirHash(i, 11) * 0.12);
      final ry = size.height * (0.10 + mandirHash(i, 12) * 0.06);
      final pulse = 0.75 + 0.25 * math.sin(t * 0.35 + phase);
      paint.shader = ui.Gradient.radial(
        Offset(cx, cy),
        rx,
        [
          const Color(0xFFFFE0B2).withValues(alpha: (0.07 * intensity * pulse).clamp(0.0, 0.14)),
          const Color(0xFFFFCC80).withValues(alpha: (0.03 * intensity * pulse).clamp(0.0, 0.08)),
          const Color(0x00FFCC80),
        ],
        const [0.0, 0.45, 1.0],
      );
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2), paint);
    }
  }

  @override
  bool shouldRepaint(SanctumHazePainter oldDelegate) =>
      oldDelegate.clock != clock || oldDelegate.intensity != intensity;
}

/// Dark mandap edges so the murti & lamp feel nested inside the garbhagriha.
class TempleDepthVignettePainter extends CustomPainter {
  const TempleDepthVignettePainter({this.strength = 1.0});

  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.srcOver
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.5, size.height * 0.38),
          size.longestSide * 0.78,
          [
            const Color(0x00000000),
            Color.fromRGBO(8, 2, 1, (0.18 * strength).clamp(0.0, 0.35)),
            Color.fromRGBO(4, 1, 0, (0.55 * strength).clamp(0.0, 0.72)),
          ],
          const [0.42, 0.72, 1.0],
        ),
    );
  }

  @override
  bool shouldRepaint(TempleDepthVignettePainter oldDelegate) => oldDelegate.strength != strength;
}

/// Slow marigold petal drift through the sanctum air.
class AmbientPetalDriftPainter extends CustomPainter {
  AmbientPetalDriftPainter(this.clock, {this.count = 10}) : super(repaint: clock);

  final ValueListenable<double> clock;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    for (var i = 0; i < count; i++) {
      final phase = mandirHash(i, 21);
      final life = (t * (0.018 + mandirHash(i, 22) * 0.02) + phase) % 1.0;
      final x = mandirHash(i, 23) * size.width + math.sin(t * 0.55 + phase * 8) * 22;
      final y = -20 + life * (size.height + 40);
      final rot = t * (0.4 + mandirHash(i, 24)) + phase * 6;
      final fade = math.sin(life * math.pi).clamp(0.0, 1.0);
      final s = 3.2 + mandirHash(i, 25) * 3.8;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rot);
      final petal = Path()
        ..moveTo(0, -s)
        ..quadraticBezierTo(s * 0.75, -s * 0.2, 0, s)
        ..quadraticBezierTo(-s * 0.75, -s * 0.2, 0, -s)
        ..close();
      canvas.drawPath(
        petal,
        Paint()..color = Color.lerp(const Color(0xFFFF8A65), const Color(0xFFFFD54F), mandirHash(i, 26))!
            .withValues(alpha: 0.22 * fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(AmbientPetalDriftPainter oldDelegate) =>
      oldDelegate.clock != clock || oldDelegate.count != count;
}

/// Soft gold shimmer sweeping across the Prabhavali arch.
class PrabhavaliShimmerPainter extends CustomPainter {
  PrabhavaliShimmerPainter(this.clock) : super(repaint: clock);

  final ValueListenable<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final sweep = (t * 0.12) % 1.0;
    final cx = size.width * (-0.2 + sweep * 1.4);
    final paint = Paint()
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.linear(
        Offset(cx - size.width * 0.12, 0),
        Offset(cx + size.width * 0.12, size.height),
        [
          const Color(0x00FFE082),
          const Color(0x55FFE082),
          const Color(0x00FFE082),
        ],
        const [0.0, 0.5, 1.0],
      );
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(PrabhavaliShimmerPainter oldDelegate) => oldDelegate.clock != clock;
}

// ═══════════════════════════════════════════════════════════════════════════
//  ARCH + DEITY PLANES
// ═══════════════════════════════════════════════════════════════════════════

/// Golden Prabhavali: flame-crowned arch on two pillars over a lotus base.
class PrabhavaliArchPainter extends CustomPainter {
  const PrabhavaliArchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final band = w * 0.075;
    final arch = Path()
      ..moveTo(w * 0.12, h * 0.82)
      ..lineTo(w * 0.12, h * 0.42)
      ..cubicTo(w * 0.12, h * 0.05, w * 0.88, h * 0.05, w * 0.88, h * 0.42)
      ..lineTo(w * 0.88, h * 0.82);
    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band
        ..shader = Brass.body(rect),
    );
    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * 0.18
        ..color = Brass.highlight.withValues(alpha: 0.6),
    );

    final metrics = arch.computeMetrics().first;
    final flame = Paint()..shader = Brass.body(rect, vertical: true);
    for (var d = 0.0; d < metrics.length; d += band * 0.9) {
      final tan = metrics.getTangentForOffset(d);
      if (tan == null) continue;
      final n = Offset(-tan.vector.dy, tan.vector.dx);
      final outward = (tan.position - Offset(w / 2, h * 0.45)).direction;
      final dir = (n.direction - outward).abs() < math.pi / 2 ? n : -n;
      final base = tan.position + dir * band * 0.5;
      final tip = base + dir * band * 0.9;
      final side = Offset(-dir.dy, dir.dx) * band * 0.32;
      canvas.drawPath(
        Path()
          ..moveTo((base + side).dx, (base + side).dy)
          ..quadraticBezierTo((tip + side * 0.6).dx, (tip + side * 0.6).dy, tip.dx, tip.dy)
          ..quadraticBezierTo((tip - side * 0.6).dx, (tip - side * 0.6).dy, (base - side).dx, (base - side).dy)
          ..close(),
        flame,
      );
    }

    final crown = Offset(w / 2, h * 0.13);
    canvas.drawCircle(crown, w * 0.07, Paint()..shader = Brass.dome(crown, w * 0.07));
    canvas.drawCircle(crown, w * 0.022, Paint()..color = const Color(0xFFB71C1C));

    final base = Rect.fromLTWH(w * 0.03, h * 0.82, w * 0.94, h * 0.16);
    for (var i = 0; i < 11; i++) {
      final cx = base.left + base.width * (i + 0.5) / 11;
      final petal = Path()
        ..moveTo(cx - base.width / 22, base.bottom)
        ..quadraticBezierTo(cx - base.width / 30, base.top + base.height * 0.15, cx, base.top)
        ..quadraticBezierTo(cx + base.width / 30, base.top + base.height * 0.15, cx + base.width / 22, base.bottom)
        ..close();
      canvas.drawPath(petal, Paint()..shader = Brass.body(base, vertical: true));
      canvas.drawPath(
        petal,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Brass.deep.withValues(alpha: 0.5),
      );
    }
    canvas.drawOval(Rect.fromLTWH(w * 0.08, h * 0.80, w * 0.84, h * 0.05), Paint()..shader = Brass.body(base));
  }

  @override
  bool shouldRepaint(PrabhavaliArchPainter oldDelegate) => false;
}

/// Golden Sinhasan with a red velvet gaddi and lion-paw scrolls.
class SinhasanPainter extends CustomPainter {
  const SinhasanPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    canvas.drawOval(
      Rect.fromLTWH(w * 0.02, h * 0.78, w * 0.96, h * 0.24),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    final plinth = Path()
      ..moveTo(w * 0.04, h * 0.92)
      ..lineTo(w * 0.96, h * 0.92)
      ..lineTo(w * 0.88, h * 0.42)
      ..lineTo(w * 0.12, h * 0.42)
      ..close();
    canvas.drawPath(plinth, Paint()..shader = Brass.body(rect));
    final trim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Brass.deep.withValues(alpha: 0.6);
    for (final f in const [0.56, 0.7, 0.84]) {
      canvas.drawLine(Offset(w * (0.1 - (f - 0.42) * 0.1), h * f), Offset(w * (0.9 + (f - 0.42) * 0.1), h * f), trim);
    }
    for (var i = 0; i < 7; i++) {
      final c = Offset(w * (0.2 + i * 0.1), h * 0.63);
      canvas.drawCircle(c, w * 0.014, Paint()..color = i.isEven ? const Color(0xFFC62828) : const Color(0xFF1B7A4A));
    }
    final gaddi = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.18, w * 0.72, h * 0.3),
      Radius.circular(h * 0.15),
    );
    canvas.drawRRect(
      gaddi,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE53935), Color(0xFF8E0E0E)],
        ).createShader(gaddi.outerRect),
    );
    canvas.drawRRect(
      gaddi,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Brass.gold,
    );
    for (final left in const [true, false]) {
      final x = left ? w * 0.06 : w * 0.94;
      final c = Offset(x, h * 0.5);
      canvas.drawCircle(c, h * 0.2, Paint()..shader = Brass.dome(c, h * 0.2));
      canvas.drawArc(Rect.fromCircle(center: c, radius: h * 0.12), left ? 0 : math.pi, math.pi * 1.4, false, trim);
    }
  }

  @override
  bool shouldRepaint(SinhasanPainter oldDelegate) => false;
}

// ═══════════════════════════════════════════════════════════════════════════
//  FLAME, DIYA, KALASH, GHEE
// ═══════════════════════════════════════════════════════════════════════════

/// Multi-layer living flame rooted at the bottom-centre of its box.
/// [intensity] 0 shows a smoking wick; [surge] briefly flares it.
class FlamePainter extends CustomPainter {
  FlamePainter({
    required this.clock,
    required this.intensity,
    this.surge,
    this.seed = 0,
    this.lean = 0,
    this.leanProvider,
  }) : super(repaint: Listenable.merge([clock, ?surge]));

  final ValueListenable<double> clock;
  final double intensity;
  final Animation<double>? surge;
  final int seed;

  /// -1..1: pushes the flame tip sideways, as when the lamp is moved.
  final double lean;

  /// Optional live air-velocity sampler overriding static [lean].
  final double Function()? leanProvider;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value + seed * 1.7;
    final boost = 1 + 0.18 * (surge?.value ?? 0);
    final k = intensity * boost;
    final base = Offset(size.width / 2, size.height * 0.96);

    if (intensity <= 0.01) {
      for (var i = 0; i < 6; i++) {
        final life = (t * 0.35 + i / 6) % 1.0;
        final p = base + Offset(math.sin(t * 2 + i) * 6 * life, -size.height * 0.8 * life);
        canvas.drawCircle(
          p,
          2 + life * 7,
          Paint()
            ..color = const Color(0xFFBDB6AA).withValues(alpha: 0.35 * (1 - life))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      return;
    }

    final flutter = 0.70 * math.sin(t * 4.2) + 0.30 * math.sin(t * 7.1 + 1.1);
    final flicker = 1 + 0.055 * flutter;
    final h = size.height * 0.78 * k.clamp(0.0, 1.6) * flicker;
    final w = size.width * 0.32 * (0.6 + 0.4 * k.clamp(0.0, 1.6)) * (1 - 0.04 * flutter);
    final draft = 0.20 * math.sin(t * 2.6) + 0.07 * math.sin(t * 4.9 + 0.6);
    final activeLean = (leanProvider?.call() ?? lean).clamp(-1.0, 1.0);
    final sway = w * (draft + activeLean * 1.15);

    final halo = base.translate(sway * 0.18, -h * 0.4);
    canvas.drawCircle(
      halo,
      h * 0.95,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(halo, h * 0.95, [
          const Color(0xFFFFA726).withValues(alpha: (0.36 + 0.022 * flutter) * k.clamp(0.0, 1.0)),
          const Color(0x00FF6F00),
        ]),
    );

    Path tongue(double scale) {
      final hh = h * scale;
      final ww = w * scale;
      final tip = base + Offset(sway * scale, -hh);
      return Path()
        ..moveTo(base.dx, base.dy)
        ..cubicTo(base.dx - ww, base.dy - hh * 0.15, tip.dx - ww * 0.55, tip.dy + hh * 0.45, tip.dx, tip.dy)
        ..cubicTo(tip.dx + ww * 0.55, tip.dy + hh * 0.45, base.dx + ww, base.dy - hh * 0.15, base.dx, base.dy)
        ..close();
    }

    final outer = tongue(1);
    canvas.drawPath(
      outer,
      Paint()
        ..shader = ui.Gradient.linear(
          base,
          base.translate(0, -h),
          const [Color(0xFFFF6F00), Color(0xFFFF9800), Color(0x00FF5722)],
          const [0, 0.58, 1],
        ),
    );
    canvas.drawPath(
      tongue(0.7),
      Paint()
        ..shader = ui.Gradient.linear(
          base,
          base.translate(0, -h * 0.7),
          const [Color(0xFFFFD54F), Color(0xFFFFEB3B), Color(0x00FFF59D)],
          const [0, 0.6, 1],
        ),
    );
    canvas.drawPath(
      tongue(0.38),
      Paint()
        ..shader = ui.Gradient.linear(
          base,
          base.translate(0, -h * 0.38),
          const [Color(0xFF90CAF9), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          const [0, 0.35, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(FlamePainter oldDelegate) =>
      oldDelegate.intensity != intensity ||
      oldDelegate.clock != clock ||
      oldDelegate.surge != surge ||
      oldDelegate.lean != lean;
}

/// Engraved brass akhand diya on a stand; [ghee] 0..1 fills the bowl.
class BrassDiyaPainter extends CustomPainter {
  const BrassDiyaPainter({this.ghee = 1});

  final double ghee;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final foot = Rect.fromLTWH(w * 0.32, h * 0.8, w * 0.36, h * 0.12);
    canvas.drawOval(foot, Paint()..shader = Brass.body(foot));
    canvas.drawRect(Rect.fromLTWH(w * 0.44, h * 0.58, w * 0.12, h * 0.26), Paint()..shader = Brass.body(rect));
    final bowl = Path()
      ..moveTo(w * 0.24, h * 0.25)
      ..quadraticBezierTo(w * 0.26, h * 0.62, w * 0.5, h * 0.62)
      ..quadraticBezierTo(w * 0.74, h * 0.62, w * 0.76, h * 0.25)
      ..close();
    canvas.drawPath(bowl, Paint()..shader = Brass.body(rect));
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Brass.deep.withValues(alpha: 0.55);
    for (var i = 0; i < 9; i++) {
      final x = w * (0.3 + i * 0.05);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, h * 0.42), width: w * 0.035, height: h * 0.09), band);
    }
    final rim = Rect.fromLTWH(w * 0.22, h * 0.19, w * 0.56, h * 0.12);
    canvas.drawOval(rim, Paint()..shader = Brass.body(rim));
    canvas.drawOval(
      rim.deflate(w * 0.025),
      Paint()
        ..shader = LinearGradient(
          colors: [
            Color.lerp(const Color(0xFF5A3A10), const Color(0xFFF2B630), ghee)!,
            Color.lerp(const Color(0xFF3A240A), const Color(0xFFFFD55A), ghee)!,
          ],
        ).createShader(rim),
    );
    canvas.drawRect(Rect.fromLTWH(w * 0.49, h * 0.12, w * 0.02, h * 0.13), Paint()..color = const Color(0xFFF5EBDD));
  }

  @override
  bool shouldRepaint(BrassDiyaPainter oldDelegate) => oldDelegate.ghee != ghee;
}

/// Brass lota-kalash with a long spout pointing left.
class KalashPainter extends CustomPainter {
  const KalashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final spout = Path()
      ..moveTo(w * 0.36, h * 0.52)
      ..quadraticBezierTo(w * 0.18, h * 0.42, w * 0.04, h * 0.18)
      ..lineTo(w * 0.1, h * 0.16)
      ..quadraticBezierTo(w * 0.24, h * 0.34, w * 0.38, h * 0.38)
      ..close();
    canvas.drawPath(spout, Paint()..shader = Brass.body(rect, vertical: true));
    final bodyC = Offset(w * 0.6, h * 0.58);
    canvas.drawOval(
      Rect.fromCenter(center: bodyC, width: w * 0.62, height: h * 0.62),
      Paint()..shader = Brass.body(rect),
    );
    canvas.drawRect(Rect.fromLTWH(w * 0.46, h * 0.16, w * 0.28, h * 0.16), Paint()..shader = Brass.body(rect));
    final mouth = Rect.fromLTWH(w * 0.38, h * 0.08, w * 0.44, h * 0.1);
    canvas.drawOval(mouth, Paint()..shader = Brass.body(mouth));
    canvas.drawOval(mouth.deflate(w * 0.03), Paint()..color = const Color(0xFFF2B630));
    final foot = Rect.fromLTWH(w * 0.44, h * 0.86, w * 0.32, h * 0.1);
    canvas.drawRect(foot, Paint()..shader = Brass.body(foot));
    final lotus = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Brass.deep.withValues(alpha: 0.6);
    canvas.drawArc(Rect.fromCenter(center: bodyC, width: w * 0.2, height: h * 0.2), math.pi, math.pi, false, lotus);
    canvas.drawLine(bodyC.translate(-w * 0.28, -h * 0.12), bodyC.translate(w * 0.28, -h * 0.12), lotus);
  }

  @override
  bool shouldRepaint(KalashPainter oldDelegate) => false;
}

/// Curved stream of molten ghee from [from] (spout) into [to] (diya bowl)
/// with glowing droplets. [flow] 0..1 fades the stream in and out.
class GheeStreamPainter extends CustomPainter {
  const GheeStreamPainter({required this.from, required this.to, required this.flow, required this.t});

  final Offset from;
  final Offset to;
  final double flow;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (flow <= 0.01) return;
    final ctrl = Offset(from.dx - (from.dx - to.dx) * 0.15, from.dy + (to.dy - from.dy) * 0.15);
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, to.dx, to.dy);
    final shader = ui.Gradient.linear(
      from,
      to,
      [
        const Color(0xFFFFE082).withValues(alpha: flow),
        const Color(0xFFFFB300).withValues(alpha: flow),
        const Color(0xFFFFD54F).withValues(alpha: flow * 0.9),
      ],
      const [0, 0.6, 1],
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 9 * flow
        ..color = const Color(0xFFFFC107).withValues(alpha: 0.35 * flow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.4 * flow
        ..shader = shader,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: 0.55 * flow),
    );

    Offset at(double s) {
      final u = 1 - s;
      return from * (u * u) + ctrl * (2 * u * s) + to * (s * s);
    }

    final drop = Paint();
    for (var i = 0; i < 9; i++) {
      final s = (t * 1.6 + i / 9) % 1.0;
      final p = at(s) + Offset(math.sin(t * 9 + i) * 2.5, 0);
      drop.color = const Color(0xFFFFD54F).withValues(alpha: 0.35 * flow);
      canvas.drawCircle(p, 4.5, drop);
      drop.color = const Color(0xFFFFF8E1).withValues(alpha: flow);
      canvas.drawCircle(p, 1.8, drop);
    }
    final splash = Paint()..color = const Color(0xFFFFE082).withValues(alpha: 0.7 * flow);
    for (var i = 0; i < 6; i++) {
      final life = (t * 2.2 + i / 6) % 1.0;
      final dir = (i.isEven ? -1 : 1) * (0.4 + mandirHash(i, 9) * 0.8);
      final p = to + Offset(dir * 14 * life, -10 * math.sin(life * math.pi));
      canvas.drawCircle(p, 1.6 * (1 - life), splash);
    }
  }

  @override
  bool shouldRepaint(GheeStreamPainter oldDelegate) =>
      oldDelegate.flow != flow || oldDelegate.t != t || oldDelegate.from != from || oldDelegate.to != to;
}

/// Brass dhoop stand with three agarbattis and drifting volumetric smoke.
class DhoopSmokePainter extends CustomPainter {
  DhoopSmokePainter(
    this.clock, {
    this.surge,
    this.lightRendering = false,
    this.drawSmoke = true,
  }) : super(repaint: Listenable.merge([clock, ?surge]));

  final ValueListenable<double> clock;
  final Animation<double>? surge;
  final bool lightRendering;
  final bool drawSmoke;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final boost = 1.0 + 0.85 * math.sin(math.pi * (surge?.value ?? 0));
    final w = size.width;
    final h = size.height;
    final holder = Rect.fromLTWH(w * 0.28, h * 0.88, w * 0.44, h * 0.1);
    canvas.drawOval(holder.shift(const Offset(0, 2)), Paint()..color = Colors.black.withValues(alpha: 0.35));
    canvas.drawOval(holder, Paint()..shader = Brass.body(holder));
    final sticks = [
      (Offset(w * 0.42, h * 0.9), -0.18),
      (Offset(w * 0.5, h * 0.9), 0.0),
      (Offset(w * 0.58, h * 0.9), 0.18),
    ];
    final stick = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF5D2E16);
    final smoke = Paint();
    if (!lightRendering) smoke.maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    for (var s = 0; s < sticks.length; s++) {
      final (root, lean) = sticks[s];
      final tip = root + Offset(math.sin(lean) * h * 0.32, -h * 0.32);
      canvas.drawLine(root, tip, stick);
      canvas.drawCircle(
        tip,
        2.3 * (0.9 + 0.35 * (boost - 1)),
        Paint()
          ..color = const Color(0xFFFF7043)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 + math.sin(t * 4 + s) + (boost - 1) * 3),
      );
      if (!drawSmoke) continue;
      if (lightRendering) {
        final bend = math.sin(t * 1.4 + s) * w * .15;
        final rise = h * .46;
        final wisp = Path()
          ..moveTo(tip.dx, tip.dy)
          ..relativeCubicTo(bend, -rise * .34, -bend, -rise * .62, bend, -rise);
        canvas.drawPath(
          wisp,
          smoke
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = const Color(0xFFEDE7DB).withValues(alpha: .18 * boost),
        );
        continue;
      }
      for (var i = 0; i < 14; i++) {
        final life = (t * 0.18 + i / 14 + s * 0.31) % 1.0;
        final rise = life * h * 0.64;
        final curl = math.sin(life * 7 + t * 0.9 + s * 2) * (6 + life * 22);
        final p = tip + Offset(curl, -rise);
        smoke.color = const Color(
          0xFFEDE7DB,
        ).withValues(alpha: (0.085 * boost * math.sin(life * math.pi)).clamp(0.0, 0.55));
        canvas.drawCircle(p, 4 + life * 16, smoke);
      }
    }
  }

  @override
  bool shouldRepaint(DhoopSmokePainter oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.surge != surge ||
      oldDelegate.lightRendering != lightRendering ||
      oldDelegate.drawSmoke != drawSmoke;
}

/// Perspective-sculpted rosewood & brass Pooja Chowki (`Vedika`) resting on
/// the Garbhagriha stone floor, leaving the temple floor and base lamps visible.
class AltarPainter extends CustomPainter {
  const AltarPainter({this.topFraction = 0.26});

  /// Share of the height taken by the chowki's top surface.
  final double topFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final topH = h * topFraction;
    const insetX = 0.06;
    const backInsetX = 0.13;
    const baseBottom = 0.78;

    // Grounded shadow beneath the chowki on the carved temple floor.
    canvas.drawOval(
      Rect.fromLTWH(w * 0.05, h * (baseBottom - 0.06), w * 0.90, h * 0.16),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.58)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Carved wooden legs anchored onto the stone floor.
    for (final fx in const [0.10, 0.84]) {
      final leg = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * fx, h * (baseBottom - 0.14), w * 0.06, h * 0.15),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        leg,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5A2D14), Color(0xFF281006)],
          ).createShader(leg.outerRect),
      );
      canvas.drawRRect(
        leg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Brass.gold.withValues(alpha: 0.65),
      );
    }

    // Chowki top surface: carved warm sandalwood-marble slab with inlaid brass
    // rim so every puja vessel sits unmistakably above the stone floor.
    final top = Path()
      ..moveTo(w * backInsetX, 0)
      ..lineTo(w * (1 - backInsetX), 0)
      ..lineTo(w * (1 - insetX), topH)
      ..lineTo(w * insetX, topH)
      ..close();
    canvas.drawPath(
      top,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9F713D), Color(0xFFDDBA84), Color(0xFFC59657)],
          stops: [0, 0.58, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, topH)),
    );
    canvas.drawPath(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Brass.light.withValues(alpha: 0.85),
    );
    final innerRim = Path()
      ..moveTo(w * (backInsetX + 0.03), topH * 0.14)
      ..lineTo(w * (1 - backInsetX - 0.03), topH * 0.14)
      ..lineTo(w * (1 - insetX - 0.035), topH * 0.86)
      ..lineTo(w * (insetX + 0.035), topH * 0.86)
      ..close();
    canvas.drawPath(
      innerRim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xFF5D2E14).withValues(alpha: 0.45),
    );
    // Warm diya glow pooling across the raised chowki surface.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.42, topH * 0.56), width: w * 0.56, height: topH * 0.82),
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(Offset(w * 0.42, topH * 0.56), w * 0.30, [
          const Color(0x4EFFB74D),
          const Color(0x00FFB74D),
        ]),
    );

    // Carved wooden front fascia of the chowki (stops above stone floor).
    final front = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * insetX, topH, w * (1 - insetX * 2), h * (baseBottom - 0.04) - topH),
      bottomLeft: const Radius.circular(10),
      bottomRight: const Radius.circular(10),
    );
    canvas.drawRRect(
      front,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4F2611), Color(0xFF2B1107)],
        ).createShader(front.outerRect),
    );
    final carve = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFFD9A54A).withValues(alpha: 0.36);
    final frontTop = topH + h * 0.04;
    final frontH = front.height - h * 0.08;
    for (var i = 0; i < 4; i++) {
      final panel = Rect.fromLTWH(w * (insetX + 0.02 + i * 0.215), frontTop, w * 0.19, frontH);
      canvas.drawRRect(RRect.fromRectAndRadius(panel, const Radius.circular(6)), carve);
      final c = panel.center;
      for (var p = 0; p < 8; p++) {
        final a = p * math.pi / 4;
        canvas.drawOval(
          Rect.fromCenter(
            center: c + Offset(math.cos(a), math.sin(a)) * panel.shortestSide * 0.18,
            width: panel.shortestSide * 0.16,
            height: panel.shortestSide * 0.16,
          ),
          carve,
        );
      }
    }

    final rail = Rect.fromLTWH(w * insetX, topH - 2.5, w * (1 - insetX * 2), 5);
    canvas.drawRRect(RRect.fromRectAndRadius(rail, const Radius.circular(2.5)), Paint()..shader = Brass.body(rail, vertical: true));

    // Embroidered crimson Banarasi Pooja Vastra draped across the center.
    final hem = topH + h * 0.13;
    final runner = Path()
      ..moveTo(w * 0.31, h * 0.01)
      ..lineTo(w * 0.69, h * 0.01)
      ..lineTo(w * 0.74, topH)
      ..lineTo(w * 0.74, hem);
    const scallops = 9;
    for (var i = scallops; i > 0; i--) {
      final x0 = w * (0.26 + 0.48 * i / scallops);
      final x1 = w * (0.26 + 0.48 * (i - 1) / scallops);
      runner.quadraticBezierTo((x0 + x1) / 2, hem + h * 0.055, x1, hem);
    }
    runner
      ..lineTo(w * 0.26, topH)
      ..close();
    canvas.drawPath(
      runner,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB71C1C), Color(0xFFD32F2F), Color(0xFF8E0E0E)],
          stops: [0, 0.45, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, hem + h * 0.06)),
    );
    canvas.drawPath(
      runner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = Brass.gold,
    );
    final zari = Paint()..color = Brass.light.withValues(alpha: 0.9);
    for (var i = 0; i < 12; i++) {
      canvas.drawCircle(Offset(w * (0.285 + i * 0.43 / 11), topH + h * 0.055), 1.6, zari);
    }
    for (var i = 0; i <= scallops; i++) {
      final x = w * (0.26 + 0.48 * i / scallops);
      final tassel = Offset(x, hem + h * 0.03);
      canvas.drawLine(
        Offset(x, hem),
        tassel,
        Paint()
          ..strokeWidth = 1
          ..color = Brass.gold,
      );
      canvas.drawCircle(tassel, 2.4, Paint()..shader = Brass.dome(tassel, 2.4));
    }
  }

  @override
  bool shouldRepaint(AltarPainter oldDelegate) => oldDelegate.topFraction != topFraction;
}

/// Fallback brass bhog thali (used only if the photo asset fails to load).
class NaivedyaPainter extends CustomPainter {
  const NaivedyaPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final plate = Rect.fromLTWH(0, h * 0.55, w, h * 0.42);
    canvas.drawOval(plate.shift(const Offset(0, 4)), Paint()..color = Colors.black.withValues(alpha: 0.35));
    canvas.drawOval(plate, Paint()..shader = Brass.body(plate));
    canvas.drawOval(plate.deflate(w * 0.06), Paint()..shader = Brass.body(plate, vertical: true));
    for (var i = 0; i < 3; i++) {
      final c = Offset(w * (0.28 + i * 0.22), h * 0.62);
      final r = w * 0.1;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.4),
            colors: const [Color(0xFFFFCC80), Color(0xFFF57C00), Color(0xFFB34700)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(NaivedyaPainter oldDelegate) => false;
}

/// Small brass jal patra (water cup) offered beside naivedya bhog.
class JalPatraPainter extends CustomPainter {
  const JalPatraPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cup = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.58),
      width: w * 0.72,
      height: h * 0.62,
    );
    // Soft contact shadow.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.92), width: w * 0.7, height: h * 0.12),
      Paint()..color = const Color(0xFF1A0A04).withValues(alpha: 0.35),
    );
    // Brass body.
    final body = Path()
      ..moveTo(cup.left + cup.width * 0.12, cup.top + cup.height * 0.18)
      ..lineTo(cup.left, cup.bottom - cup.height * 0.08)
      ..quadraticBezierTo(cup.center.dx, cup.bottom + cup.height * 0.06, cup.right, cup.bottom - cup.height * 0.08)
      ..lineTo(cup.right - cup.width * 0.12, cup.top + cup.height * 0.18)
      ..close();
    canvas.drawPath(body, Paint()..shader = Brass.body(cup, vertical: true));
    // Water surface.
    final water = Rect.fromCenter(
      center: Offset(cup.center.dx, cup.top + cup.height * 0.28),
      width: cup.width * 0.7,
      height: cup.height * 0.16,
    );
    canvas.drawOval(
      water,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.2, -0.3),
          colors: [Color(0xAAE3F2FD), Color(0xCC1565C0), Color(0xAA0D47A1)],
        ).createShader(water),
    );
    // Rim.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cup.center.dx, cup.top + cup.height * 0.16),
        width: cup.width * 0.78,
        height: cup.height * 0.14,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.045
        ..shader = Brass.body(cup),
    );
    // Specular highlight.
    canvas.drawOval(
      Rect.fromLTWH(cup.left + cup.width * 0.18, cup.top + cup.height * 0.34, cup.width * 0.12, cup.height * 0.28),
      Paint()..color = const Color(0x66FFF8E1),
    );
  }

  @override
  bool shouldRepaint(JalPatraPainter oldDelegate) => false;
}

/// Hand-beaten brass pooja thali seen from a slight height: thick rim,
/// beaded edge, embossed lotus well, kumkum and haldi katoris, akshata,
/// marigolds, a rose and a betel leaf. The lit diya sits on top as a widget.
class AartiThaliPainter extends CustomPainter {
  const AartiThaliPainter();

  /// Plate ellipse height / width.
  static const squash = 0.5;

  @override
  void paint(Canvas canvas, Size size) {
    final rx = size.width / 2;
    final ry = rx * squash;
    final thick = ry * 0.16;
    final c = Offset(rx, size.height - ry - thick);

    canvas.drawOval(
      Rect.fromCenter(center: c.translate(0, thick * 2.2), width: rx * 2.05, height: ry * 2.1),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    final top = Rect.fromCenter(center: c, width: rx * 2, height: ry * 2);
    final side = top.shift(Offset(0, thick));
    canvas.drawOval(
      side,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF5A3A0C), Color(0xFFB8862A), Color(0xFF6B4510), Color(0xFF3A2406)],
          stops: [0, 0.35, 0.7, 1],
        ).createShader(side),
    );

    canvas.drawOval(
      top,
      Paint()
        ..shader = SweepGradient(
          center: Alignment.center,
          colors: const [
            Color(0xFFFFE9A8),
            Color(0xFFB98328),
            Color(0xFFF7D27A),
            Color(0xFF8E6118),
            Color(0xFFFFE9A8),
            Color(0xFFA8761F),
            Color(0xFFF2C766),
            Color(0xFF7A5414),
            Color(0xFFFFE9A8),
          ],
        ).createShader(top),
    );

    final bead = rx * 0.032;
    for (var i = 0; i < 40; i++) {
      final a = i * math.pi * 2 / 40;
      final p = c + Offset(math.cos(a) * rx * 0.94, math.sin(a) * ry * 0.92);
      canvas.drawCircle(p, bead, Paint()..shader = Brass.dome(p, bead));
    }

    final well = Rect.fromCenter(center: c, width: rx * 1.62, height: ry * 1.56);
    canvas.drawOval(
      well,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.35),
          radius: 0.9,
          colors: const [Color(0xFFFFF0B8), Color(0xFFE2B33C), Color(0xFFA8761F), Color(0xFF6B4510)],
          stops: const [0, 0.35, 0.78, 1],
        ).createShader(well),
    );
    // Recessed lip: shadow on the far edge, light on the near edge.
    canvas.drawArc(
      well,
      math.pi * 1.05,
      math.pi * 0.9,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ry * 0.07
        ..color = const Color(0xFF4A2F0A).withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    canvas.drawArc(
      well,
      math.pi * 0.1,
      math.pi * 0.8,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ry * 0.04
        ..color = Brass.highlight.withValues(alpha: 0.7),
    );

    final engrave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = Brass.deep.withValues(alpha: 0.45);
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi * 2 / 16;
      final dir = Offset(math.cos(a), math.sin(a) * squash);
      final base = c + Offset(dir.dx * rx * 0.5, dir.dy * rx * 0.5);
      final tip = c + Offset(dir.dx * rx * 0.74, dir.dy * rx * 0.74);
      final n = Offset(-dir.dy, dir.dx) * rx * 0.07;
      final mid = Offset.lerp(base, tip, 0.5)!;
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo((mid + n).dx, (mid + n).dy, tip.dx, tip.dy)
          ..quadraticBezierTo((mid - n).dx, (mid - n).dy, base.dx, base.dy),
        engrave,
      );
    }

    canvas.drawArc(
      top.deflate(rx * 0.02),
      math.pi * 1.1,
      math.pi * 0.45,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = ry * 0.06
        ..color = Colors.white.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );

    _leaf(canvas, c + Offset(-rx * 0.42, ry * 0.18), rx * 0.3, -0.5);
    _katori(canvas, c + Offset(-rx * 0.5, -ry * 0.28), rx * 0.16, const Color(0xFFD50000), const Color(0xFF7F0000));
    _katori(canvas, c + Offset(rx * 0.5, -ry * 0.3), rx * 0.15, const Color(0xFFFFC400), const Color(0xFFE65100));
    final rice = c + Offset(rx * 0.46, ry * 0.3);
    for (var i = 0; i < 28; i++) {
      final a = mandirHash(i, 61) * math.pi * 2;
      final d = math.sqrt(mandirHash(i, 62));
      final p = rice + Offset(math.cos(a) * d * rx * 0.16, math.sin(a) * d * ry * 0.22 - (1 - d) * ry * 0.08);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a * 1.7);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 0.05, height: rx * 0.022),
        Paint()..color = Color.lerp(const Color(0xFFFFFDF2), const Color(0xFFE8DCC0), mandirHash(i, 63))!,
      );
      canvas.restore();
    }
    _marigold(canvas, c + Offset(-rx * 0.25, ry * 0.45), rx * 0.15);
    _marigold(canvas, c + Offset(rx * 0.12, ry * 0.55), rx * 0.12);
    _rose(canvas, c + Offset(-rx * 0.62, ry * 0.32), rx * 0.1);
  }

  static void _katori(Canvas canvas, Offset c, double r, Color powder, Color powderDark) {
    final body = Rect.fromCenter(center: c.translate(0, r * 0.35), width: r * 1.8, height: r * 1.1);
    canvas.drawOval(body.shift(Offset(0, r * 0.25)), Paint()..color = Colors.black.withValues(alpha: 0.3));
    canvas.drawArc(body, 0, math.pi, true, Paint()..shader = Brass.body(body));
    final rim = Rect.fromCenter(center: c.translate(0, r * 0.35), width: r * 1.8, height: r * 0.7);
    canvas.drawOval(rim, Paint()..shader = Brass.body(rim, vertical: true));
    final mound = Rect.fromCenter(center: c.translate(0, r * 0.25), width: r * 1.5, height: r * 0.75);
    canvas.drawOval(
      mound,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.5),
          colors: [Color.lerp(powder, Colors.white, 0.25)!, powder, powderDark],
          stops: const [0, 0.5, 1],
        ).createShader(mound),
    );
  }

  static void _marigold(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(c.translate(0, r * 0.2), r, Paint()..color = Colors.black.withValues(alpha: 0.25));
    const rings = [(16, 1.0), (12, 0.72), (8, 0.45)];
    for (final (n, scale) in rings) {
      for (var i = 0; i < n; i++) {
        final a = i * math.pi * 2 / n + scale;
        final p = c + Offset(math.cos(a), math.sin(a) * 0.8) * r * scale * 0.62;
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(a);
        final petal = Rect.fromCenter(center: Offset.zero, width: r * 0.55 * scale + r * 0.15, height: r * 0.34);
        canvas.drawOval(
          petal,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Color.lerp(const Color(0xFFE65100), const Color(0xFFFF8F00), scale)!,
                Color.lerp(const Color(0xFFFFB300), const Color(0xFFFFD54F), scale)!,
              ],
            ).createShader(petal),
        );
        canvas.restore();
      }
    }
    canvas.drawCircle(c, r * 0.16, Paint()..color = const Color(0xFFBF5600));
  }

  static void _rose(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF7F0019), Color(0xFFD81B60), Color(0xFF8E0E2E)],
          stops: [0, 0.6, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final swirl = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.12
      ..color = const Color(0xFF5A0012).withValues(alpha: 0.6);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * (0.3 + i * 0.22)), i * 1.9, math.pi * 1.2, false, swirl);
    }
  }

  static void _leaf(Canvas canvas, Offset c, double len, double angle) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    final leaf = Path()
      ..moveTo(-len / 2, 0)
      ..cubicTo(-len * 0.2, -len * 0.42, len * 0.3, -len * 0.3, len / 2, 0)
      ..cubicTo(len * 0.3, len * 0.3, -len * 0.2, len * 0.42, -len / 2, 0)
      ..close();
    canvas.drawPath(
      leaf,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF4CAF50)],
        ).createShader(Rect.fromCenter(center: Offset.zero, width: len, height: len * 0.6)),
    );
    canvas.drawLine(
      Offset(-len / 2, 0),
      Offset(len / 2, 0),
      Paint()
        ..strokeWidth = 0.8
        ..color = const Color(0xFFC5E1A5),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(AartiThaliPainter oldDelegate) => false;
}

/// One spark of the aarti light trail, born at [born] clock-seconds.
class AartiSpark {
  AartiSpark(this.position, this.born, this.seed);

  final Offset position;
  final double born;
  final int seed;
}

/// Fading golden sparks left along the thali's circular path.
class SparkTrailPainter extends CustomPainter {
  SparkTrailPainter({required this.clock, required this.sparks}) : super(repaint: clock);

  static const life = 1.2;

  final ValueListenable<double> clock;
  final List<AartiSpark> sparks;

  @override
  void paint(Canvas canvas, Size size) {
    final now = clock.value;
    final paint = Paint()..blendMode = BlendMode.plus;
    for (final s in sparks) {
      final age = (now - s.born) / life;
      if (age < 0 || age > 1) continue;
      final fade = 1 - age;
      final drift = Offset((mandirHash(s.seed, 1) - 0.5) * 18 * age, -14 * age);
      final p = s.position + drift;
      paint.color = const Color(0xFFFFB300).withValues(alpha: 0.3 * fade);
      canvas.drawCircle(p, 6 * fade + 1, paint);
      paint.color = const Color(0xFFFFF3C4).withValues(alpha: 0.9 * fade);
      canvas.drawCircle(p, 1.8 * fade + 0.4, paint);
    }
  }

  @override
  bool shouldRepaint(SparkTrailPainter oldDelegate) => true;
}

// ═══════════════════════════════════════════════════════════════════════════
//  PUSHPANJALI, BLESSINGS, SHANKH
// ═══════════════════════════════════════════════════════════════════════════

/// One independent shower burst spawned when Pushpanjali or Aarti complete fires.
class PetalWave {
  const PetalWave({required this.startedAt, required this.seed, required this.count});

  final double startedAt;
  final int seed;
  final int count;
}

/// Manages concurrent Pushpa Varsha waves so tapping Pushpanjali repeatedly
/// launches overlapping cascades without resetting or vanishing flowers mid-air.
class PushpanjaliController extends ChangeNotifier {
  PushpanjaliController(TickerProvider vsync) {
    _ticker = vsync.createTicker(_onTick);
  }

  static const double maxWaveLife = 10.6;

  late final Ticker _ticker;
  final List<PetalWave> waves = [];
  double _baseTime = 0;
  double _now = 0;
  int _seed = 1;
  bool _reducedMotion = false;

  double get now => _now;

  void setReducedMotion(bool value) {
    _reducedMotion = value;
    if (value && _ticker.isActive) {
      _ticker.stop();
      _baseTime = _now;
      waves.clear();
      notifyListeners();
    }
  }

  /// Launches a new flower shower while preserving earlier falling waves.
  void trigger({int count = 48}) {
    if (_reducedMotion) return;
    if (!_ticker.isActive) _baseTime = _now;
    if (waves.length >= 5) waves.removeAt(0);
    waves.add(PetalWave(startedAt: _now, seed: _seed++, count: count));
    if (!_ticker.isActive) _ticker.start();
    notifyListeners();
  }

  void _onTick(Duration elapsed) {
    _now = _baseTime + elapsed.inMicroseconds / 1000000.0;
    waves.removeWhere((w) => _now - w.startedAt >= maxWaveLife);
    if (waves.isEmpty) {
      _baseTime = _now;
      _ticker.stop();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Multi-wave Pushpa Varsha of real marigold, rose, mogra/jasmine blossoms,
/// velvet petals, and tulsi leaves drifting down and gently settling onto the pedestal.
class PetalRainPainter extends CustomPainter {
  PetalRainPainter(this.controller, {this.floorRatio = 0.78, this.windSampler})
    : super(repaint: controller);

  final PushpanjaliController controller;
  final double floorRatio;
  final Offset Function(double nx, double ny)? windSampler;

  @override
  void paint(Canvas canvas, Size size) {
    final waves = controller.waves;
    if (waves.isEmpty) return;
    final now = controller.now;

    for (final wave in waves) {
      final elapsed = now - wave.startedAt;
      if (elapsed <= 0) continue;
      for (var i = 0; i < wave.count; i++) {
        final id = wave.seed * 131 + i;
        final stagger = mandirHash(id, 31) * 1.15;
        final age = elapsed - stagger;
        if (age <= 0) continue;

        final kind = id % 10;
        final isFullFlower = kind <= 5;
        final fallTime = (isFullFlower ? 3.1 : 3.9) + mandirHash(id, 32) * 2.1;
        final restTime = 2.8 + mandirHash(id, 33) * 1.6;
        const fadeTime = 1.3;
        if (age >= fallTime + restTime + fadeTime) continue;

        final u = (age / fallTime).clamp(0.0, 1.0);
        final landRoll = mandirHash(id, 34);
        final landingNorm = landRoll < 0.30
            ? (0.58 + mandirHash(id, 35) * 0.11)
            : landRoll < 0.85
            ? (floorRatio - 0.04 + mandirHash(id, 35) * 0.13)
            : (0.88 + mandirHash(id, 35) * 0.09);

        final startY = -18.0 - mandirHash(id, 36) * 44.0;
        final landingY = size.height * landingNorm.clamp(0.55, 0.96);
        final easedY = Curves.easeOutCubic.transform(u);
        final y = ui.lerpDouble(startY, landingY, easedY)!;

        final x0 = (0.06 + mandirHash(id, 37) * 0.88) * size.width;
        final freq = 1.1 + mandirHash(id, 38) * 1.4;
        final swayAmp = (12.0 + mandirHash(id, 39) * 26.0) * (1.0 - u * 0.82);
        final driftX = (mandirHash(id, 40) - 0.5) * 24.0 * u;
        var x = x0 + math.sin(age * freq + id) * swayAmp + driftX;
        if (windSampler != null && u < 0.98 && size.width > 0 && size.height > 0) {
          final air = windSampler!((x / size.width).clamp(0.0, 1.0), (y / size.height).clamp(0.0, 1.0));
          x += air.dx * 34.0 * (1.0 - u * 0.7);
        }

        final activeAge = math.min(age, fallTime);
        final spin = mandirHash(id, 41) * math.pi * 2 + activeAge * (1.1 + mandirHash(id, 42) * 2.2) * (id.isEven ? 1 : -1);
        final flip = u >= 1.0 ? 0.68 : 0.42 + 0.58 * math.cos(activeAge * freq * 1.25 + id).abs();

        final fadeIn = (age / 0.18).clamp(0.0, 1.0);
        final fadeOut = age > (fallTime + restTime)
            ? (1.0 - (age - fallTime - restTime) / fadeTime).clamp(0.0, 1.0)
            : 1.0;
        final alpha = fadeIn * fadeOut;
        if (alpha <= 0.01) continue;

        final depthScale = 0.78 + mandirHash(id, 43) * 0.48;

        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(spin);
        canvas.scale(depthScale, depthScale * (isFullFlower ? (0.82 + 0.18 * flip) : flip));

        if (kind == 0 || kind == 1) {
          _drawMarigold(canvas, alpha, deepOrange: kind == 1);
        } else if (kind == 2 || kind == 3) {
          _drawRoseBlossom(canvas, alpha, deepRed: kind == 3);
        } else if (kind == 4 || kind == 5) {
          _drawJasmine(canvas, alpha);
        } else if (kind == 9) {
          _drawSacredLeaf(canvas, alpha);
        } else {
          _drawLoosePetal(canvas, alpha, rose: kind == 6 || kind == 7);
        }
        canvas.restore();
      }
    }
  }

  void _drawMarigold(Canvas canvas, double alpha, {required bool deepOrange}) {
    const r = 8.2;
    canvas.drawCircle(const Offset(0.8, 1.4), r * 0.95, Paint()..color = Colors.black.withValues(alpha: 0.20 * alpha));
    final outer = deepOrange ? const Color(0xFFFF6D00) : const Color(0xFFFFB300);
    final inner = deepOrange ? const Color(0xFFFF9100) : const Color(0xFFFFD54F);
    final pOuter = Paint()..color = outer.withValues(alpha: alpha);
    final pInner = Paint()..color = inner.withValues(alpha: alpha);
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi * 2 / 10;
      canvas.drawCircle(Offset(math.cos(a) * r * 0.48, math.sin(a) * r * 0.48), r * 0.42, pOuter);
    }
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi * 2 / 8 + 0.2;
      canvas.drawCircle(Offset(math.cos(a) * r * 0.24, math.sin(a) * r * 0.24), r * 0.32, pInner);
    }
    canvas.drawCircle(Offset.zero, r * 0.24, Paint()..color = const Color(0xFFBF360C).withValues(alpha: alpha));
  }

  void _drawRoseBlossom(Canvas canvas, double alpha, {required bool deepRed}) {
    const r = 8.5;
    canvas.drawCircle(const Offset(0.8, 1.4), r * 0.9, Paint()..color = Colors.black.withValues(alpha: 0.20 * alpha));
    final cOuter = deepRed ? const Color(0xFFD81B60) : const Color(0xFFFF5C8A);
    final cMid = deepRed ? const Color(0xFFAD1457) : const Color(0xFFE91E63);
    final cCore = deepRed ? const Color(0xFF6A082D) : const Color(0xFF880E4F);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi * 2 / 6;
      canvas.drawCircle(
        Offset(math.cos(a) * r * 0.44, math.sin(a) * r * 0.44),
        r * 0.50,
        Paint()..color = cOuter.withValues(alpha: alpha * 0.94),
      );
    }
    for (var i = 0; i < 5; i++) {
      final a = i * math.pi * 2 / 5 + 0.3;
      canvas.drawCircle(
        Offset(math.cos(a) * r * 0.22, math.sin(a) * r * 0.22),
        r * 0.36,
        Paint()..color = cMid.withValues(alpha: alpha),
      );
    }
    canvas.drawCircle(Offset.zero, r * 0.26, Paint()..color = cCore.withValues(alpha: alpha));
  }

  void _drawJasmine(Canvas canvas, double alpha) {
    const r = 6.8;
    canvas.drawCircle(const Offset(0.6, 1.1), r * 0.8, Paint()..color = Colors.black.withValues(alpha: 0.16 * alpha));
    final petalPaint = Paint()..color = const Color(0xFFFFFDF7).withValues(alpha: alpha * 0.96);
    for (var i = 0; i < 5; i++) {
      canvas.save();
      canvas.rotate(i * math.pi * 2 / 5);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, -r * 0.52), width: r * 0.48, height: r * 0.85), petalPaint);
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, r * 0.22, Paint()..color = const Color(0xFFFFC107).withValues(alpha: alpha));
  }

  void _drawSacredLeaf(Canvas canvas, double alpha) {
    const len = 11.5;
    final leaf = Path()
      ..moveTo(0, -len / 2)
      ..quadraticBezierTo(len * 0.44, -len * 0.05, 0, len / 2)
      ..quadraticBezierTo(-len * 0.44, -len * 0.05, 0, -len / 2)
      ..close();
    canvas.drawPath(
      leaf,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, -len / 2),
          const Offset(0, len / 2),
          [const Color(0xFF66BB6A).withValues(alpha: alpha), const Color(0xFF1B5E20).withValues(alpha: alpha)],
        ),
    );
    canvas.drawLine(
      const Offset(0, -len * 0.36),
      const Offset(0, len * 0.38),
      Paint()
        ..strokeWidth = 0.8
        ..color = const Color(0xFFA5D6A7).withValues(alpha: alpha * 0.8),
    );
  }

  void _drawLoosePetal(Canvas canvas, double alpha, {required bool rose}) {
    final len = rose ? 10.5 : 8.8;
    final petal = Path()
      ..moveTo(0, len * 0.45)
      ..cubicTo(len * 0.62, len * 0.12, len * 0.52, -len * 0.46, 0.8, -len * 0.40)
      ..quadraticBezierTo(0, -len * 0.26, -0.8, -len * 0.40)
      ..cubicTo(-len * 0.52, -len * 0.46, -len * 0.62, len * 0.12, 0, len * 0.45)
      ..close();
    canvas.drawPath(
      petal,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, -len / 2),
          Offset(0, len / 2),
          rose
              ? [const Color(0xFFFF6E8D).withValues(alpha: alpha), const Color(0xFFA80E2E).withValues(alpha: alpha)]
              : [const Color(0xFFFFD54F).withValues(alpha: alpha), const Color(0xFFFF8F00).withValues(alpha: alpha)],
        ),
    );
  }

  @override
  bool shouldRepaint(PetalRainPainter oldDelegate) =>
      oldDelegate.controller != controller || oldDelegate.floorRatio != floorRatio;
}

/// Marigold-and-rose mala that drops onto the murti's shoulders as
/// [progress] runs 0 → 1. Painted in the murti's own box.
class GarlandPainter extends CustomPainter {
  const GarlandPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final a = Offset(size.width * 0.24, size.height * 0.3);
    final b = Offset(size.width * 0.76, size.height * 0.3);
    final low = Offset(size.width * 0.5, size.height * 0.78);
    const beads = 30;
    final r = size.width * 0.034;
    for (var i = 0; i <= beads; i++) {
      final s = i / beads;
      final reveal = ((progress * 1.4) - (s - 0.5).abs() * 0.8).clamp(0.0, 1.0);
      if (reveal <= 0) continue;
      final u = 1 - s;
      final ctrl = Offset(size.width / 2, low.dy * 1.12);
      final p = a * (u * u) + ctrl * (2 * u * s) + b * (s * s);
      final pos = p.translate(0, -(1 - Curves.easeOutBack.transform(reveal)) * 30);
      final rose = i % 5 == 2;
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: rose
                ? const [Color(0xFFFF6B81), Color(0xFFB0102E)]
                : (i.isEven
                      ? const [Color(0xFFFFE082), Color(0xFFFF8F00)]
                      : const [Color(0xFFFFB74D), Color(0xFFE65100)]),
          ).createShader(Rect.fromCircle(center: pos, radius: r)),
      );
      final ruffle = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = Colors.black.withValues(alpha: 0.18);
      canvas.drawCircle(pos, r * 0.55, ruffle);
    }
    if (progress > 0.7) {
      final tassel = (progress - 0.7) / 0.3;
      final top = Offset(size.width / 2, low.dy * 0.98);
      for (var i = 0; i < 3; i++) {
        final p = top.translate(0, r * 2 * (i + 1) * tassel);
        canvas.drawCircle(p, r * 0.9, Paint()..color = i == 1 ? const Color(0xFFB0102E) : const Color(0xFFFFA000));
      }
    }
  }

  @override
  bool shouldRepaint(GarlandPainter oldDelegate) => oldDelegate.progress != progress;
}

/// Golden blessing particles rising from the Sinhasan feet.
class BlessingParticlesPainter extends CustomPainter {
  BlessingParticlesPainter({
    required this.progress,
    required this.origin,
    required this.spread,
    this.count = 44,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Offset origin;
  final double spread;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value;
    if (p <= 0 || p >= 1) return;
    final paint = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < count; i++) {
      final delay = mandirHash(i, 51) * 0.35;
      final local = ((p - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final x = origin.dx + (mandirHash(i, 52) - 0.5) * spread + math.sin(local * 6 + i) * 10;
      final y = origin.dy - Curves.easeOut.transform(local) * size.height * (0.25 + mandirHash(i, 53) * 0.2);
      final fade = math.sin(local * math.pi);
      final r = 1.2 + mandirHash(i, 54) * 2.4;
      paint.color = const Color(0xFFFFC107).withValues(alpha: 0.3 * fade);
      canvas.drawCircle(Offset(x, y), r * 3, paint);
      paint.color = const Color(0xFFFFF8E1).withValues(alpha: 0.95 * fade);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(BlessingParticlesPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.origin != origin ||
      oldDelegate.count != count;
}

/// Soft golden flash on the deity's feet at the moment of Charan Sparsh contact.
class CharanContactGlowPainter extends CustomPainter {
  CharanContactGlowPainter({required this.progress, required this.feet}) : super(repaint: progress);

  final Animation<double> progress;
  final Rect feet;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value;
    if (p < 0.32 || p > 0.78) return;
    final local = ((p - 0.32) / 0.46).clamp(0.0, 1.0);
    final pulse = math.sin(local * math.pi);
    if (pulse <= 0.01) return;

    // Glow sits on the charan surface (upper feet hotspot), matching fingertip contact.
    final center = Offset(feet.center.dx, feet.top + feet.height * 0.28);
    final glow = Paint()
      ..blendMode = BlendMode.plus
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, feet.width * 0.18);
    glow.color = const Color(0xFFFFC107).withValues(alpha: 0.45 * pulse);
    canvas.drawOval(
      Rect.fromCenter(center: center, width: feet.width * 1.15, height: feet.height * 0.85),
      glow,
    );
    glow
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, feet.width * 0.06)
      ..color = const Color(0xFFFFF8E1).withValues(alpha: 0.7 * pulse);
    canvas.drawOval(
      Rect.fromCenter(center: center, width: feet.width * 0.72, height: feet.height * 0.48),
      glow,
    );

    // Tiny kumkum spark at peak contact.
    if (pulse > 0.55) {
      final spark = ((pulse - 0.55) / 0.45).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        feet.width * 0.045 * spark,
        Paint()..color = const Color(0xFFE53935).withValues(alpha: 0.85 * spark),
      );
    }
  }

  @override
  bool shouldRepaint(CharanContactGlowPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.feet != feet;
}

/// Quiet daily residual: soft kumkum marks on the charan after sparsh.
class CharanBlessingMarkPainter extends CustomPainter {
  const CharanBlessingMarkPainter({required this.feet, required this.visible});

  final Rect feet;
  final bool visible;

  @override
  void paint(Canvas canvas, Size size) {
    if (!visible) return;
    final paint = Paint()..color = const Color(0xFFD32F2F).withValues(alpha: 0.72);
    final y = feet.center.dy - feet.height * 0.05;
    canvas.drawCircle(Offset(feet.left + feet.width * 0.32, y), feet.width * 0.035, paint);
    canvas.drawCircle(Offset(feet.left + feet.width * 0.68, y), feet.width * 0.035, paint);
    canvas.drawCircle(
      Offset(feet.center.dx, y - feet.height * 0.08),
      feet.width * 0.022,
      Paint()..color = const Color(0xFFFFC107).withValues(alpha: 0.55),
    );
  }

  @override
  bool shouldRepaint(CharanBlessingMarkPainter oldDelegate) =>
      oldDelegate.visible != visible || oldDelegate.feet != feet;
}

/// Expanding golden rings: Shankh naad from the sanctum, or a bell's ring.
class SoundRipplePainter extends CustomPainter {
  SoundRipplePainter({
    required this.progress,
    required this.center,
    required this.maxRadius,
    this.rings = 5,
    this.squash = 1.0,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Offset center;
  final double maxRadius;
  final int rings;

  /// Vertical squash of each ring (1 = circle).
  final double squash;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value;
    if (p <= 0 || p >= 1) return;
    for (var i = 0; i < rings; i++) {
      final local = ((p - i * 0.12) / 0.6).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final r = Curves.easeOutCubic.transform(local) * maxRadius;
      final fade = 1 - local;
      final rect = Rect.fromCenter(center: center, width: r * 2, height: r * 2 * squash);
      canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6 * fade + 1
          ..color = const Color(0xFFFFC75A).withValues(alpha: 0.35 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * fade + 0.4
          ..color = const Color(0xFFFFF3C4).withValues(alpha: 0.85 * fade),
      );
    }
    if (p < 0.25) {
      final flash = 1 - p / 0.25;
      canvas.drawCircle(
        center,
        maxRadius * 0.18,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(center, maxRadius * 0.18, [
            const Color(0xFFFFE9B0).withValues(alpha: 0.5 * flash),
            const Color(0x00FFE9B0),
          ]),
      );
    }
  }

  @override
  bool shouldRepaint(SoundRipplePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.center != center || oldDelegate.maxRadius != maxRadius;
}

// ═══════════════════════════════════════════════════════════════════════════
//  OUTER PLANE: PILLARS, TORAN, BELLS
// ═══════════════════════════════════════════════════════════════════════════

/// Carved sandstone temple pillar.
class TemplePillarPainter extends CustomPainter {
  const TemplePillarPainter({required this.left});

  final bool left;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: left ? Alignment.centerLeft : Alignment.centerRight,
          end: left ? Alignment.centerRight : Alignment.centerLeft,
          colors: const [Color(0xFF3A2414), Color(0xFFB98A5A), Color(0xFF8A6038), Color(0xFF2A180C)],
          stops: const [0, 0.45, 0.75, 1],
        ).createShader(rect),
    );
    final carve = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFF2A180C).withValues(alpha: 0.55);
    final hi = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFFF2CF95).withValues(alpha: 0.35);
    for (var y = h * 0.04; y < h; y += h * 0.09) {
      canvas.drawLine(Offset(0, y), Offset(w, y), carve);
      canvas.drawLine(Offset(0, y + 2), Offset(w, y + 2), hi);
      final c = Offset(w / 2, y + h * 0.045);
      final r = w * 0.22;
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        canvas.drawOval(
          Rect.fromCenter(center: c + Offset(math.cos(a), math.sin(a)) * r * 0.6, width: r * 0.7, height: r * 0.7),
          carve,
        );
      }
    }
    final edge = Paint()
      ..shader = LinearGradient(
        begin: left ? Alignment.centerRight : Alignment.centerLeft,
        end: left ? Alignment.centerLeft : Alignment.centerRight,
        colors: [Colors.black.withValues(alpha: 0.5), Colors.transparent],
      ).createShader(Rect.fromLTWH(left ? w * 0.8 : 0, 0, w * 0.2, h));
    canvas.drawRect(Rect.fromLTWH(left ? w * 0.8 : 0, 0, w * 0.2, h), edge);
  }

  @override
  bool shouldRepaint(TemplePillarPainter oldDelegate) => oldDelegate.left != left;
}

/// Festive marigold toran with mango leaves, swaying in the breeze.
class ToranPainter extends CustomPainter {
  ToranPainter(this.clock) : super(repaint: clock);

  final ValueListenable<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final w = size.width;
    final h = size.height;
    // Sculpted brass & rosewood temple lintel beam anchoring the toran and bells.
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.14, w, h * 0.12),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    final beam = Rect.fromLTWH(0, 0, w, h * 0.20);
    canvas.drawRect(
      beam,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A200C), Color(0xFF8A541C), Color(0xFFD9A441)],
          stops: [0, 0.72, 1],
        ).createShader(beam),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.17, w, h * 0.045),
      Paint()..shader = Brass.body(Rect.fromLTWH(0, h * 0.17, w, h * 0.045), vertical: true),
    );
    const swags = 5;
    final bead = h * 0.085;
    for (var s = 0; s < swags; s++) {
      final x0 = w * s / swags;
      final x1 = w * (s + 1) / swags;
      for (var i = 0; i <= 9; i++) {
        final u = i / 9;
        final x = x0 + (x1 - x0) * u;
        final sag = math.sin(u * math.pi) * h * 0.32;
        final p = Offset(x + math.sin(t * 1.2 + s) * 1.5, h * 0.21 + sag);
        canvas.drawCircle(
          p,
          bead,
          Paint()
            ..shader = RadialGradient(
              colors: (i + s).isEven
                  ? const [Color(0xFFFFE082), Color(0xFFFF8F00)]
                  : const [Color(0xFFFFB74D), Color(0xFFE65100)],
            ).createShader(Rect.fromCircle(center: p, radius: bead)),
        );
      }
      final hang = Offset((x0 + x1) / 2, h * 0.5);
      final swing = math.sin(t * 1.6 + s * 1.3) * 0.12;
      canvas.save();
      canvas.translate(hang.dx, hang.dy);
      canvas.rotate(swing);
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(0, bead * 1.6 * i),
          bead * 0.8,
          Paint()..color = i.isEven ? const Color(0xFFFFA000) : const Color(0xFFD32F2F),
        );
      }
      final leafTop = bead * 4;
      final leafLen = bead * 3.6;
      final leaf = Path()
        ..moveTo(0, leafTop)
        ..quadraticBezierTo(bead * 0.9, leafTop + leafLen * 0.45, 0, leafTop + leafLen)
        ..quadraticBezierTo(-bead * 0.9, leafTop + leafLen * 0.45, 0, leafTop)
        ..close();
      canvas.drawPath(
        leaf,
        Paint()
          ..shader = ui.Gradient.linear(Offset(-bead, leafTop), Offset(bead, leafTop + leafLen), const [
            Color(0xFF43A047),
            Color(0xFF1B5E20),
          ]),
      );
      canvas.drawLine(
        Offset(0, leafTop),
        Offset(0, leafTop + leafLen),
        Paint()
          ..strokeWidth = 0.7
          ..color = const Color(0xFFA5D6A7).withValues(alpha: 0.7),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ToranPainter oldDelegate) => oldDelegate.clock != clock;
}

/// Brass temple ghanta on a short chain; pivots at the top-centre.
class TempleBellPainter extends CustomPainter {
  const TempleBellPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final chain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05
      ..shader = Brass.body(rect);
    for (var i = 0; i < 4; i++) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(w / 2, h * (0.05 + i * 0.075)), width: w * 0.14, height: h * 0.085),
        chain,
      );
    }
    final bell = Path()
      ..moveTo(w * 0.42, h * 0.36)
      ..quadraticBezierTo(w * 0.24, h * 0.4, w * 0.24, h * 0.62)
      ..quadraticBezierTo(w * 0.22, h * 0.78, w * 0.08, h * 0.86)
      ..lineTo(w * 0.92, h * 0.86)
      ..quadraticBezierTo(w * 0.78, h * 0.78, w * 0.76, h * 0.62)
      ..quadraticBezierTo(w * 0.76, h * 0.4, w * 0.58, h * 0.36)
      ..close();
    canvas.drawPath(bell, Paint()..shader = Brass.body(rect));
    final band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Brass.deep.withValues(alpha: 0.55);
    canvas.drawLine(Offset(w * 0.25, h * 0.52), Offset(w * 0.75, h * 0.52), band);
    canvas.drawLine(Offset(w * 0.2, h * 0.76), Offset(w * 0.8, h * 0.76), band);
    final lip = Rect.fromLTWH(w * 0.06, h * 0.83, w * 0.88, h * 0.06);
    canvas.drawOval(lip, Paint()..shader = Brass.body(lip));
    final clapper = Offset(w / 2, h * 0.93);
    canvas.drawCircle(clapper, w * 0.07, Paint()..shader = Brass.dome(clapper, w * 0.07));
  }

  @override
  bool shouldRepaint(TempleBellPainter oldDelegate) => false;
}

// ═══════════════════════════════════════════════════════════════════════════
//  SEVA RAIL ICONS
// ═══════════════════════════════════════════════════════════════════════════

enum SevaIcon { ghee, aarti, pushpanjali, ghanta, shankh, water, milk, incense, charan, naivedya, changeDeity }

/// Gold line-and-fill ritual glyphs for the seva medallions.
class SevaIconPainter extends CustomPainter {
  const SevaIconPainter(this.icon);

  final SevaIcon icon;

  static const _flameColors = [Color(0xFFFFF59D), Color(0xFFFF9800), Color(0xFFE65100)];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Offset.zero & size;
    final gold = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF1C1), Color(0xFFE2B33C), Color(0xFFB07A1E)],
      ).createShader(rect);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.065
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = gold.shader;

    switch (icon) {
      case SevaIcon.ghee:
        final body = Path()
          ..moveTo(s * 0.44, s * 0.3)
          ..cubicTo(s * 0.2, s * 0.38, s * 0.22, s * 0.86, s * 0.58, s * 0.86)
          ..cubicTo(s * 0.94, s * 0.86, s * 0.96, s * 0.38, s * 0.72, s * 0.3)
          ..close();
        canvas.drawPath(body, gold);
        canvas.drawLine(Offset(s * 0.4, s * 0.24), Offset(s * 0.76, s * 0.24), line);
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.34, s * 0.56)
            ..quadraticBezierTo(s * 0.2, s * 0.5, s * 0.1, s * 0.34),
          line,
        );
        _drop(canvas, Offset(s * 0.1, s * 0.56), s * 0.09, const Color(0xFFFFC107));
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s * 0.58, s * 0.6), width: s * 0.22, height: s * 0.14),
          math.pi,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.03
            ..color = const Color(0xFF7A5414),
        );
      case SevaIcon.aarti:
        final plate = Rect.fromCenter(center: Offset(s * 0.5, s * 0.74), width: s * 0.86, height: s * 0.3);
        canvas.drawOval(plate, gold);
        canvas.drawOval(
          plate.deflate(s * 0.06),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.025
            ..color = const Color(0xFF7A5414),
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(s * 0.5, s * 0.6), width: s * 0.32, height: s * 0.2),
          0,
          math.pi,
          true,
          gold,
        );
        _flame(canvas, Offset(s * 0.5, s * 0.58), s * 0.4, s * 0.2);
      case SevaIcon.pushpanjali:
        final c = Offset(s * 0.5, s * 0.58);
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + i * math.pi * 2 / 5;
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(a + math.pi / 2);
          final petal = Rect.fromCenter(center: Offset(0, -s * 0.16), width: s * 0.2, height: s * 0.3);
          canvas.drawOval(
            petal,
            Paint()
              ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFD54F), Color(0xFFFF8F00)],
              ).createShader(petal),
          );
          canvas.restore();
        }
        canvas.drawCircle(c, s * 0.08, Paint()..color = const Color(0xFFB34700));
        for (final (o, r) in [
          (Offset(s * 0.16, s * 0.18), 0.06),
          (Offset(s * 0.84, s * 0.12), 0.05),
          (Offset(s * 0.78, s * 0.3), 0.04),
        ]) {
          _drop(canvas, o, s * r, const Color(0xFFFF5C7A));
        }
      case SevaIcon.ghanta:
        canvas.drawCircle(Offset(s * 0.5, s * 0.14), s * 0.06, line);
        final bell = Path()
          ..moveTo(s * 0.42, s * 0.22)
          ..quadraticBezierTo(s * 0.28, s * 0.26, s * 0.28, s * 0.5)
          ..quadraticBezierTo(s * 0.26, s * 0.66, s * 0.16, s * 0.72)
          ..lineTo(s * 0.84, s * 0.72)
          ..quadraticBezierTo(s * 0.74, s * 0.66, s * 0.72, s * 0.5)
          ..quadraticBezierTo(s * 0.72, s * 0.26, s * 0.58, s * 0.22)
          ..close();
        canvas.drawPath(bell, gold);
        canvas.drawCircle(Offset(s * 0.5, s * 0.8), s * 0.07, gold);
        for (final dir in const [-1.0, 1.0]) {
          for (var i = 0; i < 2; i++) {
            final r = s * (0.12 + i * 0.1);
            canvas.drawArc(
              Rect.fromCircle(center: Offset(s * 0.5 + dir * s * 0.34, s * 0.5), radius: r),
              dir > 0 ? -0.6 : math.pi - 0.6,
              1.2,
              false,
              line..strokeWidth = s * 0.045,
            );
          }
        }
      case SevaIcon.shankh:
        final shell = Path()
          ..moveTo(s * 0.12, s * 0.62)
          ..cubicTo(s * 0.1, s * 0.3, s * 0.5, s * 0.16, s * 0.68, s * 0.34)
          ..cubicTo(s * 0.8, s * 0.46, s * 0.72, s * 0.7, s * 0.5, s * 0.74)
          ..quadraticBezierTo(s * 0.3, s * 0.78, s * 0.12, s * 0.62)
          ..close();
        canvas.drawPath(
          shell,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFFDF5), Color(0xFFF3DDB8), Color(0xFFD6B47E)],
            ).createShader(rect),
        );
        final spiral = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.035
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFB07A1E);
        for (var i = 0; i < 3; i++) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset(s * 0.48, s * 0.5), radius: s * (0.06 + i * 0.07)),
            -math.pi * 0.2 + i,
            math.pi * 1.1,
            false,
            spiral,
          );
        }
        canvas.drawPath(shell, line..strokeWidth = s * 0.04);
        for (var i = 0; i < 2; i++) {
          canvas.drawArc(
            Rect.fromCircle(center: Offset(s * 0.72, s * 0.5), radius: s * (0.16 + i * 0.1)),
            -0.5,
            1.0,
            false,
            line..strokeWidth = s * 0.045,
          );
        }
      case SevaIcon.water:
      case SevaIcon.milk:
        final drop = Path()
          ..moveTo(s * .5, s * .08)
          ..cubicTo(s * .43, s * .32, s * .18, s * .49, s * .22, s * .68)
          ..cubicTo(s * .28, s * .99, s * .76, s * .96, s * .78, s * .68)
          ..cubicTo(s * .8, s * .52, s * .57, s * .31, s * .5, s * .08);
        canvas.drawPath(
          drop,
          Paint()..color = icon == SevaIcon.milk ? const Color(0xFFFFF3D6) : const Color(0xFF91CFDF),
        );
        canvas.drawArc(
          Rect.fromLTWH(s * .32, s * .52, s * .22, s * .23),
          1.7,
          1.6,
          false,
          line..strokeWidth = s * .045,
        );
      case SevaIcon.incense:
        canvas.drawLine(Offset(s * .43, s * .8), Offset(s * .24, s * .22), line);
        canvas.drawLine(Offset(s * .55, s * .8), Offset(s * .61, s * .13), line);
        canvas.drawOval(Rect.fromLTWH(s * .18, s * .76, s * .65, s * .16), gold);
      case SevaIcon.charan:
        for (final (dx, dy, mirror) in [(0.32, 0.56, -1.0), (0.66, 0.44, 1.0)]) {
          final c = Offset(s * dx, s * dy);
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(mirror * 0.12);
          canvas.drawOval(Rect.fromCenter(center: Offset(0, s * 0.08), width: s * 0.2, height: s * 0.36), gold);
          for (var t = 0; t < 5; t++) {
            final tx = (t - 2) * s * 0.05 * mirror;
            final ty = -s * 0.15 - (2 - (t - 2).abs()) * s * 0.025;
            canvas.drawCircle(Offset(tx, ty), s * (t == (mirror > 0 ? 0 : 4) ? 0.04 : 0.03), gold);
          }
          canvas.restore();
        }
        canvas.drawCircle(Offset(s * 0.5, s * 0.14), s * 0.04, Paint()..color = const Color(0xFFFF1744));
      case SevaIcon.naivedya:
        final plate = Rect.fromCenter(center: Offset(s * 0.5, s * 0.76), width: s * 0.9, height: s * 0.26);
        canvas.drawOval(plate, gold);
        final modak = Path()
          ..moveTo(s * 0.42, s * 0.2)
          ..cubicTo(s * 0.48, s * 0.36, s * 0.66, s * 0.48, s * 0.6, s * 0.72)
          ..lineTo(s * 0.24, s * 0.72)
          ..cubicTo(s * 0.18, s * 0.48, s * 0.36, s * 0.36, s * 0.42, s * 0.2)
          ..close();
        canvas.drawPath(modak, Paint()..color = const Color(0xFFFFF8E7));
        final ridge = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.025
          ..color = const Color(0xFFC9A877);
        for (var r = -1; r <= 1; r++) {
          canvas.drawLine(Offset(s * 0.42, s * 0.24), Offset(s * (0.42 + r * 0.1), s * 0.7), ridge);
        }
        final ladoo = Offset(s * 0.72, s * 0.6);
        canvas.drawCircle(
          ladoo,
          s * 0.13,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.3, -0.4),
              colors: [Color(0xFFFFCC80), Color(0xFFF57C00), Color(0xFFB34700)],
            ).createShader(Rect.fromCircle(center: ladoo, radius: s * 0.13)),
        );
      case SevaIcon.changeDeity:
        final shikhara = Path()
          ..moveTo(s * 0.37, s * 0.68)
          ..quadraticBezierTo(s * 0.38, s * 0.44, s * 0.5, s * 0.3)
          ..quadraticBezierTo(s * 0.62, s * 0.44, s * 0.63, s * 0.68)
          ..close();
        canvas.drawPath(shikhara, gold);
        canvas.drawRect(Rect.fromLTRB(s * 0.33, s * 0.67, s * 0.67, s * 0.73), gold);
        canvas.drawLine(Offset(s * 0.5, s * 0.3), Offset(s * 0.5, s * 0.2), line..strokeWidth = s * 0.04);
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.5, s * 0.2)
            ..lineTo(s * 0.6, s * 0.23)
            ..lineTo(s * 0.5, s * 0.26)
            ..close(),
          Paint()..color = const Color(0xFFFF6D00),
        );
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.5, s * 0.48)
            ..quadraticBezierTo(s * 0.55, s * 0.56, s * 0.5, s * 0.67)
            ..quadraticBezierTo(s * 0.45, s * 0.56, s * 0.5, s * 0.48)
            ..close(),
          Paint()..color = const Color(0xFF7A1E05),
        );
        final c = Offset(s * 0.5, s * 0.5);
        final r = s * 0.44;
        final arrow = line..strokeWidth = s * 0.06;
        for (final start in const [-2.7, 0.44]) {
          const sweep = 2.0;
          canvas.drawArc(Rect.fromCircle(center: c, radius: r), start, sweep, false, arrow);
          final end = start + sweep;
          final tip = c + Offset(math.cos(end), math.sin(end)) * r;
          final dir = Offset(-math.sin(end), math.cos(end));
          final side = Offset(-dir.dy, dir.dx);
          final back = tip - dir * (s * 0.14);
          canvas.drawLine(tip, back + side * (s * 0.08), arrow);
          canvas.drawLine(tip, back - side * (s * 0.08), arrow);
        }
    }
  }

  static void _flame(Canvas canvas, Offset base, double h, double w) {
    final tip = base.translate(0, -h);
    final path = Path()
      ..moveTo(base.dx, base.dy)
      ..cubicTo(base.dx - w, base.dy - h * 0.2, tip.dx - w * 0.4, tip.dy + h * 0.5, tip.dx, tip.dy)
      ..cubicTo(tip.dx + w * 0.4, tip.dy + h * 0.5, base.dx + w, base.dy - h * 0.2, base.dx, base.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(tip, base, _flameColors, const [0, 0.55, 1])
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2),
    );
  }

  static void _drop(Canvas canvas, Offset c, double r, Color color) {
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r * 1.6)
        ..quadraticBezierTo(c.dx + r * 1.2, c.dy, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx - r * 1.2, c.dy, c.dx, c.dy - r * 1.6)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(SevaIconPainter oldDelegate) => oldDelegate.icon != icon;
}
