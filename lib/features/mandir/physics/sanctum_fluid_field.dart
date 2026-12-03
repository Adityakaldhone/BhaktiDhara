import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Zero-allocation 2D Eulerian air-velocity field + Lagrangian particle solver
/// driving the Garbhagriha's incense smoke plumes, golden prana motes, touch
/// blessing sparks, and physically-coupled flame lean.
class SanctumFluidField extends ChangeNotifier {
  SanctumFluidField({this.cols = 10, this.rows = 14})
      : _vx = Float64List(10 * 14),
        _vy = Float64List(10 * 14),
        _vxNext = Float64List(10 * 14),
        _vyNext = Float64List(10 * 14),
        _moteX = Float64List(_maxMotes),
        _moteY = Float64List(_maxMotes),
        _motePhase = Float64List(_maxMotes),
        _moteSize = Float64List(_maxMotes),
        _smokeX = Float64List(_smokeNodes),
        _smokeY = Float64List(_smokeNodes),
        _sparkX = Float64List(_maxSparks),
        _sparkY = Float64List(_maxSparks),
        _sparkVx = Float64List(_maxSparks),
        _sparkVy = Float64List(_maxSparks),
        _sparkLife = Float64List(_maxSparks) {
    assert(cols == 10 && rows == 14);
    for (var i = 0; i < _maxMotes; i++) {
      _moteX[i] = _hash(i, 1);
      _moteY[i] = _hash(i, 2);
      _motePhase[i] = _hash(i, 3) * math.pi * 2;
      _moteSize[i] = 1.0 + _hash(i, 4) * 2.2;
    }
    resetSmoke();
  }

  static const int _maxMotes = 40;
  static const int _smokeNodes = 24;
  static const int _maxSparks = 48;

  final int cols;
  final int rows;

  Float64List _vx;
  Float64List _vy;
  Float64List _vxNext;
  Float64List _vyNext;

  final Float64List _moteX;
  final Float64List _moteY;
  final Float64List _motePhase;
  final Float64List _moteSize;

  final Float64List _smokeX;
  final Float64List _smokeY;
  Offset _smokeAnchor = const Offset(0.215, 0.72);
  double _smokeTimeAccum = 0;

  final Float64List _sparkX;
  final Float64List _sparkY;
  final Float64List _sparkVx;
  final Float64List _sparkVy;
  final Float64List _sparkLife;
  int _sparkCursor = 0;

  double _lastTime = 0;
  double _diyaLean = 0;
  double _dhyanaCalm = 0;

  /// Smooth horizontal lean (-1..1) of the Akhand Diya flame from air currents.
  double get diyaFlameLean => _diyaLean;

  int get smokeNodeCount => _smokeNodes;

  Offset smokePoint(int index) => Offset(_smokeX[index], _smokeY[index]);

  void setSmokeAnchor(Offset normalizedAnchor) {
    _smokeAnchor = normalizedAnchor;
  }

  void setDhyanaCalm(double calm) {
    _dhyanaCalm = calm.clamp(0.0, 1.0);
  }

  void resetSmoke() {
    for (var i = 0; i < _smokeNodes; i++) {
      final f = i / (_smokeNodes - 1);
      _smokeX[i] = _smokeAnchor.dx;
      _smokeY[i] = _smokeAnchor.dy - f * 0.156;
    }
  }

  static double _hash(int i, int salt) {
    final x = math.sin(i * 127.1 + salt * 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  /// Injects directional air momentum at normalized stage coordinates [pos] (0..1).
  void injectImpulse(Offset pos, Offset vel, {double radius = 0.22}) {
    final cx = pos.dx.clamp(0.0, 1.0);
    final cy = pos.dy.clamp(0.0, 1.0);
    final r2 = radius * radius;
    for (var row = 0; row < rows; row++) {
      final gy = (row + 0.5) / rows;
      final dy = gy - cy;
      if (dy * dy > r2) continue;
      for (var col = 0; col < cols; col++) {
        final gx = (col + 0.5) / cols;
        final dx = gx - cx;
        final d2 = dx * dx + dy * dy;
        if (d2 > r2) continue;
        final w = 1.0 - math.sqrt(d2) / radius;
        final idx = row * cols + col;
        _vx[idx] = (_vx[idx] + vel.dx * w).clamp(-1.8, 1.8);
        _vy[idx] = (_vy[idx] + vel.dy * w).clamp(-1.8, 1.8);
      }
    }
  }

  /// Radiates a spherical acoustic/energy shockwave (e.g., bell ring or shankh naad).
  void injectRadialPulse(Offset origin, double strength, {double radius = 0.45}) {
    final cx = origin.dx.clamp(0.0, 1.0);
    final cy = origin.dy.clamp(0.0, 1.0);
    final r2 = radius * radius;
    for (var row = 0; row < rows; row++) {
      final gy = (row + 0.5) / rows;
      final dy = gy - cy;
      for (var col = 0; col < cols; col++) {
        final gx = (col + 0.5) / cols;
        final dx = gx - cx;
        final d2 = dx * dx + dy * dy;
        if (d2 < 1e-5 || d2 > r2) continue;
        final d = math.sqrt(d2);
        final w = (1.0 - d / radius) * strength;
        final idx = row * cols + col;
        _vx[idx] = (_vx[idx] + (dx / d) * w).clamp(-1.8, 1.8);
        _vy[idx] = (_vy[idx] + (dy / d) * w).clamp(-1.8, 1.8);
      }
    }
  }

  /// Spawns shimmering golden touch-prana sparks at normalized [pos].
  void spawnPranaBurst(Offset pos, {int count = 8, double speed = 0.22}) {
    for (var i = 0; i < count; i++) {
      final idx = _sparkCursor;
      _sparkCursor = (_sparkCursor + 1) % _maxSparks;
      final angle = (i / count) * math.pi * 2 + _hash(_sparkCursor + i, 9) * 0.7;
      final spd = speed * (0.45 + _hash(idx, 13) * 0.75);
      _sparkX[idx] = pos.dx;
      _sparkY[idx] = pos.dy;
      _sparkVx[idx] = math.cos(angle) * spd;
      _sparkVy[idx] = math.sin(angle) * spd - 0.06;
      _sparkLife[idx] = 1.0;
    }
  }

  /// Bilinear sample of the 2D velocity field at normalized coordinates (0..1).
  Offset sampleVelocity(double nx, double ny) {
    final fx = (nx.clamp(0.0, 0.999) * cols - 0.5).clamp(0.0, cols - 1.001);
    final fy = (ny.clamp(0.0, 0.999) * rows - 0.5).clamp(0.0, rows - 1.001);
    final x0 = fx.floor();
    final y0 = fy.floor();
    final tx = fx - x0;
    final ty = fy - y0;
    final x1 = math.min(cols - 1, x0 + 1);
    final y1 = math.min(rows - 1, y0 + 1);

    final i00 = y0 * cols + x0;
    final i10 = y0 * cols + x1;
    final i01 = y1 * cols + x0;
    final i11 = y1 * cols + x1;

    final vxTop = _vx[i00] + (_vx[i10] - _vx[i00]) * tx;
    final vxBot = _vx[i01] + (_vx[i11] - _vx[i01]) * tx;
    final vyTop = _vy[i00] + (_vy[i10] - _vy[i00]) * tx;
    final vyBot = _vy[i01] + (_vy[i11] - _vy[i01]) * tx;

    return Offset(
      vxTop + (vxBot - vxTop) * ty,
      vyTop + (vyBot - vyTop) * ty,
    );
  }

  /// Advances fluid grid, smoke ribbon, motes, and sparks. Call once per frame.
  void step(
    double clockSeconds, {
    bool lightRendering = false,
  }) {
    final dt = (_lastTime <= 0 ? 1 / 60 : (clockSeconds - _lastTime)).clamp(0.001, 0.05);
    _lastTime = clockSeconds;

    final calmScale = 1.0 - _dhyanaCalm * 0.45;

    // 1. Semi-Lagrangian self-advection + viscous diffusion + thermal buoyancy.
    final decay = math.exp(-1.75 * dt);
    for (var row = 0; row < rows; row++) {
      final gy = (row + 0.5) / rows;
      for (var col = 0; col < cols; col++) {
        final gx = (col + 0.5) / cols;
        final idx = row * cols + col;

        // Backtrace velocity sample.
        final bx = gx - _vx[idx] * dt * 0.45;
        final by = gy - _vy[idx] * dt * 0.45;
        final sampled = sampleVelocity(bx, by);

        // Subtle curl noise + rising convection above diya/dhoop.
        final curlX = math.sin(gy * 7.2 + clockSeconds * 0.85) * 0.032 * calmScale;
        final curlY = -0.055 * calmScale + math.cos(gx * 6.5 - clockSeconds * 0.65) * 0.02;

        // 4-neighbor average diffusion for smooth air eddies.
        final left = _vx[row * cols + math.max(0, col - 1)];
        final right = _vx[row * cols + math.min(cols - 1, col + 1)];
        final up = _vy[math.max(0, row - 1) * cols + col];
        final down = _vy[math.min(rows - 1, row + 1) * cols + col];

        final nvx = ((sampled.dx * 0.86 + (left + right) * 0.07) * decay + curlX * dt)
            .clamp(-1.6, 1.6);
        final nvy = ((sampled.dy * 0.86 + (up + down) * 0.07) * decay + curlY * dt)
            .clamp(-1.6, 1.6);

        _vxNext[idx] = nvx;
        _vyNext[idx] = nvy;
      }
    }

    final tmpX = _vx;
    final tmpY = _vy;
    _vx = _vxNext;
    _vy = _vyNext;
    _vxNext = tmpX;
    _vyNext = tmpY;

    // 2. Sample air current at Akhand Diya wick for organic flame lean.
    final wickAir = sampleVelocity(0.41, 0.72);
    final targetLean = (wickAir.dx * 2.4).clamp(-1.0, 1.0);
    _diyaLean += (targetLean - _diyaLean) * (1 - math.exp(-9.0 * dt));

    // 3. Advect Dhoop incense smoke spline upward as a cohesive laminar plume.
    _smokeTimeAccum += dt;
    _smokeX[0] = _smokeAnchor.dx;
    _smokeY[0] = _smokeAnchor.dy;
    for (var i = _smokeNodes - 1; i >= 1; i--) {
      final f = i / (_smokeNodes - 1);
      final prevX = _smokeX[i - 1];
      final prevY = _smokeY[i - 1];
      final air = sampleVelocity(_smokeX[i], _smokeY[i]);
      final taper = math.sin(f * math.pi * 0.85);
      final curl = math.sin(_smokeTimeAccum * 1.45 - f * 3.6) * (0.0018 + 0.0052 * taper);
      final breeze = air.dx.clamp(-0.6, 0.6) * 0.013 * f;
      // Contract gently toward the ember axis so air currents bend the plume
      // organically without scattering across the Garbhagriha.
      final targetX = (prevX * 0.62 + _smokeAnchor.dx * 0.38 + curl + breeze)
          .clamp(_smokeAnchor.dx - 0.036, _smokeAnchor.dx + 0.036);
      final stepY = 0.0068 - air.dy.clamp(-0.4, 0.4) * 0.0014;
      final targetY = prevY - stepY;
      final follow = 1 - math.exp(-(10.5 - f * 3.5) * dt);
      _smokeX[i] = _smokeX[i] + (targetX - _smokeX[i]) * follow;
      _smokeY[i] = _smokeY[i] + (targetY - _smokeY[i]) * follow;
    }

    // 4. Advect floating Prana golden motes.
    final moteCount = lightRendering ? 14 : _maxMotes;
    for (var i = 0; i < moteCount; i++) {
      final air = sampleVelocity(_moteX[i], _moteY[i]);
      final drift = math.sin(clockSeconds * 0.9 + _motePhase[i]) * 0.018;
      _moteX[i] = (_moteX[i] + (air.dx * 0.25 + drift) * dt * calmScale) % 1.0;
      if (_moteX[i] < 0) _moteX[i] += 1.0;
      _moteY[i] -= (0.022 + _moteSize[i] * 0.008 - air.dy * 0.16) * dt * calmScale;
      if (_moteY[i] < -0.04) {
        _moteY[i] = 1.02;
        _moteX[i] = _hash(i + (clockSeconds * 10).floor(), 17);
      } else if (_moteY[i] > 1.04) {
        _moteY[i] = -0.02;
      }
    }

    // 5. Step touch-prana burst sparks.
    for (var i = 0; i < _maxSparks; i++) {
      final life = _sparkLife[i];
      if (life <= 0) continue;
      final air = sampleVelocity(_sparkX[i], _sparkY[i]);
      _sparkVx[i] = _sparkVx[i] * math.exp(-2.8 * dt) + air.dx * 0.35 * dt;
      _sparkVy[i] = _sparkVy[i] * math.exp(-2.8 * dt) - 0.08 * dt;
      _sparkX[i] += _sparkVx[i] * dt;
      _sparkY[i] += _sparkVy[i] * dt;
      _sparkLife[i] = math.max(0.0, life - dt * 1.15);
    }

    notifyListeners();
  }
}

/// Renders the fluid-advected Dhoop incense plume, reactive Prana motes,
/// and interactive touch-spark bursts directly from [SanctumFluidField].
class SanctumAtmospherePainter extends CustomPainter {
  SanctumAtmospherePainter(
    this.field, {
    required this.clock,
    this.dhoopSurge,
    this.lightRendering = false,
  }) : super(repaint: Listenable.merge([field, ?dhoopSurge]));

  final SanctumFluidField field;
  final ValueListenable<double> clock;
  final Animation<double>? dhoopSurge;
  final bool lightRendering;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final t = clock.value;
    final surge = dhoopSurge?.value ?? 0.0;
    final surgeBoost = surge > 0 && surge < 1 ? math.sin(math.pi * surge) : 0.0;

    // 1. Live fluid-advected Dhoop incense plumes rising smoothly from the 3 sticks.
    final smokeBot = Offset(field._smokeX[0] * w, field._smokeY[0] * h);
    final rawTop = Offset(
      field._smokeX[SanctumFluidField._smokeNodes - 1] * w,
      field._smokeY[SanctumFluidField._smokeNodes - 1] * h,
    );
    final smokeTop = (rawTop - smokeBot).distanceSquared > 4.0
        ? rawTop
        : Offset(smokeBot.dx, smokeBot.dy - 4.0);
    final alpha = (0.30 + surgeBoost * 0.24).clamp(0.0, 0.56);
    final strandSpread = w * 0.011;

    Path buildSmoothWisp(double stickOffset, double phase) {
      final path = Path();
      Offset prev = Offset.zero;
      for (var i = 0; i < SanctumFluidField._smokeNodes; i++) {
        final f = i / (SanctumFluidField._smokeNodes - 1);
        final px = field._smokeX[i] * w;
        final py = field._smokeY[i] * h;
        final baseShift = stickOffset * (1.0 - f * 0.62);
        final braid = math.sin(t * 1.55 + phase - f * 3.8) * (0.7 + 2.4 * f);
        final pt = Offset(px + baseShift + braid, py);
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else if (i == SanctumFluidField._smokeNodes - 1) {
          path.lineTo(pt.dx, pt.dy);
        } else {
          final mid = Offset((prev.dx + pt.dx) * 0.5, (prev.dy + pt.dy) * 0.5);
          path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
        }
        prev = pt;
      }
      return path;
    }

    final smokeShader = ui.Gradient.linear(
      smokeBot,
      smokeTop,
      [
        const Color(0xFFFFD89C).withValues(alpha: alpha * 0.85),
        const Color(0xFFF3E7D3).withValues(alpha: alpha * 0.42),
        const Color(0x00F3E7D3),
      ],
      const [0.0, 0.48, 1.0],
    );

    final softHaloShader = ui.Gradient.linear(
      smokeBot,
      smokeTop,
      [
        const Color(0xFFFFD89C).withValues(alpha: alpha * 0.34),
        const Color(0xFFF3E7D3).withValues(alpha: alpha * 0.16),
        const Color(0x00F3E7D3),
      ],
      const [0.0, 0.48, 1.0],
    );

    final softHalo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = (lightRendering ? 3.2 : 5.4) + surgeBoost * 1.6
      ..shader = softHaloShader;

    final silkCore = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.45 + surgeBoost * 0.5
      ..shader = smokeShader;

    final leftWisp = buildSmoothWisp(-strandSpread, -0.9);
    final centerWisp = buildSmoothWisp(0.0, 0.0);
    final rightWisp = buildSmoothWisp(strandSpread, 0.9);

    canvas.drawPath(centerWisp, softHalo);
    canvas.drawPath(leftWisp, silkCore);
    canvas.drawPath(centerWisp, silkCore);
    canvas.drawPath(rightWisp, silkCore);

    // 2. Reactive Prana golden motes advected by the live fluid field.
    final moteCount = lightRendering ? 14 : SanctumFluidField._maxMotes;
    final motePaint = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < moteCount; i++) {
      final mx = field._moteX[i] * w;
      final my = field._moteY[i] * h;
      final r = field._moteSize[i];
      final shimmer = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(t * 2.1 + field._motePhase[i]));
      motePaint.color = const Color(0xFFFFDF8E).withValues(alpha: (0.42 * shimmer).clamp(0.0, 0.7));
      canvas.drawCircle(Offset(mx, my), r, motePaint);
      if (!lightRendering && r > 2.0) {
        motePaint.color = const Color(0xFFFFB300).withValues(alpha: (0.14 * shimmer).clamp(0.0, 0.3));
        canvas.drawCircle(Offset(mx, my), r * 2.8, motePaint);
      }
    }

    // 3. Touch-Prana interactive sparks.
    final sparkPaint = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < SanctumFluidField._maxSparks; i++) {
      final life = field._sparkLife[i];
      if (life <= 0.01) continue;
      final sx = field._sparkX[i] * w;
      final sy = field._sparkY[i] * h;
      final a = Curves.easeOut.transform(life);
      sparkPaint.color = const Color(0xFFFFF3B8).withValues(alpha: 0.9 * a);
      canvas.drawCircle(Offset(sx, sy), 1.4 + 2.2 * a, sparkPaint);
      if (!lightRendering) {
        sparkPaint.color = const Color(0xFFFF9800).withValues(alpha: 0.32 * a);
        canvas.drawCircle(Offset(sx, sy), 5.0 * a, sparkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(SanctumAtmospherePainter oldDelegate) =>
      oldDelegate.field != field ||
      oldDelegate.lightRendering != lightRendering ||
      oldDelegate.dhoopSurge != dhoopSurge;
}
