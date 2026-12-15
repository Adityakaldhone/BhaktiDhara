import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/design/bhakti_tokens.dart';
import '../../core/image_decode.dart';
import '../../core/theme/app_fonts.dart';
import '../../domain/entities/media_feed.dart';
import '../../services/app_open_ad_service.dart';
import '../../services/backend_service.dart';
import '../../services/card_share_service.dart';
import '../../services/interstitial_ad_service.dart';
import '../providers/ads_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';

String _t(String lang, {required String en, required String hi, required String mr}) => switch (lang) {
  'en' => en,
  'mr' => mr,
  _ => hi,
};

/// "24 वॉलपेपर" / "24 wallpapers".
String wallpaperCountLabel(String lang, int n) =>
    lang == 'en' ? '$n wallpaper${n == 1 ? '' : 's'}' : '$n वॉलपेपर';

TextStyle _title(double size, {Color color = BhaktiColors.ink}) =>
    AppFonts.tiroDevanagariMarathi(fontSize: size, height: 1.3, color: color);

TextStyle _body(double size, {FontWeight weight = FontWeight.w500, Color color = BhaktiColors.ink}) =>
    AppFonts.mukta(fontSize: size, fontWeight: weight, color: color, height: 1.3);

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

/// A round back button that reads on the ivory ground.
class _BackButton extends StatelessWidget {
  const _BackButton({this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onDark ? Colors.black.withValues(alpha: 0.45) : BhaktiColors.surface,
      shape: CircleBorder(side: BorderSide(color: onDark ? Colors.white24 : BhaktiColors.hairline)),
      child: IconButton(
        key: const Key('wallpaper-back'),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: Icon(Icons.arrow_back_rounded, color: onDark ? Colors.white : BhaktiColors.ink),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 18, 18),
      child: Row(
        children: [
          const _BackButton(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _title(28), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(subtitle, style: _body(15.5, color: BhaktiColors.inkMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A message with an optional retry, for empty and failed states.
class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.onRetry, this.retryLabel});

  final String text;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center, style: _body(17, color: BhaktiColors.inkMuted)),
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('wallpaper-retry'),
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: BhaktiColors.ink,
                foregroundColor: BhaktiColors.surface,
                minimumSize: const Size(0, 48),
                shape: const StadiumBorder(),
              ),
              child: Text(retryLabel ?? '', style: _body(16, weight: FontWeight.w700, color: BhaktiColors.surface)),
            ),
          ],
        ],
      ),
    );
  }
}

Widget _thumb(String url, {int decodeWidth = 360}) => CachedNetworkImage(
  imageUrl: url,
  fit: BoxFit.cover,
  memCacheWidth: decodeWidth,
  fadeInDuration: const Duration(milliseconds: 180),
  placeholder: (_, _) => const ColoredBox(color: BhaktiColors.surfaceWarm),
  errorWidget: (_, _, _) => const ColoredBox(
    color: BhaktiColors.surfaceWarm,
    child: Center(child: Icon(Icons.image_not_supported_outlined, color: BhaktiColors.inkMuted)),
  ),
);

// ── 1. The deity grid ────────────────────────────────────────────────────────

/// Every wallpaper category, two to a row, each with its cover and count.
class WallpaperCategoriesScreen extends ConsumerStatefulWidget {
  const WallpaperCategoriesScreen({super.key, this.source = 'today'});

  final String source;

  @override
  ConsumerState<WallpaperCategoriesScreen> createState() => _WallpaperCategoriesScreenState();
}

class _WallpaperCategoriesScreenState extends ConsumerState<WallpaperCategoriesScreen> {
  @override
  void initState() {
    super.initState();
    BackendService.trackEvent('wallpapers_open', props: {'source': widget.source});
  }

  Future<void> _refresh() async {
    ref.invalidate(wallpaperCatalogProvider);
    try {
      await ref.read(wallpaperCatalogProvider.future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final catalog = ref.watch(wallpaperCatalogProvider);
    final categories = catalog.valueOrNull?.categories ?? const <WallpaperCategory>[];
    return Scaffold(
      key: const Key('wallpaper-categories'),
      backgroundColor: BhaktiColors.ground,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: BhaktiColors.saffronText,
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  title: _t(lang, en: 'Wallpapers', hi: 'वॉलपेपर', mr: 'वॉलपेपर'),
                  subtitle: _t(lang, en: 'Choose a deity', hi: 'देवता चुनें', mr: 'देवता निवडा'),
                ),
              ),
              if (categories.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: catalog.isLoading
                        ? const CircularProgressIndicator(color: BhaktiColors.saffronText)
                        : _Notice(
                            text: catalog.hasError
                                ? _t(lang, en: 'Could not load wallpapers', hi: 'वॉलपेपर लोड नहीं हुए', mr: 'वॉलपेपर लोड झाले नाहीत')
                                : _t(lang, en: 'New wallpapers coming soon', hi: 'नए वॉलपेपर जल्द आ रहे हैं', mr: 'नवीन वॉलपेपर लवकरच'),
                            retryLabel: _t(lang, en: 'Try again', hi: 'फिर कोशिश करें', mr: 'पुन्हा प्रयत्न करा'),
                            onRetry: catalog.hasError ? _refresh : null,
                          ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, 24 + MediaQuery.paddingOf(context).bottom),
                  sliver: SliverGrid.builder(
                    itemCount: categories.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.6,
                    ),
                    itemBuilder: (context, i) => _CategoryTile(category: categories[i], lang: lang),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.lang});

  final WallpaperCategory category;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final name = category.name(lang);
    final count = wallpaperCountLabel(lang, category.count);
    return Semantics(
      button: true,
      label: '$name, $count',
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('wallpaper-category-${category.slug}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => WallpaperCategoryScreen(category: category)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(BhaktiRadii.tile),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33501E0A), blurRadius: 26, offset: Offset(0, 14), spreadRadius: -18),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(BhaktiRadii.tile),
                  child: SizedBox.expand(
                    child: category.cover == null
                        ? const ColoredBox(color: BhaktiColors.surfaceWarm)
                        : _thumb(category.cover!.thumbUrl),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(name, style: _title(18), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(count, style: _body(14.5, color: BhaktiColors.inkMuted), maxLines: 1),
          ],
        ),
      ),
    );
  }
}

// ── 2. One deity's wallpapers ────────────────────────────────────────────────

class WallpaperCategoryScreen extends ConsumerStatefulWidget {
  const WallpaperCategoryScreen({super.key, required this.category});

  final WallpaperCategory category;

  @override
  ConsumerState<WallpaperCategoryScreen> createState() => _WallpaperCategoryScreenState();
}

class _WallpaperCategoryScreenState extends ConsumerState<WallpaperCategoryScreen> {
  final _scroll = ScrollController();

  String get _slug => widget.category.slug;

  @override
  void initState() {
    super.initState();
    BackendService.trackEvent('wallpaper_category_open', item: _slug);
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 600) {
        ref.read(wallpaperCategoryFeedProvider(_slug).notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final feed = ref.watch(wallpaperCategoryFeedProvider(_slug));
    final notifier = ref.read(wallpaperCategoryFeedProvider(_slug).notifier);
    final now = DateTime.now();
    final decode = screenDecodeWidth(context, scale: 0.34, max: 480);
    return Scaffold(
      key: Key('wallpaper-category-screen-$_slug'),
      backgroundColor: BhaktiColors.ground,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: BhaktiColors.saffronText,
          onRefresh: notifier.retry,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _Header(
                  title: widget.category.name(lang),
                  subtitle: wallpaperCountLabel(lang, widget.category.count),
                ),
              ),
              if (feed.items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: feed.failed
                        ? _Notice(
                            text: _t(lang, en: 'Could not load wallpapers', hi: 'वॉलपेपर लोड नहीं हुए', mr: 'वॉलपेपर लोड झाले नाहीत'),
                            retryLabel: _t(lang, en: 'Try again', hi: 'फिर कोशिश करें', mr: 'पुन्हा प्रयत्न करा'),
                            onRetry: notifier.retry,
                          )
                        : feed.loading
                        ? const CircularProgressIndicator(color: BhaktiColors.saffronText)
                        : _Notice(text: _t(lang, en: 'No wallpapers here yet', hi: 'अभी यहाँ वॉलपेपर नहीं हैं', mr: 'इथे अजून वॉलपेपर नाहीत')),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  sliver: SliverGrid.builder(
                    itemCount: feed.items.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 9 / 16,
                    ),
                    itemBuilder: (context, i) {
                      final w = feed.items[i];
                      return Semantics(
                        button: true,
                        label: '${widget.category.name(lang)} ${i + 1}',
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: Key('wallpaper-tile-${w.id}'),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => WallpaperViewerScreen(category: widget.category, initialIndex: i),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Hero(tag: 'wallpaper-${w.id}', child: _thumb(w.thumbUrl, decodeWidth: decode)),
                                if (w.isNew(now))
                                  Positioned(
                                    left: 6,
                                    top: 6,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: BhaktiColors.surface,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                                        child: Text(
                                          _t(lang, en: 'New', hi: 'नया', mr: 'नवीन'),
                                          style: _body(12.5, weight: FontWeight.w800, color: BhaktiColors.deepSaffron),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(0, 16, 0, 24 + MediaQuery.paddingOf(context).bottom),
                  child: feed.items.isNotEmpty && feed.loading
                      ? const Center(child: CircularProgressIndicator(color: BhaktiColors.saffronText))
                      : feed.items.isNotEmpty && feed.failed
                      ? Center(
                          child: TextButton(
                            onPressed: notifier.loadMore,
                            child: Text(
                              _t(lang, en: 'Load more', hi: 'और दिखाएँ', mr: 'आणखी दाखवा'),
                              style: _body(16, weight: FontWeight.w700, color: BhaktiColors.saffronText),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 3. Full screen: swipe, set, save, share ──────────────────────────────────

class WallpaperViewerScreen extends ConsumerStatefulWidget {
  const WallpaperViewerScreen({super.key, required this.category, required this.initialIndex});

  final WallpaperCategory category;
  final int initialIndex;

  @override
  ConsumerState<WallpaperViewerScreen> createState() => _WallpaperViewerScreenState();
}

class _WallpaperViewerScreenState extends ConsumerState<WallpaperViewerScreen> {
  late final PageController _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  bool _busy = false;

  String get _slug => widget.category.slug;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Wallpaper? get _current {
    final items = ref.read(wallpaperCategoryFeedProvider(_slug)).items;
    return _index < items.length ? items[_index] : null;
  }

  void _onPage(int i) {
    setState(() => _index = i);
    final feed = ref.read(wallpaperCategoryFeedProvider(_slug));
    if (i >= feed.items.length - 3) ref.read(wallpaperCategoryFeedProvider(_slug).notifier).loadMore();
  }

  Future<File> _download(String lang) async {
    final current = _current;
    if (current == null) throw StateError('nothing to download');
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
    return DefaultCacheManager().getSingleFile(current.hdUrl);
  }

  Future<void> _set(String lang) async {
    final target = await showModalBottomSheet<WallpaperTarget>(
      context: context,
      backgroundColor: BhaktiColors.ground,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (_) => _TargetSheet(lang: lang),
    );
    if (target == null || !mounted) return;
    await _run(lang, () async {
      final file = await _download(lang);
      final ads = AppOpenAdService.instance;
      if (!await ads.runSuppressingResume(() => WallpaperSetter.apply(file.path, target))) {
        throw StateError('set failed');
      }
      // Android 12+ re-colours the system for the new wallpaper and recreates
      // this screen a moment later. That pause is not the devotee leaving the
      // app, so it must not bring up the app-open ad.
      unawaited(ads.runSuppressingResume(() => Future<void>.delayed(const Duration(seconds: 5))));
      BackendService.trackEvent('wallpaper_set', item: '${_current?.id}', props: {'target': target.name, 'category': _slug});
      return _t(lang, en: 'Wallpaper set', hi: 'वॉलपेपर लग गया', mr: 'वॉलपेपर लावला');
    });
  }

  Future<void> _save(String lang) async {
    await _run(lang, () async {
      final granted = await AppOpenAdService.instance.runSuppressingResume(
        () async => await Gal.hasAccess(toAlbum: true) || await Gal.requestAccess(toAlbum: true),
      );
      if (!granted) throw StateError('no gallery access');
      final file = await _download(lang);
      await Gal.putImageBytes(
        await file.readAsBytes(),
        album: 'BhaktiDhara',
        name: 'bhaktidhara_wallpaper_${_current?.id}',
      );
      BackendService.trackEvent('wallpaper_save', item: '${_current?.id}', props: {'category': _slug});
      return _t(lang, en: 'Saved to gallery', hi: 'गैलरी में सेव हो गया', mr: 'गॅलरीमध्ये सेव्ह झाले');
    });
  }

  Future<void> _share(String lang, Rect? origin) async {
    await _run(lang, () async {
      final file = await _download(lang);
      final text = '🙏 ${widget.category.name(lang)}\n\n${CardShareService.playStoreLink(medium: 'wallpaper', campaign: 'wallpapers')}';
      await AppOpenAdService.instance.runSuppressingResume(
        () => SharePlus.instance.share(
          ShareParams(files: [XFile(file.path, mimeType: 'image/jpeg')], text: text, sharePositionOrigin: origin),
        ),
      );
      BackendService.trackEvent('wallpaper_share', item: '${_current?.id}', props: {'category': _slug});
      return null;
    }, countDownload: false);
  }

  Future<void> _run(String lang, Future<String?> Function() action, {bool countDownload = true}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final id = _current?.id;
    try {
      final message = await action();
      if (countDownload && id != null) ref.read(mediaFeedRepositoryProvider).recordDownload(id);
      messenger?.hideCurrentSnackBar();
      if (message != null) messenger?.showSnackBar(SnackBar(content: Text(message)));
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
    final feed = ref.watch(wallpaperCategoryFeedProvider(_slug));
    final items = feed.items;
    final total = widget.category.count > items.length ? widget.category.count : items.length;
    final decode = screenDecodeWidth(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: const Key('wallpaper-viewer'),
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pages,
              itemCount: items.length,
              onPageChanged: _onPage,
              itemBuilder: (context, i) {
                final w = items[i];
                final thumb = _thumb(w.thumbUrl, decodeWidth: screenDecodeWidth(context, scale: 0.34, max: 480));
                return Hero(
                  tag: 'wallpaper-${w.id}',
                  child: CachedNetworkImage(
                    imageUrl: w.hdUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: decode,
                    placeholder: (_, _) => thumb,
                    errorWidget: (_, _, _) => thumb,
                  ),
                );
              },
            ),
            // Soft shade under the controls so they read on any wallpaper.
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 260,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0x8C140A05)],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const _BackButton(onDark: true),
                        const Spacer(),
                        if (items.isNotEmpty)
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              child: Text(
                                '${_index + 1} / $total',
                                key: const Key('wallpaper-counter'),
                                style: _body(15, weight: FontWeight.w700, color: Colors.white),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _RoundAction(
                          key: const Key('wallpaper-save'),
                          icon: Icons.download_rounded,
                          label: _t(lang, en: 'Save', hi: 'सेव', mr: 'जतन'),
                          onTap: _busy ? null : () => _save(lang),
                        ),
                        const SizedBox(width: 18),
                        Builder(
                          builder: (context) => _RoundAction(
                            key: const Key('wallpaper-share'),
                            icon: Icons.share_rounded,
                            label: _t(lang, en: 'Share', hi: 'शेयर', mr: 'शेअर'),
                            onTap: _busy
                                ? null
                                : () {
                                    final box = context.findRenderObject() as RenderBox?;
                                    _share(lang, box == null ? null : box.localToGlobal(Offset.zero) & box.size);
                                  },
                          ),
                        ),
                      ],
                    ),
                    if (WallpaperSetter.supported) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 58,
                        child: FilledButton(
                          key: const Key('wallpaper-set'),
                          onPressed: _busy || items.isEmpty ? null : () => _set(lang),
                          style: FilledButton.styleFrom(
                            backgroundColor: BhaktiColors.surface,
                            foregroundColor: BhaktiColors.ink,
                            disabledBackgroundColor: BhaktiColors.surface.withValues(alpha: 0.7),
                            shape: const StadiumBorder(),
                          ),
                          child: _busy
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2.5, color: BhaktiColors.ink),
                                )
                              : Text(
                                  _t(lang, en: 'Set as wallpaper', hi: 'वॉलपेपर लगाएँ', mr: 'वॉलपेपर लावा'),
                                  style: _body(18, weight: FontWeight.w800),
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

class _RoundAction extends StatelessWidget {
  const _RoundAction({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 76,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.5),
                  border: Border.all(color: Colors.white38),
                ),
                child: SizedBox(width: 54, height: 54, child: Icon(icon, color: Colors.white, size: 24)),
              ),
              const SizedBox(height: 4),
              Text(label, style: _body(14.5, weight: FontWeight.w700, color: Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Where should it go?": home screen, lock screen or both, then "Set".
class _TargetSheet extends StatefulWidget {
  const _TargetSheet({required this.lang});

  final String lang;

  @override
  State<_TargetSheet> createState() => _TargetSheetState();
}

class _TargetSheetState extends State<_TargetSheet> {
  WallpaperTarget _target = WallpaperTarget.both;

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    final options = [
      (WallpaperTarget.home, Icons.smartphone_rounded, _t(lang, en: 'Home screen', hi: 'होम स्क्रीन', mr: 'मुख्य स्क्रीन')),
      (WallpaperTarget.lock, Icons.lock_outline_rounded, _t(lang, en: 'Lock screen', hi: 'लॉक स्क्रीन', mr: 'लॉक स्क्रीन')),
      (WallpaperTarget.both, Icons.phone_android_rounded, _t(lang, en: 'Both', hi: 'दोनों', mr: 'दोन्ही')),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _t(lang, en: 'Where should it go?', hi: 'कहाँ लगाएँ?', mr: 'कुठे लावायचा?'),
              style: _title(22),
            ),
            const SizedBox(height: 12),
            for (final (target, icon, label) in options) ...[
              Material(
                color: _target == target ? BhaktiColors.surfaceWarm : BhaktiColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: _target == target ? BhaktiColors.ringPuja : BhaktiColors.hairline),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: Key('wallpaper-target-${target.name}'),
                  onTap: () => setState(() => _target = target),
                  child: SizedBox(
                    height: 60,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Icon(icon, color: BhaktiColors.deepSaffron),
                          const SizedBox(width: 14),
                          Expanded(child: Text(label, style: _body(17, weight: FontWeight.w700))),
                          if (_target == target) const Icon(Icons.check_rounded, color: BhaktiColors.deepSaffron),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 6),
            SizedBox(
              height: 56,
              child: FilledButton(
                key: const Key('wallpaper-apply'),
                onPressed: () => Navigator.of(context).pop(_target),
                style: FilledButton.styleFrom(
                  backgroundColor: BhaktiColors.ink,
                  foregroundColor: BhaktiColors.surface,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  _t(lang, en: 'Set', hi: 'लगाएँ', mr: 'लावा'),
                  style: _body(18, weight: FontWeight.w800, color: BhaktiColors.surface),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
