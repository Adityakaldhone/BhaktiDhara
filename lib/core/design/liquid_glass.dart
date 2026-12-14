import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../presentation/providers/display_prefs_provider.dart';

/// Liquid Glass in the style of macOS Tahoe / iOS 26, rebuilt for Flutter.
///
/// Glass is only for the floating control layer: bars, round buttons,
/// sheets. Content cards stay solid. Layers, back to front:
///  1. a soft drop shadow, drawn outside the shape only
///  2. the backdrop, strongly blurred, brightened and made more vivid
///  3. a lens along the inner edge: the backdrop there is magnified a little
///     more in two steps, so content bends as it meets the rim
///  4. an almost clear tint (glass, not frosting)
///  5. depth: a faint shade just inside the rim and light pooled at the top
///  6. a thick specular rim, brightest at the top-left and bottom-right
///  7. touch illumination that lights the glass from where the finger is
/// Pressing swells the glass with a spring and it settles back.
///
/// The app runs on Skia (Impeller is off for PowerVR GPUs), so the lens uses
/// magnifying backdrop filters instead of a refraction shader.
///
/// "साधे दिसणे" (simple display) in Settings, and the system high-contrast
/// setting, turn the see-through layers off and keep a solid surface.
enum GlassKind { pill, circle, bar, panel, sheet }

enum GlassTone { light, warm, dark, clear }

/// The overshooting curve the canvas uses for every glass spring.
const kGlassSpring = Cubic(0.34, 1.56, 0.64, 1);

@immutable
class GlassStyle {
  const GlassStyle({
    required this.tintTop,
    required this.tintBottom,
    required this.blur,
    required this.saturation,
    required this.brightness,
    required this.rimBright,
    required this.rimDim,
    required this.rimWidth,
    required this.shade,
    required this.glow,
    required this.lensBand,
    required this.lensZoom,
    required this.shadows,
    required this.solid,
  });

  final Color tintTop;
  final Color tintBottom;
  final double blur;
  final double saturation;
  final double brightness;
  final Color rimBright;
  final Color rimDim;
  final double rimWidth;

  /// The faint darker band just inside the rim that gives the glass depth.
  final Color shade;

  /// Light pooled along the inside of the top edge.
  final Color glow;

  /// Width of the lens band along the edge, and how much it magnifies.
  final double lensBand;
  final double lensZoom;
  final List<BoxShadow> shadows;

  /// The surface used when glass is turned off.
  final Color solid;

  factory GlassStyle.of(GlassKind kind, GlassTone tone) {
    Color w(double a) => Colors.white.withValues(alpha: a);
    final dark = tone == GlassTone.dark;
    final clear = tone == GlassTone.clear;
    final warm = tone == GlassTone.warm;

    final blur = switch (kind) {
      GlassKind.pill || GlassKind.circle => clear ? 6.0 : 10.0,
      GlassKind.bar => 12.0,
      GlassKind.panel => 18.0,
      GlassKind.sheet => 26.0,
    };

    // Clear glass, as in macOS Control Center. Sheets carry text, so they
    // stay milkier for reading.
    late Color t1, t2;
    if (dark) {
      (t1, t2) = kind == GlassKind.sheet
          ? (const Color(0xC71E1814), const Color(0xB8150F0C))
          : (const Color(0x52281E18), const Color(0x3D140E0A));
    } else if (clear) {
      (t1, t2) = (w(.10), w(.02));
    } else if (kind == GlassKind.sheet) {
      (t1, t2) = warm
          ? (const Color(0xC7FFFAF3), const Color(0xB3FFF6EC))
          : (w(.78), w(.68));
    } else if (kind == GlassKind.panel) {
      (t1, t2) = warm
          ? (const Color(0x70FFFAF2), const Color(0x4DFFF5E9))
          : (w(.44), w(.30));
    } else {
      (t1, t2) = warm
          ? (const Color(0x4DFFFBF5), const Color(0x1FFFF7EE))
          : (w(.26), w(.10));
    }

    final big = kind == GlassKind.bar || kind == GlassKind.sheet;
    return GlassStyle(
      tintTop: t1,
      tintBottom: t2,
      blur: blur,
      saturation: dark ? 1.6 : 1.8,
      brightness: dark ? .9 : 1.08,
      rimBright: dark ? w(.55) : w(.95),
      rimDim: dark ? w(.08) : w(.22),
      rimWidth: big ? 1.6 : 1.4,
      shade: dark
          ? Colors.black.withValues(alpha: .18)
          : const Color(0x14301A0A),
      glow: dark ? w(.10) : w(clear ? .25 : .45),
      lensBand: switch (kind) {
        GlassKind.circle => 7,
        GlassKind.pill => 8,
        GlassKind.bar => 10,
        GlassKind.panel || GlassKind.sheet => 12,
      },
      lensZoom: kind == GlassKind.sheet ? 1.04 : 1.10,
      shadows: dark
          ? const [
              BoxShadow(
                color: Color(0x66000000),
                offset: Offset(0, 10),
                blurRadius: 28,
                spreadRadius: -8,
              ),
            ]
          : const [
              BoxShadow(
                color: Color(0x2E3A2414),
                offset: Offset(0, 8),
                blurRadius: 24,
                spreadRadius: -8,
              ),
              BoxShadow(
                color: Color(0x143A2414),
                offset: Offset(0, 1),
                blurRadius: 3,
              ),
            ],
      solid: dark ? const Color(0xFF2A211C) : const Color(0xFFFBF6EC),
    );
  }

  /// Blur, then saturate and brighten what shows through.
  ui.ImageFilter get backdrop {
    const r = 0.2126, g = 0.7152, b = 0.0722;
    final s = saturation, l = brightness;
    final matrix = <double>[
      (r * (1 - s) + s) * l, g * (1 - s) * l, b * (1 - s) * l, 0, 0, //
      r * (1 - s) * l, (g * (1 - s) + s) * l, b * (1 - s) * l, 0, 0, //
      r * (1 - s) * l, g * (1 - s) * l, (b * (1 - s) + s) * l, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
    return ui.ImageFilter.compose(
      outer: ui.ColorFilter.matrix(matrix),
      inner: ui.ImageFilter.blur(
        sigmaX: blur,
        sigmaY: blur,
        tileMode: TileMode.mirror,
      ),
    );
  }
}

/// A piece of Liquid Glass. Give it [onTap] to make it a button: it then
/// lights up under the finger and swells with a spring while pressed.
class LiquidGlass extends ConsumerStatefulWidget {
  const LiquidGlass({
    super.key,
    required this.child,
    this.kind = GlassKind.pill,
    this.tone = GlassTone.warm,
    this.borderRadius,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
    this.onTap,
    this.swell = true,
    this.semanticsLabel,
  });

  final Widget child;
  final GlassKind kind;
  final GlassTone tone;

  /// Defaults to a capsule (or a circle for [GlassKind.circle]).
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;
  final VoidCallback? onTap;

  /// Whether pressing swells the glass. Big surfaces (bars, sheets) only glow.
  final bool swell;
  final String? semanticsLabel;

  @override
  ConsumerState<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends ConsumerState<LiquidGlass>
    with TickerProviderStateMixin {
  // Unbounded so the spring curve can overshoot past full size and settle.
  late final AnimationController _swell = AnimationController.unbounded(
    vsync: this,
  );
  late final AnimationController _glow = AnimationController(vsync: this);
  final ValueNotifier<Offset?> _touch = ValueNotifier(null);

  @override
  void dispose() {
    _swell.dispose();
    _glow.dispose();
    _touch.dispose();
    super.dispose();
  }

  void _down(TapDownDetails d) {
    _touch.value = d.localPosition;
    _glow.animateTo(1, duration: const Duration(milliseconds: 60));
    if (widget.swell && !MediaQuery.disableAnimationsOf(context)) {
      _swell.animateTo(
        1,
        duration: const Duration(milliseconds: 200),
        curve: kGlassSpring,
      );
    }
  }

  void _up() {
    _glow.animateTo(
      0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
    );
    _swell.animateTo(
      0,
      duration: const Duration(milliseconds: 600),
      curve: kGlassSpring,
    );
  }

  @override
  Widget build(BuildContext context) {
    final plain =
        ref.watch(plainGlassProvider) || MediaQuery.highContrastOf(context);
    final style = GlassStyle.of(widget.kind, widget.tone);
    final radius = widget.borderRadius ?? BorderRadius.circular(999);

    Widget surface = CustomPaint(
      painter: _GlassPainter(
        style: style,
        radius: radius,
        plain: plain,
        glow: _glow,
        touch: _touch,
      ),
      child: Padding(padding: widget.padding, child: widget.child),
    );
    if (!plain) {
      surface = BackdropFilter(
        filter: style.backdrop,
        child: _EdgeLens(
          radius: radius,
          band: style.lensBand,
          zoom: style.lensZoom,
          child: surface,
        ),
      );
    }
    surface = ClipRRect(borderRadius: radius, child: surface);
    surface = CustomPaint(
      painter: _ShadowPainter(style.shadows, radius),
      child: surface,
    );
    if (widget.width != null || widget.height != null) {
      surface = SizedBox(
        width: widget.width,
        height: widget.height,
        child: surface,
      );
    }
    surface = AnimatedBuilder(
      animation: _swell,
      builder: (context, child) =>
          Transform.scale(scale: 1 + 0.09 * _swell.value, child: child),
      child: surface,
    );

    if (widget.onTap == null) {
      return widget.semanticsLabel == null
          ? surface
          : Semantics(label: widget.semanticsLabel, child: surface);
    }
    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _down,
        onTapUp: (_) => _up(),
        onTapCancel: _up,
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap!();
        },
        child: surface,
      ),
    );
  }
}

/// The lens: two rings along the inner edge, each showing the (already
/// blurred) backdrop magnified about the glass's centre, more at the rim.
class _EdgeLens extends SingleChildRenderObjectWidget {
  const _EdgeLens({
    required this.radius,
    required this.band,
    required this.zoom,
    required super.child,
  });

  final BorderRadius radius;
  final double band;
  final double zoom;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEdgeLens(radius, band, zoom);

  @override
  void updateRenderObject(BuildContext context, _RenderEdgeLens r) => r
    ..radius = radius
    ..band = band
    ..zoom = zoom;
}

class _RenderEdgeLens extends RenderProxyBox {
  _RenderEdgeLens(this._radius, this._band, this._zoom);

  BorderRadius _radius;
  set radius(BorderRadius v) {
    if (v == _radius) return;
    _radius = v;
    markNeedsPaint();
  }

  double _band;
  set band(double v) {
    if (v == _band) return;
    _band = v;
    markNeedsPaint();
  }

  double _zoom;
  set zoom(double v) {
    if (v == _zoom) return;
    _zoom = v;
    markNeedsPaint();
  }

  final _outer = LayerHandle<BackdropFilterLayer>();
  final _inner = LayerHandle<BackdropFilterLayer>();
  final _outerClip = LayerHandle<ClipPathLayer>();
  final _innerClip = LayerHandle<ClipPathLayer>();

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void dispose() {
    _outer.layer = null;
    _inner.layer = null;
    _outerClip.layer = null;
    _innerClip.layer = null;
    super.dispose();
  }

  ui.ImageFilter _magnify(Offset centre, double z) {
    final m = Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..scaleByDouble(z, z, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
    return ui.ImageFilter.matrix(m.storage, filterQuality: FilterQuality.low);
  }

  Path _ring(Offset offset, double from, double to) {
    final rrect = _radius.toRRect(offset & size);
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(rrect.deflate(from))
      ..addRRect(rrect.deflate(to));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final band = _band.clamp(0.0, size.shortestSide / 3);
    if (band < 2 || size.isEmpty) {
      super.paint(context, offset);
      return;
    }
    final centre = offset + size.center(Offset.zero);
    final half = band / 2;

    // Inner half of the band: a gentle bend.
    _innerClip.layer = context.pushClipPath(
      needsCompositing,
      Offset.zero,
      offset & size,
      _ring(offset, half, band),
      (ctx, _) {
        _inner.layer = (_inner.layer ?? BackdropFilterLayer())
          ..filter = _magnify(centre, 1 + (_zoom - 1) * .45);
        ctx.pushLayer(_inner.layer!, (_, _) {}, Offset.zero);
      },
      oldLayer: _innerClip.layer,
    );
    // Outer half, at the rim: the strongest bend.
    _outerClip.layer = context.pushClipPath(
      needsCompositing,
      Offset.zero,
      offset & size,
      _ring(offset, 0, half),
      (ctx, _) {
        _outer.layer = (_outer.layer ?? BackdropFilterLayer())
          ..filter = _magnify(centre, _zoom);
        ctx.pushLayer(_outer.layer!, (_, _) {}, Offset.zero);
      },
      oldLayer: _outerClip.layer,
    );
    super.paint(context, offset);
  }
}

class _GlassPainter extends CustomPainter {
  _GlassPainter({
    required this.style,
    required this.radius,
    required this.plain,
    required this.glow,
    required this.touch,
  }) : super(repaint: Listenable.merge([glow, touch]));

  final GlassStyle style;
  final BorderRadius radius;
  final bool plain;
  final Animation<double> glow;
  final ValueListenable<Offset?> touch;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = radius.toRRect(rect);

    // Tint: nearly clear, a touch lighter at the top.
    canvas.drawRRect(
      rrect,
      plain
          ? (Paint()..color = style.solid)
          : (Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [style.tintTop, style.tintBottom],
              ).createShader(rect)),
    );

    canvas.save();
    canvas.clipRRect(rrect);
    if (!plain) {
      // Depth: a faint shade just inside the rim...
      canvas.drawRRect(
        rrect.deflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = style.shade
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      // ...and light pooled inside the top edge and, softer, the bottom.
      _innerGlow(canvas, rrect, style.glow, const Offset(0, 8), 12, 10);
      _innerGlow(
        canvas,
        rrect,
        style.glow.withValues(alpha: style.glow.a * .6),
        const Offset(0, -8),
        14,
        10,
      );
    }

    // Touch illumination.
    final g = glow.value;
    if (g > 0) {
      final center = touch.value ?? rect.center;
      final r = size.shortestSide * 1.1;
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: .55 * g),
              Colors.white.withValues(alpha: .16 * g),
              Colors.white.withValues(alpha: 0),
            ],
            stops: const [0, .6, 1],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }
    canvas.restore();

    // Specular rim: bright at the top-left and bottom-right corners.
    final rimRect = rrect.deflate(style.rimWidth / 2);
    canvas.drawRRect(
      rimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = style.rimWidth
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: plain
              ? const [Color(0x33A07A50), Color(0x1AA07A50)]
              : [
                  style.rimBright,
                  style.rimDim,
                  style.rimDim,
                  style.rimBright.withValues(alpha: style.rimBright.a * .8),
                ],
          stops: plain ? null : const [0, .32, .62, 1],
        ).createShader(rect),
    );
    if (!plain) {
      // A hair of shadow outside the rim separates it from light content.
      canvas.drawRRect(
        rrect.inflate(.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = const Color(0x1A2B1A12),
      );
    }
  }

  /// A CSS `inset` shadow with a negative spread: a soft band of [color]
  /// along the edge facing away from [offset].
  void _innerGlow(
    Canvas canvas,
    RRect rrect,
    Color color,
    Offset offset,
    double blur,
    double spread,
  ) {
    final hole = rrect.inflate(spread).shift(offset);
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rrect.outerRect.inflate(blur * 2 + spread))
      ..addRRect(hole);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          Shadow.convertRadiusToSigma(blur),
        ),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) =>
      old.style != style || old.radius != radius || old.plain != plain;
}

/// Drop shadows painted only outside the shape, as CSS does, so they never
/// show through the glass and dirty it.
class _ShadowPainter extends CustomPainter {
  const _ShadowPainter(this.shadows, this.radius);

  final List<BoxShadow> shadows;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = radius.toRRect(Offset.zero & size);
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(rrect.outerRect.inflate(80))
        ..addRRect(rrect),
    );
    for (final s in shadows) {
      canvas.drawRRect(
        rrect.shift(s.offset).inflate(s.spreadRadius),
        Paint()
          ..color = s.color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShadowPainter old) =>
      old.shadows != shadows || old.radius != radius;
}
