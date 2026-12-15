import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';
import 'pooja_status_card.dart';

class PoojaShareException implements Exception {
  const PoojaShareException(this.code);

  final String code;

  @override
  String toString() => 'PoojaShareException($code)';
}

/// Snapshots the live sanctum and builds the 1080×1920 status card.
/// Neither path runs during a normal Mandir build.
abstract final class PoojaShareRenderer {
  static const int statusWidth = 1080;
  static const int statusHeight = 1920;

  static Future<Uint8List> captureShrine(
    GlobalKey boundaryKey, {
    required Future<void> Function() ensureReady,
    bool lowMemory = false,
  }) async {
    await ensureReady();
    final boundary = _boundary(boundaryKey, 'shrine-not-ready');
    final width = boundary.size.width;
    final height = boundary.size.height;
    if (width < 8 || height < 8) {
      throw const PoojaShareException('shrine-not-ready');
    }
    final ratio = shrinePixelRatio(width, height, lowMemory: lowMemory);
    try {
      return await _capturePng(boundary, ratio);
    } catch (_) {
      // Phones short on graphics memory can fail the full-size snapshot;
      // a smaller one still makes a good card.
      final smaller = math.max(1.0, ratio * 0.6);
      if (smaller >= ratio) rethrow;
      return _capturePng(boundary, smaller);
    }
  }

  /// Snapshot scale for the shrine: about 960×1440 px, less on low-memory
  /// phones where large GPU images fail to allocate.
  @visibleForTesting
  static double shrinePixelRatio(double width, double height, {bool lowMemory = false}) =>
      math.min(960 / width, 1440 / height).clamp(lowMemory ? 1.0 : 1.5, lowMemory ? 1.75 : 2.5);

  static Future<Uint8List> _capturePng(RenderRepaintBoundary boundary, double pixelRatio) async {
    final image = await _snapshot(boundary, pixelRatio);
    try {
      return await _png(image);
    } finally {
      image.dispose();
    }
  }

  /// Directly draws the 1080×1920 status card via [ui.PictureRecorder] so
  /// preview composition does not depend on an occluded offscreen widget tree
  /// and allocates only a single 1080×1920 image buffer.
  static Future<Uint8List> renderStatusCard({
    required ui.Image shrine,
    required String deityName,
    required String lang,
  }) async {
    const logicalSize = Size(PoojaStatusCard.logicalWidth, PoojaStatusCard.logicalHeight);
    final outerRect = PoojaStatusCard.outerMargin.deflateRect(Offset.zero & logicalSize);
    final contentRect = PoojaStatusCard.innerPadding.deflateRect(outerRect);

    final style = PoojaStatusCard.deityTextStyle(lang);
    final fit = PoojaStatusCard.fitDeityName(
      text: deityName,
      style: style,
      availableWidth: contentRect.width,
      textDirection: TextDirection.ltr,
    );
    final textPainter = TextPainter(
      text: TextSpan(text: deityName, style: style.copyWith(fontSize: fit.fontSize)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: PoojaStatusCard.nameMaxLines,
      ellipsis: fit.didOverflow ? '\u2026' : null,
      locale: style.locale,
    )..layout(minWidth: contentRect.width, maxWidth: contentRect.width);

    ui.Picture? picture;
    ui.Image? image;
    try {
      final textTop = contentRect.bottom - textPainter.height;
      final dividerTop =
          textTop - PoojaStatusCard.dividerToNameGap - PoojaStatusCard.dividerHeight;
      final shrineBottom = dividerTop - PoojaStatusCard.shrineToDividerGap;
      final shrineOuterRect = Rect.fromLTRB(
        contentRect.left,
        contentRect.top,
        contentRect.right,
        shrineBottom,
      );
      final shrineInnerRect = shrineOuterRect.deflate(PoojaStatusCard.shrineInset);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.scale(PoojaStatusCard.exportPixelRatio);

      // Card background.
      canvas.drawRect(
        Offset.zero & logicalSize,
        Paint()..color = MandirTheme.backgroundCream,
      );

      // Outer golden frame (Border.all strokes inside edge).
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          outerRect,
          const Radius.circular(PoojaStatusCard.outerRadius),
        ).deflate(PoojaStatusCard.outerBorderWidth / 2),
        Paint()
          ..color = MandirTheme.goldenAccent.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = PoojaStatusCard.outerBorderWidth,
      );

      // Shrine chamber background and border.
      final shrineOuterRRect = RRect.fromRectAndRadius(
        shrineOuterRect,
        const Radius.circular(PoojaStatusCard.shrineRadius),
      );
      canvas.drawRRect(
        shrineOuterRRect,
        Paint()..color = PoojaStatusCard.shrineBackground,
      );
      canvas.drawRRect(
        shrineOuterRRect.deflate(PoojaStatusCard.shrineBorderWidth / 2),
        Paint()
          ..color = PoojaStatusCard.shrineBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = PoojaStatusCard.shrineBorderWidth,
      );

      // Clipped shrine artwork.
      if (shrine.width > 0 && shrine.height > 0 && !shrineInnerRect.isEmpty) {
        canvas.save();
        canvas.clipRRect(
          RRect.fromRectAndRadius(
            shrineInnerRect,
            const Radius.circular(PoojaStatusCard.shrineInnerRadius),
          ),
        );
        final shrineSize = Size(shrine.width.toDouble(), shrine.height.toDouble());
        final fitted = applyBoxFit(BoxFit.contain, shrineSize, shrineInnerRect.size);
        final srcRect = Alignment.center.inscribe(fitted.source, Offset.zero & shrineSize);
        final dstRect = Alignment.center.inscribe(fitted.destination, shrineInnerRect);
        canvas.drawImageRect(
          shrine,
          srcRect,
          dstRect,
          Paint()
            ..filterQuality = FilterQuality.high
            ..isAntiAlias = true,
        );
        canvas.restore();
      }

      // Golden horizontal rule.
      canvas.drawRect(
        Rect.fromLTWH(
          contentRect.left,
          dividerTop,
          contentRect.width,
          PoojaStatusCard.dividerHeight,
        ),
        Paint()..color = MandirTheme.goldenAccent.withValues(alpha: 0.9),
      );

      // Centered deity name.
      textPainter.paint(canvas, Offset(contentRect.left, textTop));

      picture = recorder.endRecording();
      image = await picture.toImage(statusWidth, statusHeight);
      picture.dispose();
      picture = null;
      return await _png(image);
    } finally {
      textPainter.dispose();
      picture?.dispose();
      image?.dispose();
    }
  }

  /// Renders [boundaryKey] and scales it to exactly 1080×1920.
  /// The boundary's child must be a 360×640 [PoojaStatusCard].
  static Future<Uint8List> captureCard(GlobalKey boundaryKey) async {
    final boundary = _boundary(boundaryKey, 'card-not-ready');
    final aspect = boundary.size.width / boundary.size.height;
    const target = PoojaStatusCard.logicalWidth / PoojaStatusCard.logicalHeight;
    if ((aspect - target).abs() > 0.02) {
      throw const PoojaShareException('card-aspect');
    }
    final image = await _snapshot(boundary, PoojaStatusCard.exportPixelRatio);
    try {
      if (image.width == statusWidth && image.height == statusHeight) {
        return await _png(image);
      }
      return await _exactStatusPng(image);
    } finally {
      image.dispose();
    }
  }

  static RenderRepaintBoundary _boundary(GlobalKey key, String code) {
    final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.attached || !boundary.hasSize) {
      throw PoojaShareException(code);
    }
    return boundary;
  }

  /// Whether [boundary] still needs painting, checked in debug builds only.
  ///
  /// debugNeedsPaint may only be read inside an assert: on the Flutter that
  /// builds production (Shorebird, 3.44.8) it reads a `late` variable set only
  /// in an assert, so release builds threw LateInitializationError here and
  /// every pooja share failed at once. Release builds answer false.
  @visibleForTesting
  static bool debugUnpainted(RenderRepaintBoundary boundary) {
    var dirty = false;
    assert(() {
      dirty = boundary.debugNeedsPaint;
      return true;
    }());
    return dirty;
  }

  static Future<ui.Image> _snapshot(RenderRepaintBoundary boundary, double pixelRatio) async {
    // Let a frame that is due (e.g. after a setState) finish painting. With
    // none pending, the on-screen boundary is already painted.
    final binding = WidgetsBinding.instance;
    if (binding.hasScheduledFrame || binding.schedulerPhase != SchedulerPhase.idle) {
      await binding.endOfFrame;
    }
    for (var attempt = 0; attempt < 15 && debugUnpainted(boundary); attempt++) {
      WidgetsBinding.instance.ensureVisualUpdate();
      await WidgetsBinding.instance.endOfFrame;
    }
    if (debugUnpainted(boundary)) {
      throw const PoojaShareException('not-painted');
    }
    return boundary.toImage(pixelRatio: pixelRatio);
  }

  static Future<Uint8List> _exactStatusPng(ui.Image source) async {
    final sourceAspect = source.width / source.height;
    if ((sourceAspect - statusWidth / statusHeight).abs() > 0.02) {
      throw const PoojaShareException('card-aspect');
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      source,
      Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      Rect.fromLTWH(0, 0, statusWidth.toDouble(), statusHeight.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(statusWidth, statusHeight);
    picture.dispose();
    try {
      return await _png(image);
    } finally {
      image.dispose();
    }
  }

  static Future<Uint8List> _png(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw const PoojaShareException('encode-failed');
    return data.buffer.asUint8List();
  }
}
