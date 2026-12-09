import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_fonts.dart';
import '../../../core/theme/theme.dart';
import '../../../services/app_open_ad_service.dart';
import '../../../services/backend_service.dart';
import '../../../services/card_share_service.dart';
import 'pooja_share_copy.dart';
import 'pooja_share_renderer.dart';
import 'pooja_status_card.dart';

typedef PoojaImageShare = Future<void> Function({
  required Uint8List bytes,
  required String caption,
  Rect? origin,
});

/// Preview of the frozen status card, with share and copy.
///
/// Pass [readyPng] only in tests to skip the offscreen render.
class PoojaSharePreviewPage extends StatefulWidget {
  const PoojaSharePreviewPage({
    super.key,
    required this.copy,
    required this.deityName,
    required this.caption,
    required this.shrinePng,
    this.deityKey = '',
    this.readyPng,
    this.shareImage,
  });

  final PoojaShareCopy copy;
  final String deityName;
  final String caption;
  final Uint8List shrinePng;
  final String deityKey;
  final Uint8List? readyPng;
  final PoojaImageShare? shareImage;

  @override
  State<PoojaSharePreviewPage> createState() => _PoojaSharePreviewPageState();
}

class _PoojaSharePreviewPageState extends State<PoojaSharePreviewPage> {
  final _cardKey = GlobalKey();
  final _shareKey = GlobalKey();

  ui.Image? _shrine;
  Uint8List? _png;
  var _composing = true;
  var _failed = false;
  var _sharing = false;
  var _copying = false;
  var _composeLock = false;

  @override
  void initState() {
    super.initState();
    final ready = widget.readyPng;
    if (ready != null) {
      _png = ready;
      _composing = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _compose());
  }

  @override
  void dispose() {
    _shrine?.dispose();
    super.dispose();
  }

  Future<void> _compose() async {
    if (_composeLock) return;
    _composeLock = true;
    ui.Image? decoded;
    try {
      if (mounted) {
        setState(() {
          _composing = true;
          _failed = false;
          _png = null;
        });
      }
      decoded = await decodeImageFromList(widget.shrinePng);
      if (!mounted) {
        decoded.dispose();
        return;
      }
      setState(() => _shrine = decoded);
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final png = await PoojaShareRenderer.captureCard(_cardKey);
      if (!mounted) return;
      final shrine = _shrine;
      setState(() {
        _png = png;
        _shrine = null;
        _composing = false;
        _failed = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => shrine?.dispose());
    } catch (error, stack) {
      debugPrint('[PoojaShare] card render failed: $error\n$stack');
      final image = _shrine ?? decoded;
      if (!mounted) {
        image?.dispose();
        return;
      }
      setState(() {
        _shrine = null;
        _composing = false;
        _failed = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => image?.dispose());
    } finally {
      _composeLock = false;
    }
  }

  Future<void> _share() async {
    final png = _png;
    if (png == null || _sharing || _composing) return;
    _sharing = true;
    setState(() {});
    try {
      final origin = _shareOrigin();
      final sender = widget.shareImage ?? _defaultShare;
      await sender(bytes: png, caption: widget.caption, origin: origin);
      BackendService.trackEvent(
        'mandir_pooja_share',
        item: widget.deityKey,
        props: {'lang': widget.copy.lang},
      );
    } catch (error, stack) {
      debugPrint('[PoojaShare] share failed: $error\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.copy.shareFailed)));
      }
    } finally {
      _sharing = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _defaultShare({
    required Uint8List bytes,
    required String caption,
    Rect? origin,
  }) {
    return AppOpenAdService.instance.runSuppressingResume(
      () => CardShareService.shareImageFile(
        bytes: bytes,
        text: caption,
        fileStem: 'bhaktidhara_pooja',
        origin: origin,
      ),
    );
  }

  Rect? _shareOrigin() {
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.width < 1 || box.size.height < 1) {
      return null;
    }
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _copy() async {
    if (_copying || _composing || _png == null) return;
    _copying = true;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Clipboard.setData(ClipboardData(text: widget.caption));
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(widget.copy.copied)));
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(widget.copy.copyFailed)));
    } finally {
      _copying = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.copy;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (_shrine != null)
          Positioned(
            left: 0,
            top: 0,
            child: ExcludeSemantics(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
                child: RepaintBoundary(
                  key: _cardKey,
                  child: SizedBox(
                    width: PoojaStatusCard.logicalWidth,
                    height: PoojaStatusCard.logicalHeight,
                    child: PoojaStatusCard(
                      shrine: _shrine!,
                      deityName: widget.deityName,
                      lang: copy.lang,
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: Scaffold(
            backgroundColor: MandirTheme.backgroundCream,
            appBar: AppBar(
              backgroundColor: MandirTheme.backgroundCream,
              foregroundColor: MandirTheme.textDark,
              elevation: 0,
              title: Text(copy.previewTitle, style: AppFonts.mukta(fontWeight: FontWeight.w800, fontSize: 20)),
            ),
            body: Column(
              children: [
                Expanded(child: _body(copy)),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: _actions(copy),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(PoojaShareCopy copy) {
    if (_composing) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: MandirTheme.primarySaffron),
              const SizedBox(height: 16),
              Text(
                copy.preparing,
                textAlign: TextAlign.center,
                style: AppFonts.mukta(fontSize: 18, fontWeight: FontWeight.w700, color: MandirTheme.textDark),
              ),
            ],
          ),
        ),
      );
    }
    if (_failed || _png == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                copy.captureFailed,
                key: const Key('pooja-share-error'),
                textAlign: TextAlign.center,
                style: AppFonts.mukta(fontSize: 18, height: 1.35, fontWeight: FontWeight.w700, color: MandirTheme.textDark),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('pooja-share-retry'),
                onPressed: _composeLock ? null : _compose,
                style: _primaryStyle(),
                child: Text(copy.retry),
              ),
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final imageHeight = (constraints.maxWidth * 16 / 9).clamp(180.0, constraints.maxHeight * 0.78);
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          children: [
            Center(
              child: Semantics(
                image: true,
                label: '${widget.deityName}. ${copy.cardSemantics}',
                child: SizedBox(
                  height: imageHeight,
                  child: Image.memory(
                    _png!,
                    key: const Key('pooja-share-image'),
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SelectableText(
              widget.caption,
              key: const Key('pooja-share-caption'),
              textAlign: TextAlign.center,
              style: AppFonts.mukta(
                fontSize: 16,
                height: 1.45,
                color: MandirTheme.textDark,
                locale: Locale(copy.lang == 'hi' || copy.lang == 'mr' ? copy.lang : 'en'),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              copy.shareHint,
              textAlign: TextAlign.center,
              style: AppFonts.mukta(fontSize: 14, height: 1.35, color: MandirTheme.textMuted),
            ),
          ],
        );
      },
    );
  }

  Widget _actions(PoojaShareCopy copy) {
    final ready = _png != null && !_composing && !_failed;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: _shareKey,
            onPressed: ready && !_sharing ? _share : null,
            style: _primaryStyle(),
            icon: _sharing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.share_rounded),
            label: Text(
              copy.share,
              key: const Key('pooja-share-button'),
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const Key('pooja-copy-caption-button'),
            onPressed: ready && !_copying ? _copy : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: MandirTheme.secondaryMaroon,
              minimumSize: const Size.fromHeight(48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              side: const BorderSide(color: MandirTheme.secondaryMaroon, width: 1.4),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: AppFonts.mukta(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            icon: const Icon(Icons.copy_rounded),
            label: Text(copy.copyCaption, textAlign: TextAlign.center, maxLines: 2),
          ),
        ),
      ],
    );
  }

  ButtonStyle _primaryStyle() {
    return FilledButton.styleFrom(
      backgroundColor: MandirTheme.secondaryMaroon,
      foregroundColor: Colors.white,
      disabledBackgroundColor: MandirTheme.secondaryMaroon.withValues(alpha: 0.35),
      disabledForegroundColor: Colors.white70,
      minimumSize: const Size.fromHeight(52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      textStyle: AppFonts.mukta(fontSize: 18, fontWeight: FontWeight.w800),
    );
  }
}
