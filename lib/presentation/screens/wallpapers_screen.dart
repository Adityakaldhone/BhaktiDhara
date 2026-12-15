import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/theme/theme.dart';
import '../../domain/entities/media_feed.dart';
import '../../services/app_open_ad_service.dart';
import '../../services/backend_service.dart';
import '../../services/interstitial_ad_service.dart';
import '../providers/bhakti_darshan_providers.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';
import '../providers/ads_provider.dart';
import '../../core/image_decode.dart';

String _t(String lang, {required String en, required String hi, required String mr}) => switch (lang) {
  'en' => en,
  'mr' => mr,
  _ => hi,
};

/// Where a wallpaper is applied.
enum WallpaperTarget { home, lock, both }

/// Sets wallpapers through Android's WallpaperManager.
abstract final class WallpaperSetter {
  static const _channel = MethodChannel('bhaktidhara/wallpaper');

  static bool get supported => !kIsWeb && Platform.isAndroid;

  static Future<bool> apply(String path, WallpaperTarget target) async {
    try {
      return await _channel.invokeMethod<bool>('setWallpaper', {'path': path, 'target': target.name}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// Grid of text-free devotional wallpapers, filterable by deity.
class WallpapersScreen extends ConsumerStatefulWidget {
  const WallpapersScreen({super.key});

  @override
  ConsumerState<WallpapersScreen> createState() => _WallpapersScreenState();
}

class _WallpapersScreenState extends ConsumerState<WallpapersScreen> {
  @override
  void initState() {
    super.initState();
    BackendService.trackEvent('wallpapers_open');
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final feed = ref.watch(wallpaperFeedProvider);
    final notifier = ref.read(wallpaperFeedProvider.notifier);
    final all = ref.watch(allBhaktiDeitiesProvider);
    String name(String key) => all.where((d) => d.matches(key)).firstOrNull?.localizedName(lang) ?? key;

    final Widget body;
    if (feed.items.isEmpty && (feed.loading || (feed.hasMore && !feed.failed))) {
      body = const Center(child: CircularProgressIndicator(color: MandirTheme.primarySaffron));
    } else if (feed.items.isEmpty) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              feed.failed
                  ? _t(lang, en: 'Could not load wallpapers', hi: 'वॉलपेपर लोड नहीं हुए', mr: 'वॉलपेपर लोड झाले नाहीत')
                  : _t(lang, en: 'New wallpapers coming soon 🙏', hi: 'नए वॉलपेपर जल्द आ रहे हैं 🙏', mr: 'नवीन वॉलपेपर लवकरच 🙏'),
              style: AppFonts.mukta(fontSize: 17, fontWeight: FontWeight.w700, color: MandirTheme.textMuted),
            ),
            if (feed.failed)
              TextButton(
                onPressed: notifier.retry,
                child: Text(_t(lang, en: 'Try again', hi: 'फिर कोशिश करें', mr: 'पुन्हा प्रयत्न करा')),
              ),
          ],
        ),
      );
    } else {
      body = NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 600) notifier.loadMore();
          return false;
        },
        child: GridView.builder(
          key: const Key('wallpaper-grid'),
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 9 / 16,
          ),
          itemCount: feed.items.length,
          itemBuilder: (context, i) {
            final w = feed.items[i];
            return GestureDetector(
              key: Key('wallpaper-${w.id}'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => WallpaperViewerScreen(wallpapers: feed.items, initialIndex: i),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CachedNetworkImage(
                  imageUrl: w.thumbUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: 360,
                  placeholder: (_, _) => const ColoredBox(color: MandirTheme.imageSurface),
                  errorWidget: (_, _, _) => const ColoredBox(color: MandirTheme.imageSurface),
                ),
              ),
            );
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: MandirTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: MandirTheme.backgroundCream,
        foregroundColor: MandirTheme.secondaryMaroon,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 4,
        title: Text(
          _t(lang, en: 'Wallpapers', hi: 'वॉलपेपर', mr: 'वॉलपेपर'),
          style: AppFonts.mukta(fontSize: 28, fontWeight: FontWeight.w800, color: MandirTheme.textDark),
        ),
      ),
      body: Column(
        children: [
          if (feed.deities.isNotEmpty)
            SizedBox(
              height: 46,
              child: ListView(
                key: const Key('wallpaper-deity-chips'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                children: [
                  for (final (key, label) in [
                    ('', _t(lang, en: 'All', hi: 'सभी', mr: 'सर्व')),
                    for (final d in feed.deities) (d.deity, name(d.deity)),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: key == feed.deity,
                        showCheckmark: false,
                        onSelected: (_) => notifier.selectDeity(key),
                        labelStyle: AppFonts.mukta(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: key == feed.deity ? Colors.white : MandirTheme.chipText,
                        ),
                        color: WidgetStatePropertyAll(
                          key == feed.deity ? MandirTheme.primarySaffron : MandirTheme.chipBackground,
                        ),
                        side: const BorderSide(color: MandirTheme.chipBorder),
                        shape: const StadiumBorder(),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// Full-screen wallpaper with "Set as wallpaper" and "Save".
class WallpaperViewerScreen extends ConsumerStatefulWidget {
  const WallpaperViewerScreen({super.key, required this.wallpapers, required this.initialIndex});

  final List<Wallpaper> wallpapers;
  final int initialIndex;

  @override
  ConsumerState<WallpaperViewerScreen> createState() => _WallpaperViewerScreenState();
}

class _WallpaperViewerScreenState extends ConsumerState<WallpaperViewerScreen> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _busy = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Wallpaper get _current => widget.wallpapers[_index];

  Future<File?> _prepare(String lang) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (ref.read(showAdsProvider)) {
      await InterstitialAdService.instance.showBeforeAction();
    }
    messenger?.showSnackBar(
      SnackBar(
        content: Text(_t(lang, en: 'Preparing image...', hi: 'इमेज तैयार हो रही है...', mr: 'इमेज तयार होत आहे...')),
        duration: const Duration(seconds: 2),
      ),
    );
    return DefaultCacheManager().getSingleFile(_current.hdUrl);
  }

  Future<void> _set(String lang) async {
    final target = await showModalBottomSheet<WallpaperTarget>(
      context: context,
      backgroundColor: const Color(0xFFFFFBF2),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (t, icon, label) in [
                (WallpaperTarget.home, Icons.home_rounded, _t(lang, en: 'Home screen', hi: 'होम स्क्रीन', mr: 'होम स्क्रीन')),
                (WallpaperTarget.lock, Icons.lock_rounded, _t(lang, en: 'Lock screen', hi: 'लॉक स्क्रीन', mr: 'लॉक स्क्रीन')),
                (WallpaperTarget.both, Icons.smartphone_rounded, _t(lang, en: 'Both', hi: 'दोनों', mr: 'दोन्ही')),
              ])
                ListTile(
                  key: Key('wallpaper-target-${t.name}'),
                  leading: Icon(icon, color: MandirTheme.primarySaffron),
                  title: Text(label, style: AppFonts.mukta(fontSize: 18, fontWeight: FontWeight.w700)),
                  onTap: () => Navigator.pop(sheet, t),
                ),
            ],
          ),
        ),
      ),
    );
    if (target == null || !mounted) return;
    await _run(lang, () async {
      final file = await _prepare(lang);
      final ok = file != null && await WallpaperSetter.apply(file.path, target);
      if (!ok) throw StateError('set failed');
      BackendService.trackEvent('wallpaper_set', item: '${_current.id}', props: {'target': target.name});
      return _t(lang, en: 'Wallpaper set ✅', hi: 'वॉलपेपर लग गया ✅', mr: 'वॉलपेपर लावला ✅');
    });
  }

  Future<void> _save(String lang) async {
    await _run(lang, () async {
      final granted = await AppOpenAdService.instance.runSuppressingResume(
        () async => await Gal.hasAccess(toAlbum: true) || await Gal.requestAccess(toAlbum: true),
      );
      if (!granted) throw StateError('no gallery access');
      final file = await _prepare(lang);
      if (file == null) throw StateError('download failed');
      await Gal.putImageBytes(
        await file.readAsBytes(),
        album: 'BhaktiDhara',
        name: 'bhaktidhara_wallpaper_${_current.id}',
      );
      BackendService.trackEvent('wallpaper_save', item: '${_current.id}');
      return _t(lang, en: 'Saved to gallery ✅', hi: 'गैलरी में सेव हो गया ✅', mr: 'गॅलरीमध्ये सेव्ह झाले ✅');
    });
  }

  Future<void> _run(String lang, Future<String> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final message = await action();
      ref.read(mediaFeedRepositoryProvider).recordDownload(_current.id);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            _t(lang, en: 'Something went wrong. Please try again.', hi: 'कुछ गड़बड़ हुई। फिर कोशिश करें।', mr: 'काहीतरी चुकले. पुन्हा प्रयत्न करा.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final buttonText = AppFonts.mukta(fontSize: 17, fontWeight: FontWeight.w800);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          automaticallyImplyLeading: false,
          // Readable on light and dark wallpapers alike.
          leading: Padding(
            padding: const EdgeInsets.all(6),
            child: Material(
              color: Colors.black.withValues(alpha: 0.45),
              shape: const CircleBorder(),
              child: IconButton(
                key: const Key('wallpaper-back'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: widget.wallpapers.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final w = widget.wallpapers[i];
                // Thumbnails reuse the grid's 360 px decode.
                final thumb = CachedNetworkImage(imageUrl: w.thumbUrl, fit: BoxFit.cover, memCacheWidth: 360);
                return CachedNetworkImage(
                  imageUrl: w.hdUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: screenDecodeWidth(context),
                  placeholder: (_, _) => thumb,
                  errorWidget: (_, _, _) => thumb,
                );
              },
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Material(
                      color: Colors.black.withValues(alpha: 0.45),
                      shape: const CircleBorder(),
                      child: IconButton(
                        key: const Key('wallpaper-save'),
                        tooltip: _t(lang, en: 'Save', hi: 'सेव', mr: 'सेव्ह'),
                        onPressed: _busy ? null : () => _save(lang),
                        icon: const Icon(Icons.download_rounded, color: Colors.white),
                        iconSize: 28,
                        padding: const EdgeInsets.all(14),
                      ),
                    ),
                    if (WallpaperSetter.supported) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: FilledButton.icon(
                            key: const Key('wallpaper-set'),
                            onPressed: _busy ? null : () => _set(lang),
                            style: FilledButton.styleFrom(
                              backgroundColor: MandirTheme.primarySaffron,
                              shape: const StadiumBorder(),
                            ),
                            icon: _busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                  )
                                : const Icon(Icons.wallpaper_rounded),
                            label: Text(
                              _t(lang, en: 'Set as wallpaper', hi: 'वॉलपेपर लगाएँ', mr: 'वॉलपेपर लावा'),
                              style: buttonText,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
