import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'pooja_status_card.dart';

class PoojaShareException implements Exception {
  const PoojaShareException(this.code);

  final String code;

  @override
  String toString() => 'PoojaShareException($code)';
}

/// Snapshots the live sanctum and the offscreen status card.
/// Neither path runs during a normal Mandir build.
abstract final class PoojaShareRenderer {
  static Future<Uint8List> captureShrine(
    GlobalKey boundaryKey, {
    required Future<void> Function() ensureReady,
  }) async {
    await ensureReady();
    final boundary = _boundary(boundaryKey, 'shrine-not-ready');
    final width = boundary.size.width;
    if (width < 8 || boundary.size.height < 8) {
      throw const PoojaShareException('shrine-not-ready');
    }
    final pixelRatio = (1000 / width).clamp(2.0, 3.0);
    final image = await _snapshot(boundary, pixelRatio);
    try {
      return await _png(image);
    } finally {
      image.dispose();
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

  static Future<ui.Image> _snapshot(RenderRepaintBoundary boundary, double pixelRatio) async {
    for (var attempt = 0; attempt < 5 && boundary.debugNeedsPaint; attempt++) {
      await WidgetsBinding.instance.endOfFrame;
    }
    if (boundary.debugNeedsPaint) {
      throw const PoojaShareException('not-painted');
    }
    return boundary.toImage(pixelRatio: pixelRatio);
  }

  static Future<Uint8List> _exactStatusPng(ui.Image source) async {
    const width = 1080;
    const height = 1920;
    final sourceAspect = source.width / source.height;
    if ((sourceAspect - width / height).abs() > 0.02) {
      throw const PoojaShareException('card-aspect');
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      source,
      Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble()),
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    try {
      final bytes = await _png(image);
      return bytes;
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
