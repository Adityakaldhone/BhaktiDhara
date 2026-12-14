import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../domain/entities/bhakti_deity.dart';

enum Abhishek { water, milk }

/// Deterministic 0..1 hash so droplets and rivulets scatter organically
/// instead of forming artificial, evenly spaced lines.
double _hash(int seed, int salt) {
  var n = seed * 374761393 + salt * 668265263;
  n = (n ^ (n >> 13)) * 1274126177;
  return ((n ^ (n >> 16)) & 0x7fffffff) / 0x7fffffff;
}

/// Measured normalized structure of a deity cutout so Jalabhishek & Dugdhabhishek
/// adapt to every deity's height, width, shoulder contour, and base.
class _MurtiProfile {
  const _MurtiProfile({
    this.crown = const Offset(.5, .06),
    this.bottomY = .97,
    this.slices = const [
      (.40, .60),
      (.30, .70),
      (.24, .76),
      (.25, .75),
      (.26, .74),
      (.24, .76),
      (.22, .78),
      (.20, .80),
    ],
  });

  final Offset crown;
  final double bottomY;
  final List<(double left, double right)> slices;

  (double left, double right) boundsAt(double u) {
    final clamped = u.clamp(0.0, 1.0);
    final scaled = clamped * (slices.length - 1);
    final i0 = scaled.floor();
    final i1 = math.min(slices.length - 1, i0 + 1);
    final f = scaled - i0;
    final l = ui.lerpDouble(slices[i0].$1, slices[i1].$1, f)!;
    final r = ui.lerpDouble(slices[i0].$2, slices[i1].$2, f)!;
    return (l, r);
  }
}

/// Renders the seated deity portrait and performs ceremonial overhead-poured
/// Jalabhishek (translucent Ganga Jal, glossy wet refraction, floating sacred
/// leaves) and Dugdhabhishek (volumetric creamy milk curtain & pools).
class MandirMurti extends StatefulWidget {
  const MandirMurti({
    super.key,
    required this.deity,
    required this.decodeWidth,
    required this.progress,
    required this.liquid,
    this.lightRendering = false,
    this.onArtworkReady,
  });

  final BhaktiDeity deity;
  final int decodeWidth;
  final Animation<double> progress;
  final Abhishek liquid;
  final bool lightRendering;

  /// Called after the deity bitmap has decoded and a frame has been scheduled.
  final VoidCallback? onArtworkReady;

  @override
  State<MandirMurti> createState() => _MandirMurtiState();
}

class _MandirMurtiState extends State<MandirMurti> {
  static final Map<String, _MurtiProfile> _profileCache = {};

  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? _frame;
  _MurtiProfile _profile = const _MurtiProfile();

  String get _cacheKey => '${widget.deity.imageAsset}|${widget.deity.imageUrl}';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(MandirMurti old) {
    super.didUpdateWidget(old);
    if (old.decodeWidth != widget.decodeWidth ||
        old.deity.imageAsset != widget.deity.imageAsset ||
        old.deity.imageUrl != widget.deity.imageUrl) {
      _resolve();
    } else if (old.onArtworkReady != widget.onArtworkReady && _frame != null) {
      _signalArtworkReady();
    }
  }

  void _resolve({bool fallback = false}) {
    final url = widget.deity.imageUrl.trim();
    final remote = !fallback && url.isNotEmpty;
    final ImageProvider provider = remote ? CachedNetworkImageProvider(url) : AssetImage(widget.deity.imageAsset);
    final next = ResizeImage.resizeIfNeeded(
      widget.decodeWidth,
      null,
      provider,
    ).resolve(createLocalImageConfiguration(context));
    if (_stream?.key == next.key) {
      if (_frame != null) _signalArtworkReady();
      return;
    }
    if (_listener != null) _stream?.removeListener(_listener!);
    _stream = next;
    _listener = ImageStreamListener(
      (frame, _) {
        final old = _frame;
        final cached = _profileCache[_cacheKey];
        setState(() {
          _frame = frame;
          _profile = cached ?? const _MurtiProfile();
        });
        old?.dispose();
        if (cached == null) _measureProfile(frame);
        _signalArtworkReady();
      },
      onError: (Object error, StackTrace? stack) {
        if (mounted && remote) _resolve(fallback: true);
      },
    );
    next.addListener(_listener!);
  }

  void _signalArtworkReady() {
    final ready = widget.onArtworkReady;
    if (ready == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ready();
    });
  }

  Future<void> _measureProfile(ImageInfo frame) async {
    // Sample a 64x64 thumbnail once per deity so height, crown offset, shoulder
    // width, and lotus base adapt dynamically for every murti structure.
    final image = frame.image;
    const side = 64;
    ui.Picture? picture;
    ui.Image? thumb;
    ByteData? bytes;
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        const Rect.fromLTWH(0, 0, 64, 64),
        Paint()..filterQuality = FilterQuality.low,
      );
      picture = recorder.endRecording();
      thumb = await picture.toImage(side, side);
      picture.dispose();
      picture = null;
      bytes = await thumb.toByteData(format: ui.ImageByteFormat.rawRgba);
    } catch (_) {
      return;
    } finally {
      picture?.dispose();
      thumb?.dispose();
    }
    if (!mounted || _frame != frame || bytes == null) return;
    final rawBytes = bytes;

    bool solid(int x, int y) => rawBytes.getUint8((y * side + x) * 4 + 3) > 96;

    var minX = side, maxX = -1, minY = side, maxY = -1;
    for (var y = 0; y < side; y++) {
      for (var x = 0; x < side; x++) {
        if (solid(x, y)) {
          minX = math.min(minX, x);
          maxX = math.max(maxX, x);
          minY = math.min(minY, y);
          maxY = math.max(maxY, y);
        }
      }
    }
    if (maxX < minX || maxY <= minY) return;

    final middle = (minX + maxX) ~/ 2;
    final radius = math.max(2, (maxX - minX) ~/ 5);
    var crownX = (middle + 0.5) / side;
    var crownY = minY / side;
    outer:
    for (var y = minY; y <= maxY; y++) {
      for (var d = 0; d <= radius; d++) {
        for (final x in [middle - d, middle + d]) {
          if (x >= 0 && x < side && solid(x, y)) {
            crownX = (x + 0.5) / side;
            crownY = y / side;
            break outer;
          }
        }
      }
    }

    const sliceCount = 8;
    final spanY = math.max(1, maxY - (crownY * side).round());
    final slices = <(double, double)>[];
    for (var s = 0; s < sliceCount; s++) {
      final yStart = ((crownY * side).round() + (spanY * s) ~/ sliceCount).clamp(0, side - 1);
      final yEnd = ((crownY * side).round() + (spanY * (s + 1)) ~/ sliceCount).clamp(yStart, side - 1);
      var bandLeft = side;
      var bandRight = -1;
      for (var y = yStart; y <= yEnd; y++) {
        for (var x = minX; x <= maxX; x++) {
          if (solid(x, y)) {
            bandLeft = math.min(bandLeft, x);
            bandRight = math.max(bandRight, x);
          }
        }
      }
      if (bandRight < bandLeft) {
        slices.add(((minX + 0.5) / side, (maxX + 0.5) / side));
      } else {
        slices.add((bandLeft / side, (bandRight + 1) / side));
      }
    }

    final measured = _MurtiProfile(
      crown: Offset(crownX.clamp(0.25, 0.75), crownY.clamp(0.02, 0.55)),
      bottomY: ((maxY + 1) / side).clamp(0.65, 1.0),
      slices: slices,
    );
    if (!mounted) return;
    _profileCache[_cacheKey] = measured;
    setState(() => _profile = measured);
  }

  @override
  void dispose() {
    if (_listener != null) _stream?.removeListener(_listener!);
    _frame?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frame = _frame;
    if (frame == null) return const SizedBox.expand();
    return CustomPaint(
      size: Size.infinite,
      painter: _MurtiPainter(frame.image, _profile, widget.progress, widget.liquid, widget.lightRendering),
    );
  }
}

class _MurtiPainter extends CustomPainter {
  _MurtiPainter(this.image, this.profile, this.progress, this.liquid, this.lightRendering) : super(repaint: progress);

  final ui.Image image;
  final _MurtiProfile profile;
  final Animation<double> progress;
  final Abhishek liquid;
  final bool lightRendering;

  static Offset _rot(Offset v, double a) =>
      Offset(v.dx * math.cos(a) - v.dy * math.sin(a), v.dx * math.sin(a) + v.dy * math.cos(a));

  @override
  void paint(Canvas canvas, Size size) {
    final source = Size(image.width.toDouble(), image.height.toDouble());
    final fit = applyBoxFit(BoxFit.contain, source, size);
    final baseRect = Alignment.bottomCenter.inscribe(fit.destination, Offset.zero & size);
    // Trim transparent bottom margins measured on the cutout so every deity's
    // base/feet rest flush on the golden lotus Aasan without hovering.
    final bottomPadPx = (1.0 - profile.bottomY) * baseRect.height;
    final rect = baseRect.shift(Offset(0, bottomPadPx));
    final src = Offset.zero & source;
    final paint = Paint()..filterQuality = FilterQuality.medium;
    canvas.drawImageRect(image, src, rect, paint);

    final t = progress.value;
    if (t <= 0 || t >= 1) return;

    final milk = liquid == Abhishek.milk;
    final contact = rect.topLeft + Offset(profile.crown.dx * rect.width, profile.crown.dy * rect.height);
    final baseY = rect.top + profile.bottomY * rect.height;
    final reach = math.max(24.0, baseY - contact.dy);

    final enter = Curves.easeOutCubic.transform((t / 0.14).clamp(0.0, 1.0));
    final exit = Curves.easeInCubic.transform(((t - 0.85) / 0.15).clamp(0.0, 1.0));
    final vesselAlpha = (enter * (1 - exit)).clamp(0.0, 1.0);

    final tiltUp = Curves.easeOutCubic.transform(((t - 0.05) / 0.14).clamp(0.0, 1.0));
    final tiltDown = Curves.easeInOutCubic.transform(((t - 0.74) / 0.16).clamp(0.0, 1.0));
    final tilt = (tiltUp * (1 - tiltDown)).clamp(0.0, 1.0);

    // 1. Ceremonial Abhishek Kalash centered prominently directly above the crown.
    final vesselD = math.max(36.0, rect.width * 0.30).clamp(36.0, 72.0);
    final angle = -0.62 * tilt;
    final lipLocal = Offset(-vesselD * 0.24, -vesselD * 0.36);
    final rotatedLip = _rot(lipLocal, angle);

    // Align the tilted lip directly over contact.dx so the kalash hovers straight overhead.
    final pourPos = Offset(contact.dx - rotatedLip.dx, contact.dy - vesselD * 0.96);
    final restPos = pourPos.translate(vesselD * 0.06, -vesselD * 0.24);
    final kalashCenter = Offset.lerp(restPos, pourPos, enter)!;
    final spout = kalashCenter + rotatedLip;

    // Warm golden halo behind the sacred Kalash so it feels radiant inside the arch.
    if (vesselAlpha > 0.02) {
      canvas.drawCircle(
        kalashCenter,
        vesselD * 0.95,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            kalashCenter,
            vesselD * 0.95,
            [
              const Color(0xFFFFD56A).withValues(alpha: 0.24 * vesselAlpha),
              const Color(0x00FFB300),
            ],
          ),
      );
    }

    _drawKalash(canvas, kalashCenter, vesselD, angle, vesselAlpha, milk);

    // 2. Sculpted continuous pouring stream from vessel lip down to crown.
    final jetGrow = Curves.easeOut.transform(((t - 0.10) / 0.08).clamp(0.0, 1.0));
    final jetFade = (tilt * (1 - exit)).clamp(0.0, 1.0);

    final coreColor = milk ? const Color(0xFFFFFDF8) : const Color(0xFFEAFBFF);
    final midColor = milk ? const Color(0xFFF0DFBA) : const Color(0xFF9DE6FA);
    final shadowRim = milk ? const Color(0xFFD4BE92) : const Color(0xFF5DC4E8);
    final highlightColor = Colors.white;

    final flowCycles = t * (milk ? 4.4 : 6.6);
    final crownTarget = Offset(contact.dx, contact.dy + reach * 0.02);

    if (jetFade > 0.02 && jetGrow > 0.02) {
      final tip = Offset.lerp(spout, crownTarget, jetGrow)!;
      final ctrl = Offset(ui.lerpDouble(spout.dx, tip.dx, 0.72)!, ui.lerpDouble(spout.dy, tip.dy, 0.36)!);
      final jet = Path()
        ..moveTo(spout.dx, spout.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy);

      final jetW = math.max(3.2, rect.width * (milk ? 0.036 : 0.026));
      // Soft ambient sheath around the jet.
      canvas.drawPath(
        jet,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = jetW * 2.1
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0)
          ..color = midColor.withValues(alpha: jetFade * (milk ? 0.42 : 0.32)),
      );
      // Warm shaded side-edge for 3D volume.
      canvas.drawPath(
        jet,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = jetW * 1.12
          ..color = shadowRim.withValues(alpha: jetFade * (milk ? 0.55 : 0.25)),
      );
      // Luminous main stream body.
      canvas.drawPath(
        jet,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = jetW
          ..color = coreColor.withValues(alpha: jetFade * (milk ? 0.96 : 0.80)),
      );
      // Crisp specular highlight ridge.
      canvas.drawPath(
        jet,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = jetW * 0.30
          ..color = highlightColor.withValues(alpha: jetFade * 0.95),
      );

      Offset evalJet(double s) {
        final u = 1 - s;
        return spout * (u * u) + ctrl * (2 * u * s) + tip * (s * s);
      }

      for (var i = 0; i < 6; i++) {
        final s = (flowCycles * 1.25 + _hash(i, 11) * 0.85) % 1.0;
        final p = evalJet(s);
        final jr = jetW * (0.28 + 0.24 * _hash(i, 17));
        canvas.drawCircle(
          p.translate(-jetW * 0.14, 0),
          math.max(0.9, jr),
          Paint()..color = highlightColor.withValues(alpha: jetFade * (0.65 + 0.32 * _hash(i, 23))),
        );
      }
    }

    // 3. Soft crown mist halo, curved splash cushion & scattered spray droplets.
    final impact = ((t - 0.15) / 0.10).clamp(0.0, 1.0) * (1 - ((t - 0.76) / 0.16).clamp(0.0, 1.0));
    if (impact > 0.02) {
      final domeW = math.max(20.0, rect.width * 0.24);
      final domeH = math.max(7.0, rect.height * 0.040);

      // Soft misty aureole where the stream breaks on the crown.
      canvas.drawCircle(
        contact,
        domeW * 0.78,
        Paint()
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0)
          ..color = coreColor.withValues(alpha: impact * (milk ? 0.34 : 0.26)),
      );
      canvas.drawOval(
        Rect.fromCenter(center: contact.translate(0, domeH * 0.24), width: domeW, height: domeH),
        Paint()
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0)
          ..shader = ui.Gradient.radial(
            contact,
            domeW * 0.54,
            [
              highlightColor.withValues(alpha: impact * (milk ? 0.92 : 0.74)),
              midColor.withValues(alpha: impact * (milk ? 0.56 : 0.30)),
              midColor.withValues(alpha: 0),
            ],
            const [0, 0.52, 1],
          ),
      );
      for (var i = 0; i < 10; i++) {
        final speed = 0.8 + 0.65 * _hash(i, 31);
        final phase = _hash(i, 37);
        final life = (flowCycles * speed + phase) % 1.0;
        final dir = (_hash(i, 41) - 0.5) * 2.0;
        final dx = dir * domeW * (0.45 + 0.50 * _hash(i, 43)) * life;
        final dy = -domeH * (1.3 + 1.5 * _hash(i, 47)) * math.sin(life * math.pi) + domeH * 0.9 * life * life;
        final r = math.max(0.8, rect.width * (0.006 + 0.008 * _hash(i, 53)) * (1 - life * 0.65));
        canvas.drawCircle(
          contact.translate(dx, dy),
          r,
          Paint()..color = coreColor.withValues(alpha: impact * (1 - life) * (0.55 + 0.42 * _hash(i, 59))),
        );
      }
    }

    // 4. Sculpted wet / creamy abhishek veil + contoured streams clipped strictly to the deity.
    final cascadeGrow = Curves.easeOutQuad.transform(((t - 0.14) / 0.38).clamp(0.0, 1.0));
    final rinseOut = Curves.easeInOut.transform(((t - 0.80) / 0.20).clamp(0.0, 1.0));
    final cascadeAlpha = ((t - 0.12) * 8).clamp(0.0, 1.0) * (1 - rinseOut);
    final depth = reach * cascadeGrow;

    if (depth > 2 && cascadeAlpha > 0.01) {
      final clipBounds = Rect.fromLTRB(
        rect.left - 4,
        math.max(rect.top, contact.dy - 4),
        rect.right + 4,
        math.min(rect.bottom, contact.dy + depth + 12),
      );
      canvas.saveLayer(clipBounds, Paint());

      // Top-down wet luster or creamy milk drape across the idol form.
      canvas.drawRect(
        clipBounds,
        Paint()
          ..shader = ui.Gradient.linear(
            contact,
            contact.translate(0, depth),
            [
              coreColor.withValues(alpha: cascadeAlpha * (milk ? 0.58 : 0.22)),
              midColor.withValues(alpha: cascadeAlpha * (milk ? 0.40 : 0.12)),
              midColor.withValues(alpha: 0),
            ],
            const [0.0, 0.54, 1.0],
          ),
      );

      // Glossy specular sheen band for wet Jalabhishek reflections along shoulders/chest.
      if (!milk) {
        final sheenY = contact.dy + depth * 0.28;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(contact.dx, sheenY),
            width: rect.width * 0.55,
            height: depth * 0.44,
          ),
          Paint()
            ..blendMode = BlendMode.plus
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8.0)
            ..shader = ui.Gradient.radial(
              Offset(contact.dx, sheenY),
              rect.width * 0.34,
              [
                highlightColor.withValues(alpha: cascadeAlpha * 0.22),
                midColor.withValues(alpha: cascadeAlpha * 0.08),
                midColor.withValues(alpha: 0),
              ],
              const [0.0, 0.5, 1.0],
            ),
        );
      }

      // Irregular staggered contour rivulets with shaded lower edge for real liquid thickness.
      const lanes = [-0.76, -0.39, -0.11, 0.07, 0.35, 0.71];
      for (var idx = 0; idx < lanes.length; idx++) {
        final stagger = _hash(idx, 61) * 0.18;
        final streamT = ((cascadeGrow - stagger) / (1.0 - stagger)).clamp(0.0, 1.0);
        if (streamT <= 0.02) continue;

        final lane = lanes[idx];
        final lenFactor = 0.60 + 0.40 * _hash(idx, 67);
        final trackLen = reach * streamT * lenFactor;
        final path = Path()..moveTo(contact.dx + (_hash(idx, 71) - 0.5) * rect.width * 0.06, contact.dy);
        Offset tipPoint = contact;

        final f1 = 5.0 + 4.5 * _hash(idx, 73);
        final f2 = 11.0 + 5.0 * _hash(idx, 79);
        final p1 = _hash(idx, 83) * math.pi * 2;
        final p2 = _hash(idx, 89) * math.pi * 2;
        final rate = 0.9 + 0.5 * _hash(idx, 97);

        for (var j = 1; j <= 18; j++) {
          final yOff = trackLen * j / 18;
          final u = (yOff / reach).clamp(0.0, 1.0);
          final (leftX, rightX) = profile.boundsAt(u);
          final span = math.max(rect.width * 0.07, (rightX - leftX) * rect.width * 0.39);
          final centerX = rect.left + ((leftX + rightX) * 0.5) * rect.width;
          final anchorX = ui.lerpDouble(contact.dx, centerX, math.min(1.0, u * 2.2))!;
          final meander = rect.width * (0.012 * math.sin(u * f1 - flowCycles * rate + p1) + 0.006 * math.cos(u * f2 + p2));
          final x = anchorX + lane * span * math.min(1.0, u * 2.5 + 0.14) + meander;
          tipPoint = Offset(x, contact.dy + yOff);
          path.lineTo(tipPoint.dx, tipPoint.dy);
        }

        final widthScale = 0.72 + 0.55 * _hash(idx, 101);
        final w = math.max(2.0, rect.width * (milk ? 0.028 : 0.018) * widthScale);

        // Warm self-shadow underside (especially visible for thick cream milk!).
        if (milk) {
          canvas.drawPath(
            path.shift(const Offset(1.0, 1.2)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = w * 1.25
              ..color = shadowRim.withValues(alpha: cascadeAlpha * 0.36),
          );
        }

        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = w * 1.65
            ..shader = ui.Gradient.linear(
              contact,
              contact.translate(0, trackLen),
              [
                midColor.withValues(alpha: cascadeAlpha * (milk ? 0.44 : 0.22)),
                midColor.withValues(alpha: cascadeAlpha * (milk ? 0.24 : 0.09)),
                midColor.withValues(alpha: 0),
              ],
              const [0, 0.65, 1],
            ),
        );

        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = w
            ..shader = ui.Gradient.linear(
              contact,
              contact.translate(0, trackLen),
              [
                coreColor.withValues(alpha: cascadeAlpha * (milk ? 0.88 : 0.44)),
                midColor.withValues(alpha: cascadeAlpha * (milk ? 0.56 : 0.20)),
                midColor.withValues(alpha: 0),
              ],
              const [0, 0.62, 1],
            ),
        );

        if (streamT < 0.96) {
          canvas.drawCircle(
            tipPoint,
            w * 0.58,
            Paint()..color = coreColor.withValues(alpha: cascadeAlpha * (milk ? 0.90 : 0.65)),
          );
        }
      }

      // Organic scattered droplets + subtle floating sacred Tulsi/Bilva leaves in Jalabhishek.
      for (var d = 0; d < 18; d++) {
        final speed = 0.65 + 0.75 * _hash(d, 109);
        final phase = _hash(d, 113);
        final life = (flowCycles * speed + phase) % 1.0;
        final yOff = life * depth * (0.75 + 0.25 * _hash(d, 127));
        final u = (yOff / reach).clamp(0.0, 1.0);
        final (leftX, rightX) = profile.boundsAt(u);
        final lane = (_hash(d, 131) - 0.5) * 1.85;
        final halfW = math.max(rect.width * 0.05, (rightX - leftX) * rect.width * 0.37);
        final drift = math.sin(u * 7.5 + _hash(d, 137) * 6.2) * rect.width * 0.015;
        final bx = rect.left + ((leftX + rightX) * 0.5) * rect.width + lane * halfW + drift;
        final by = contact.dy + yOff;
        final r = math.max(0.9, rect.width * (0.007 + 0.010 * _hash(d, 139)));
        final beadAlpha = cascadeAlpha * math.sin(life * math.pi) * (0.45 + 0.50 * _hash(d, 149));
        canvas.drawOval(
          Rect.fromCenter(center: Offset(bx, by), width: r * 1.35, height: r * 2.2),
          Paint()..color = highlightColor.withValues(alpha: beadAlpha * (milk ? 0.92 : 0.84)),
        );
      }

      if (!milk) {
        // Two gentle sacred Bilva / Tulsi leaves drifting down the fresh Jalabhishek stream.
        for (var lIdx = 0; lIdx < 2; lIdx++) {
          final leafLife = ((t - 0.18 - lIdx * 0.14) / 0.66).clamp(0.0, 1.0);
          if (leafLife <= 0 || leafLife >= 1) continue;
          final ly = contact.dy + leafLife * reach * (0.68 + 0.18 * lIdx);
          final u = ((ly - contact.dy) / reach).clamp(0.0, 1.0);
          final (lx0, rx0) = profile.boundsAt(u);
          final lx = rect.left + ((lx0 + rx0) * 0.5) * rect.width + (lIdx == 0 ? -1 : 1) * rect.width * 0.12 * math.sin(leafLife * 5);
          canvas.save();
          canvas.translate(lx, ly);
          canvas.rotate(math.sin(leafLife * 7 + lIdx) * 0.7);
          final lw = math.max(4.5, rect.width * 0.036);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: lw * 1.6, height: lw * 0.85),
            Paint()..color = const Color(0xFF3E8E41).withValues(alpha: cascadeAlpha * math.sin(leafLife * math.pi) * 0.92),
          );
          canvas.restore();
        }
      }

      canvas.drawImageRect(image, src, rect, paint..blendMode = BlendMode.dstIn);
      canvas.restore();
    }

    // 5. Shimmering lotus-pedestal pool & gentle ripples at the deity's base width.
    if (t > 0.32 && cascadeAlpha > 0.02) {
      final poolAppear = Curves.easeOut.transform(((t - 0.32) / 0.18).clamp(0.0, 1.0));
      final poolAlpha = poolAppear * cascadeAlpha;
      final (baseLeft, baseRight) = profile.boundsAt(1.0);
      final baseSpan = math.max(rect.width * 0.36, (baseRight - baseLeft) * rect.width * 0.88);
      final poolCenter = Offset(rect.left + ((baseLeft + baseRight) * 0.5) * rect.width, baseY - 2);
      final poolH = math.max(9.0, rect.height * 0.058);

      canvas.drawOval(
        Rect.fromCenter(center: poolCenter, width: baseSpan, height: poolH),
        Paint()
          ..shader = ui.Gradient.radial(
            poolCenter,
            baseSpan * 0.54,
            [
              coreColor.withValues(alpha: poolAlpha * (milk ? 0.74 : 0.44)),
              midColor.withValues(alpha: poolAlpha * (milk ? 0.36 : 0.20)),
              midColor.withValues(alpha: 0),
            ],
            const [0, 0.58, 1],
          ),
      );

      for (var ring = 0; ring < 2; ring++) {
        final phase = (flowCycles * 0.65 + ring * 0.52) % 1.0;
        final rw = baseSpan * (0.40 + 0.68 * phase);
        final rh = poolH * (0.42 + 0.68 * phase);
        canvas.drawOval(
          Rect.fromCenter(center: poolCenter, width: rw, height: rh),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, rect.width * 0.008)
            ..color = highlightColor.withValues(alpha: poolAlpha * (1 - phase) * (milk ? 0.58 : 0.72)),
        );
      }
    }
  }

  void _drawKalash(Canvas canvas, Offset center, double size, double angle, double alpha, bool milk) {
    if (alpha <= 0.01) return;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    final bodyRect = Rect.fromCenter(center: Offset(0, size * 0.08), width: size * 0.78, height: size * 0.68);
    final colors = milk
        ? const [Color(0xFF7B8390), Color(0xFFFFFFFF), Color(0xFFC4CCD6), Color(0xFF8E95A0)]
        : const [Color(0xFF6B4210), Color(0xFFFFE58F), Color(0xFFD69A32), Color(0xFF7A4E16)];
    final gold = const Color(0xFFE8B94B).withValues(alpha: alpha);

    // Three curved sacred mango leaves protruding gently from the Kalash mouth.
    final leafPaint = Paint()..color = const Color(0xFF286932).withValues(alpha: alpha * 0.95);
    final veinPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = const Color(0xFF76B96E).withValues(alpha: alpha * 0.75);
    for (final (tx, la) in const [(0.08, 0.28), (0.14, 0.62), (0.18, 0.92)]) {
      canvas.save();
      canvas.translate(size * tx, -size * 0.30);
      canvas.rotate(la);
      final leaf = Rect.fromCenter(center: Offset(0, -size * 0.16), width: size * 0.15, height: size * 0.36);
      canvas.drawOval(leaf, leafPaint);
      canvas.drawLine(Offset(0, -size * 0.02), Offset(0, -size * 0.30), veinPaint);
      canvas.restore();
    }

    // Sculpted bulbous Kalash profile.
    final pot = Path()
      ..moveTo(-size * 0.26, -size * 0.36)
      ..quadraticBezierTo(-size * 0.14, -size * 0.24, -size * 0.18, -size * 0.16)
      ..cubicTo(-size * 0.45, -size * 0.04, -size * 0.43, size * 0.36, -size * 0.19, size * 0.42)
      ..lineTo(size * 0.19, size * 0.42)
      ..cubicTo(size * 0.43, size * 0.36, size * 0.45, -size * 0.04, size * 0.18, -size * 0.16)
      ..quadraticBezierTo(size * 0.14, -size * 0.24, size * 0.26, -size * 0.36)
      ..close();

    canvas.drawPath(
      pot,
      Paint()
        ..shader = LinearGradient(
          colors: colors.map((c) => c.withValues(alpha: alpha)).toList(),
          stops: const [0.0, 0.35, 0.68, 1.0],
        ).createShader(bodyRect),
    );
    canvas.drawPath(
      pot,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = gold,
    );

    // Subtle sacred kumkum tilak mark on front belly + crimson Mouli kalava thread on neck.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, size * 0.10), width: size * 0.06, height: size * 0.13),
      Paint()..color = const Color(0xFFB71C1C).withValues(alpha: alpha * 0.88),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -size * 0.16), width: size * 0.38, height: size * 0.075),
        Radius.circular(size * 0.03),
      ),
      Paint()..color = const Color(0xFFC62828).withValues(alpha: alpha * 0.92),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -size * 0.16), width: size * 0.38, height: size * 0.025),
        Radius.circular(size * 0.015),
      ),
      Paint()..color = const Color(0xFFFFD54F).withValues(alpha: alpha * 0.9),
    );

    // Flared opening rim showing gleaming milk or Ganga Jal inside.
    final rim = Rect.fromCenter(center: Offset(0, -size * 0.36), width: size * 0.56, height: size * 0.14);
    canvas.drawOval(rim, Paint()..color = gold);
    canvas.drawOval(
      rim.deflate(size * 0.04),
      Paint()..color = (milk ? const Color(0xFFFFFDF8) : const Color(0xFF9EDFF2)).withValues(alpha: alpha * 0.95),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_MurtiPainter old) =>
      old.image != image ||
      old.profile != profile ||
      old.progress != progress ||
      old.liquid != liquid ||
      old.lightRendering != lightRendering;
}
