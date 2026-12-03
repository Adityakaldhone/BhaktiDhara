import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:astronomia/julian.dart' as julian;
import 'package:astronomia/moonillum.dart' as moonillum;
import 'package:astronomia/moonposition.dart' as moonpos;
import 'package:astronomia/sidereal.dart' as sidereal;
import 'package:astronomia/solar.dart' as solar;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Real-time Vedic orbital sky state computed via Meeus / `astronomia` ephemeris.
class SanctumAstronomy {
  const SanctumAstronomy({
    required this.moonIllumination,
    required this.waxing,
    required this.tithiIndex,
    required this.solarElevationRad,
    required this.solarHourAngleRad,
    required this.siderealRad,
    required this.isDaylight,
  });

  /// Illuminated lunar fraction `0.0` (Amavasya) .. `1.0` (Purnima).
  final double moonIllumination;

  /// `true` during Shukla Paksha (waxing), `false` during Krishna Paksha.
  final bool waxing;

  /// Vedic lunar tithi index `1..30` (`15` = Purnima, `30` = Amavasya).
  final int tithiIndex;

  /// Approximate solar altitude in radians at Ujjain/IST reference latitude.
  final double solarElevationRad;

  /// Local solar hour angle (`-pi..pi`, `0` at solar noon).
  final double solarHourAngleRad;

  /// Apparent sidereal angle in radians driving Nakshatra starfield rotation.
  final double siderealRad;

  final bool isDaylight;

  /// Normalized beam slant across the sanctum oculus (`-0.28..0.28` rad).
  double get beamTiltRad => (math.sin(solarHourAngleRad) * 0.24).clamp(-0.26, 0.26);

  /// Warm Surya gold by day / Sandhya; cool Chandra silver-indigo by night.
  Color get beamCoreColor {
    if (solarElevationRad > 0.25) return const Color(0xFFFFDE92);
    if (solarElevationRad > -0.08) return const Color(0xFFFF9E5C);
    // Night: luminous silver-blue Purnima glow scaled by lunar phase.
    return Color.lerp(
      const Color(0xFF9FB4E8),
      const Color(0xFFD6E4FF),
      moonIllumination,
    )!;
  }

  String localizedSkyPhase(String lang) {
    final paksha = waxing
        ? (lang == 'en' ? 'Shukla' : 'शुक्ल')
        : (lang == 'en' ? 'Krishna' : 'कृष्ण');
    final pct = (moonIllumination * 100).round();
    if (tithiIndex == 15) {
      return lang == 'en' ? 'Purnima · $pct% Moon' : 'पूर्णिमा · चंद्र $pct%';
    }
    if (tithiIndex == 30) {
      return lang == 'en' ? 'Amavasya · New Moon' : 'अमावस्या · नूतन चंद्र';
    }
    return lang == 'en'
        ? '$paksha Tithi ${((tithiIndex - 1) % 15) + 1} · $pct% Moon'
        : '$paksha पक्ष तिथि ${((tithiIndex - 1) % 15) + 1} · चंद्र $pct%';
  }

  /// Computes instantaneous solar, lunar, and sidereal parameters for [localTime].
  factory SanctumAstronomy.compute([DateTime? localTime]) {
    final now = localTime ?? DateTime.now();
    final utc = now.toUtc();
    final fracDay = utc.day +
        (utc.hour + utc.minute / 60.0 + utc.second / 3600.0) / 24.0;
    final jd = julian.calendarGregorianToJD(utc.year, utc.month, fracDay);
    final t = julian.j2000Century(jd);

    final sunLon = solar.apparentLongitude(t);
    final sunEq = solar.apparentEquatorial(jd);
    final moon = moonpos.position(jd);

    // Elongation (Moon - Sun) determines Paksha and Tithi (12° per Tithi).
    var elong = (moon.lon - sunLon) % (math.pi * 2);
    if (elong < 0) elong += math.pi * 2;
    final waxing = elong <= math.pi;
    final tithiIndex = ((elong / (math.pi * 2)) * 30.0).floor().clamp(0, 29) + 1;

    final phaseAngle = moonillum.phaseAngle3(jd);
    final illum = moonillum.illuminated(phaseAngle).clamp(0.0, 1.0);

    // Reference Vedic Ujjain latitude (23.18° N) + local clock hour angle.
    const latRad = 23.1765 * math.pi / 180.0;
    final localHours = now.hour + now.minute / 60.0 + now.second / 3600.0;
    final hourAngle = ((localHours - 12.0) / 12.0) * math.pi;
    final sinAlt = math.sin(latRad) * math.sin(sunEq.dec) +
        math.cos(latRad) * math.cos(sunEq.dec) * math.cos(hourAngle);
    final solarElev = math.asin(sinAlt.clamp(-1.0, 1.0));
    final siderealSec = sidereal.apparent(jd);
    final siderealRad = (siderealSec / 86400.0) * math.pi * 2;

    return SanctumAstronomy(
      moonIllumination: illum,
      waxing: waxing,
      tithiIndex: tithiIndex,
      solarElevationRad: solarElev,
      solarHourAngleRad: hourAngle,
      siderealRad: siderealRad,
      isDaylight: solarElev > -0.05,
    );
  }
}

/// Carved temple vault Oculus rendering live sidereal stars, accurate real-time
/// lunar phase disc, and solar/lunar atmospheric rays entering the sanctum.
class SanctumOculusPainter extends CustomPainter {
  SanctumOculusPainter({
    required this.clock,
    required this.astronomy,
    required this.oculusCenter,
    required this.oculusRadius,
    this.lightRendering = false,
  }) : super(repaint: clock);

  final ValueListenable<double> clock;
  final SanctumAstronomy astronomy;
  final Offset oculusCenter;
  final double oculusRadius;
  final bool lightRendering;

  static double _hash(int i, int salt) {
    final x = math.sin(i * 91.3 + salt * 217.9) * 43758.5453;
    return x - x.floorToDouble();
  }

  // Single-entry geometry cache so 60fps painting never re-runs Path.combine.
  static Offset? _cachedCenter;
  static double? _cachedRadius;
  static double? _cachedIllum;
  static bool? _cachedWaxing;
  static Path? _cachedOculusClip;
  static Path? _cachedMoonClip;
  static Path? _cachedMoonVisible;

  static void _ensureGeometry(Offset c, double r, double illum, bool waxing) {
    if (_cachedCenter == c &&
        _cachedRadius == r &&
        _cachedIllum == illum &&
        _cachedWaxing == waxing) {
      return;
    }
    _cachedCenter = c;
    _cachedRadius = r;
    _cachedIllum = illum;
    _cachedWaxing = waxing;
    _cachedOculusClip = Path()..addOval(Rect.fromCircle(center: c, radius: r * 1.35));

    final moonCenter = c + Offset(r * 0.16, -r * 0.08);
    final moonR = r * 0.24;
    _cachedMoonClip = Path()..addOval(Rect.fromCircle(center: moonCenter, radius: moonR));
    if (illum >= 0.94) {
      _cachedMoonVisible = _cachedMoonClip;
    } else {
      final shift = (1 - 2 * illum) * moonR * (waxing ? -1 : 1);
      final shadowPath = Path()
        ..addOval(Rect.fromCircle(center: moonCenter.translate(shift, 0), radius: moonR * 1.02));
      _cachedMoonVisible = Path.combine(PathOperation.difference, _cachedMoonClip!, shadowPath);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (oculusRadius <= 4) return;
    final t = clock.value;
    final c = oculusCenter;
    final r = oculusRadius;
    _ensureGeometry(c, r, astronomy.moonIllumination, astronomy.waxing);

    // 1. Soft atmospheric celestial halo blending into the open Swarga sky.
    canvas.save();
    canvas.clipPath(_cachedOculusClip!);

    final skyTint = astronomy.solarElevationRad > 0.2
        ? const [Color(0x28FFD88E), Color(0x00FFB74D)]
        : astronomy.solarElevationRad > -0.08
            ? const [Color(0x28FF8A48), Color(0x007D2E18)]
            : const [Color(0x268AA8FF), Color(0x00151C36)];
    canvas.drawCircle(
      c,
      r * 1.35,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          c,
          r * 1.35,
          skyTint,
        ),
    );

    // 2. Rotating Vedic Nakshatra starfield (visible at twilight & night).
    final starVis = ((0.18 - astronomy.solarElevationRad) / 0.45).clamp(0.15, 1.0);
    if (starVis > 0.1) {
      final starPaint = Paint()..blendMode = BlendMode.plus;
      final starCount = lightRendering ? 10 : 20;
      for (var i = 0; i < starCount; i++) {
        final angle = astronomy.siderealRad + _hash(i, 1) * math.pi * 2;
        final dist = r * (0.2 + _hash(i, 2) * 0.92);
        final pos = c + Offset(math.cos(angle) * dist, math.sin(angle) * dist);
        final twinkle = 0.45 + 0.55 * math.sin(t * (1.2 + _hash(i, 3)) + i * 1.7);
        starPaint.color = const Color(0xFFE6EEFF).withValues(alpha: (0.55 * starVis * twinkle).clamp(0.0, 0.72));
        canvas.drawCircle(pos, 0.7 + _hash(i, 4) * 1.0, starPaint);
      }
    }

    // 3. Real-time Lunar Phase disc (or soft Surya halo by day).
    if (!astronomy.isDaylight) {
      final moonCenter = c + Offset(r * 0.16, -r * 0.08);
      final moonR = r * 0.24;
      canvas.drawCircle(
        moonCenter,
        moonR * 1.9,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            moonCenter,
            moonR * 1.9,
            [
              const Color(0xFFDDE8FF).withValues(alpha: 0.22 * (0.3 + 0.7 * astronomy.moonIllumination)),
              const Color(0x00DDE8FF),
            ],
          ),
      );
      canvas.save();
      canvas.clipPath(_cachedMoonClip!);
      canvas.drawCircle(moonCenter, moonR, Paint()..color = const Color(0x66151D36));
      canvas.drawPath(_cachedMoonVisible!, Paint()..color = const Color(0xCCF3F6FF));
      canvas.restore();
    } else {
      final sunPos = c + Offset(math.sin(astronomy.solarHourAngleRad) * r * 0.28, -r * 0.05);
      canvas.drawCircle(
        sunPos,
        r * 0.68,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            sunPos,
            r * 0.68,
            [
              const Color(0xFFFFF3C4).withValues(alpha: 0.42),
              const Color(0xFFFFB74D).withValues(alpha: 0.14),
              const Color(0x00FFB74D),
            ],
            const [0.0, 0.45, 1.0],
          ),
      );
    }

    canvas.restore();

    // 4. Astronomically slanted volumetric rays streaming into the sanctum.
    final rayOrigin = c;
    final rayLength = size.height * 0.88;
    final rayCount = lightRendering ? 4 : 7;
    final beamTint = astronomy.beamCoreColor;
    final baseStrength = astronomy.isDaylight
        ? 0.14
        : (0.06 + 0.11 * astronomy.moonIllumination);
    final drift = math.sin(t * 0.14) * 0.05;
    final rayPaint = Paint()..blendMode = BlendMode.plus;

    for (var i = 0; i < rayCount; i++) {
      final spread = (i - (rayCount - 1) / 2) * 0.14;
      final theta = math.pi / 2 + astronomy.beamTiltRad + spread + drift;
      final halfW = 0.032 + _hash(i, 7) * 0.025;
      final pulse = 0.84 + 0.16 * math.sin(t * 0.22 + i * 1.1);
      final p = Path()
        ..moveTo(rayOrigin.dx, rayOrigin.dy)
        ..lineTo(
          rayOrigin.dx + math.cos(theta - halfW) * rayLength,
          rayOrigin.dy + math.sin(theta - halfW) * rayLength,
        )
        ..lineTo(
          rayOrigin.dx + math.cos(theta + halfW) * rayLength,
          rayOrigin.dy + math.sin(theta + halfW) * rayLength,
        )
        ..close();
      rayPaint.shader = ui.Gradient.radial(
        rayOrigin,
        rayLength,
        [
          beamTint.withValues(alpha: (baseStrength * pulse).clamp(0.0, 0.22)),
          beamTint.withValues(alpha: (baseStrength * 0.35 * pulse).clamp(0.0, 0.10)),
          beamTint.withValues(alpha: 0.0),
        ],
        const [0.0, 0.55, 1.0],
      );
      canvas.drawPath(p, rayPaint);
    }
  }

  @override
  bool shouldRepaint(SanctumOculusPainter oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.oculusCenter != oculusCenter ||
      oldDelegate.oculusRadius != oculusRadius ||
      oldDelegate.astronomy.tithiIndex != astronomy.tithiIndex ||
      oldDelegate.astronomy.moonIllumination != astronomy.moonIllumination ||
      oldDelegate.lightRendering != lightRendering;
}
