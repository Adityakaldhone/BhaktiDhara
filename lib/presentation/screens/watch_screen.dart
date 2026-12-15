import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_android/webview_flutter_android.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/theme/theme.dart';
import '../../core/youtube_embed_guard.dart';
import '../../domain/entities/media_feed.dart';
import '../../services/backend_service.dart';
import '../../services/card_share_service.dart';
import '../providers/bhakti_darshan_providers.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';
import '../../core/image_decode.dart';

const String _kEmbedOrigin = 'https://com.kaldhone.bhaktidhara';

String _t(
  String lang, {
  required String en,
  required String hi,
  required String mr,
}) => switch (lang) {
  'en' => en,
  'mr' => mr,
  _ => hi,
};

/// Watch tab: a vertical, swipeable feed of devotional videos. Only the video
/// on screen has a live player; it stops as soon as the tab or app is left.
class WatchScreen extends ConsumerStatefulWidget {
  const WatchScreen({super.key, required this.active});

  /// False while another dashboard tab is showing.
  final bool active;

  @override
  ConsumerState<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends ConsumerState<WatchScreen>
    with WidgetsBindingObserver {
  final _pages = PageController();
  final _viewed = <int>{};
  int _current = 0;
  bool _appVisible = true;

  bool get _playing => widget.active && _appVisible;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BackendService.trackEvent('watch_open');
    _syncWakelock();
  }

  @override
  void didUpdateWidget(WatchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _syncWakelock();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = state == AppLifecycleState.resumed;
    if (visible != _appVisible) {
      setState(() => _appVisible = visible);
      _syncWakelock();
    }
  }

  void _syncWakelock() {
    if (kIsWeb) return;
    (_playing ? WakelockPlus.enable() : WakelockPlus.disable()).catchError(
      (_) {},
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb) WakelockPlus.disable().catchError((_) {});
    _pages.dispose();
    super.dispose();
  }

  void _onPage(int index, List<WatchVideo> items) {
    setState(() => _current = index);
    if (index < items.length && _viewed.add(items[index].id)) {
      ref.read(mediaFeedRepositoryProvider).recordView(items[index].id);
    }
    if (index >= items.length - 3) {
      ref.read(watchFeedProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final feed = ref.watch(watchFeedProvider);
    final items = feed.items;

    // Count the first video as viewed once it is actually on screen.
    if (_playing &&
        items.isNotEmpty &&
        _current == 0 &&
        _viewed.add(items.first.id)) {
      ref.read(mediaFeedRepositoryProvider).recordView(items.first.id);
    }

    final Widget body;
    if (items.isEmpty && (feed.loading || (feed.hasMore && !feed.failed))) {
      body = const Center(
        child: CircularProgressIndicator(color: Colors.white70),
      );
    } else if (items.isEmpty) {
      body = _EmptyState(
        lang: lang,
        failed: feed.failed,
        onRetry: () => ref.read(watchFeedProvider.notifier).retry(),
      );
    } else {
      body = PageView.builder(
        key: ValueKey('watch-feed-${feed.deity}'),
        controller: _pages,
        scrollDirection: Axis.vertical,
        itemCount: items.length + (feed.hasMore ? 1 : 0),
        onPageChanged: (i) => _onPage(i, items),
        itemBuilder: (context, i) {
          if (i >= items.length) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white70),
            );
          }
          return _VideoPage(
            key: ValueKey('watch-video-${items[i].id}'),
            video: items[i],
            live: _playing && i == _current,
            lang: lang,
          );
        },
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: Colors.black,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _Header(
                lang: lang,
                deities: feed.deities,
                selected: feed.deity,
                onSelect: (d) {
                  _current = 0;
                  if (_pages.hasClients) _pages.jumpToPage(0);
                  ref.read(watchFeedProvider.notifier).selectDeity(d);
                },
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({
    required this.lang,
    required this.deities,
    required this.selected,
    required this.onSelect,
  });

  final String lang;
  final List<DeityCount> deities;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(allBhaktiDeitiesProvider);
    String name(String key) =>
        all.where((d) => d.matches(key)).firstOrNull?.localizedName(lang) ??
        key;
    final chips = <(String, String)>[
      ('', _t(lang, en: 'All', hi: 'सभी', mr: 'सर्व')),
      for (final d in deities) (d.deity, name(d.deity)),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 0, 8),
      child: Row(
        children: [
          Text(
            _t(lang, en: 'Watch', hi: 'देखें', mr: 'पहा'),
            style: AppFonts.mukta(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          if (deities.isNotEmpty)
            Expanded(
              child: SizedBox(
                height: 34,
                child: ListView.separated(
                  key: const Key('watch-deity-chips'),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(right: 16),
                  itemCount: chips.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final (key, label) = chips[i];
                    final on = key == selected;
                    return ChoiceChip(
                      key: Key('watch-deity-${key.isEmpty ? 'all' : key}'),
                      label: Text(label),
                      selected: on,
                      showCheckmark: false,
                      onSelected: (_) => onSelect(key),
                      labelStyle: AppFonts.mukta(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: on ? Colors.white : Colors.white70,
                      ),
                      // Material 3 chips ignore backgroundColor: set both states here.
                      color: WidgetStatePropertyAll(
                        on ? MandirTheme.primarySaffron : const Color(0xFF2A2A2A),
                      ),
                      side: BorderSide(
                        color: on ? MandirTheme.primarySaffron : Colors.white24,
                      ),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      visualDensity: VisualDensity.compact,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VideoPage extends ConsumerWidget {
  const _VideoPage({
    super.key,
    required this.video,
    required this.live,
    required this.lang,
  });

  final WatchVideo video;
  final bool live;
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final poster = video.posterUrl;
    final frame = AspectRatio(
      aspectRatio: video.vertical ? 9 / 16 : 16 / 9,
      child: live
          ? _InlinePlayer(key: ValueKey('player-${video.id}'), video: video)
          : Stack(
              fit: StackFit.expand,
              children: [
                if (poster != null)
                  CachedNetworkImage(
                    imageUrl: poster,
                    fit: BoxFit.cover,
                    memCacheWidth: screenDecodeWidth(context),
                    errorWidget: (_, _, _) =>
                        const ColoredBox(color: Color(0xFF1A1A1A)),
                  )
                else
                  const ColoredBox(color: Color(0xFF1A1A1A)),
                const Center(
                  child: Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white70,
                    size: 64,
                  ),
                ),
              ],
            ),
    );

    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Soft blurred backdrop so landscape videos don't float in black.
              if (poster != null && !video.vertical)
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Opacity(
                    opacity: 0.45,
                    // Blurred at sigma 24, so a small decode looks the same.
                    child: CachedNetworkImage(
                      imageUrl: poster,
                      fit: BoxFit.cover,
                      memCacheWidth: 160,
                    ),
                  ),
                ),
              Center(child: frame),
            ],
          ),
        ),
        _InfoBar(video: video, lang: lang),
      ],
    );
  }
}

class _InfoBar extends ConsumerWidget {
  const _InfoBar({required this.video, required this.lang});

  final WatchVideo video;
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(likedVideosProvider).contains(video.id);
    final deity = ref
        .watch(allBhaktiDeitiesProvider)
        .where((d) => d.matches(video.deity))
        .firstOrNull
        ?.localizedName(lang);
    final source = video.isYoutube
        ? 'YouTube · ${video.channel}'
        : 'BhaktiDhara';
    final series = video.series;
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (series != null)
                  Text(
                    seriesLabel(series, lang),
                    key: Key('watch-series-${video.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.mukta(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFFFC857),
                    ),
                  ),
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.mukta(
                    fontSize: 17,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [source, ?deity].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.mukta(fontSize: 13.5, color: Colors.white60),
                ),
              ],
            ),
          ),
          _Action(
            key: Key('watch-like-${video.id}'),
            icon: liked
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            color: liked ? const Color(0xFFFF453A) : Colors.white,
            label: _t(lang, en: 'Like', hi: 'पसंद', mr: 'आवडले'),
            onTap: () {
              HapticFeedback.selectionClick();
              ref.read(likedVideosProvider.notifier).toggle(video.id);
            },
          ),
          _Action(
            key: Key('watch-share-${video.id}'),
            icon: Icons.share_rounded,
            color: Colors.white,
            label: _t(lang, en: 'Share', hi: 'शेयर', mr: 'शेअर'),
            onTap: () => _share(context),
          ),
        ],
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    BackendService.trackEvent('watch_share', item: '${video.id}');
    final box = context.findRenderObject() as RenderBox?;
    final link = video.shareUrl;
    final text = [
      '🙏 ${video.title}',
      ?link,
      '',
      CardShareService.playStoreLink(),
    ].join('\n');
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: text,
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {}
  }
}

class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: onTap,
      radius: 28,
      child: SizedBox(
        width: 56,
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            Text(
              label,
              style: AppFonts.mukta(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.lang,
    required this.failed,
    required this.onRetry,
  });

  final String lang;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              failed ? Icons.wifi_off_rounded : Icons.ondemand_video_rounded,
              color: Colors.white38,
              size: 56,
            ),
            const SizedBox(height: 12),
            Text(
              failed
                  ? _t(
                      lang,
                      en: 'Could not load videos',
                      hi: 'वीडियो लोड नहीं हुए',
                      mr: 'व्हिडिओ लोड झाले नाहीत',
                    )
                  : _t(
                      lang,
                      en: 'New videos coming soon 🙏',
                      hi: 'नए वीडियो जल्द आ रहे हैं 🙏',
                      mr: 'नवीन व्हिडिओ लवकरच 🙏',
                    ),
              textAlign: TextAlign.center,
              style: AppFonts.mukta(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colors.white70,
              ),
            ),
            if (failed) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                key: const Key('watch-retry'),
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                ),
                child: Text(
                  _t(
                    lang,
                    en: 'Try again',
                    hi: 'फिर कोशिश करें',
                    mr: 'पुन्हा प्रयत्न करा',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "भक्त ध्रुव की कथा · एपिसोड 1/3".
String seriesLabel(VideoSeries series, String lang) {
  final word = _t(lang, en: 'Episode', hi: 'एपिसोड', mr: 'भाग');
  final of = series.episodes > 0 ? '/${series.episodes}' : '';
  return '📖 ${series.title} · $word ${series.episode}$of';
}

/// HTML for the WebView: YouTube's IFrame player, or an HTML5 video for our
/// own MP4s. Both autoplay with sound and loop.
@visibleForTesting
String watchPlayerHtml(WatchVideo video) {
  const head = '''
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>*{margin:0;padding:0;box-sizing:border-box}html,body{width:100%;height:100%;background:#000;overflow:hidden}
#player,video{width:100%;height:100%;object-fit:contain;background:#000}</style></head><body>''';
  if (!video.isYoutube) {
    final src = const HtmlEscape(
      HtmlEscapeMode.attribute,
    ).convert(video.videoUrl ?? '');
    final poster = const HtmlEscape(
      HtmlEscapeMode.attribute,
    ).convert(video.posterUrl ?? '');
    return '$head<video src="$src" poster="$poster" autoplay loop playsinline controls controlsList="nodownload"></video></body></html>';
  }
  final id = video.youtubeId!;
  return '''$head<div id="player"></div><script>
var tag=document.createElement('script');tag.src='https://www.youtube.com/iframe_api';document.head.appendChild(tag);
var player,created=false;
function onYouTubeIframeAPIReady(){if(created)return;created=true;
player=new YT.Player('player',{height:'100%',width:'100%',videoId:'$id',host:'https://www.youtube.com',
playerVars:{autoplay:1,mute:0,playsinline:1,rel:0,controls:1,fs:0,iv_load_policy:3,enablejsapi:1,loop:1,playlist:'$id',origin:'$_kEmbedOrigin'},
events:{onReady:function(){try{player.unMute();player.setVolume(100);player.playVideo();}catch(e){}}}});}
window.onYouTubeIframeAPIReady=onYouTubeIframeAPIReady;if(window.YT&&window.YT.Player){onYouTubeIframeAPIReady();}
</script></body></html>''';
}

class _InlinePlayer extends StatefulWidget {
  const _InlinePlayer({super.key, required this.video});

  final WatchVideo video;

  @override
  State<_InlinePlayer> createState() => _InlinePlayerState();
}

class _InlinePlayerState extends State<_InlinePlayer> {
  WebViewController? _controller;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) return;
    try {
      final PlatformWebViewControllerCreationParams params =
          WebViewPlatform.instance is WebKitWebViewPlatform
          ? WebKitWebViewControllerCreationParams(
              allowsInlineMediaPlayback: true,
              mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
            )
          : const PlatformWebViewControllerCreationParams();
      final controller = WebViewController.fromPlatformCreationParams(params);
      if (controller.platform is AndroidWebViewController) {
        (controller.platform as AndroidWebViewController)
            .setMediaPlaybackRequiresUserGesture(false);
      }
      controller
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..setNavigationDelegate(
          NavigationDelegate(onNavigationRequest: _onNavigation),
        )
        ..loadHtmlString(
          watchPlayerHtml(widget.video),
          baseUrl: '$_kEmbedOrigin/',
        );
      _controller = controller;
    } catch (_) {
      // No WebView (tests, broken system WebView): the poster stays.
    }
  }

  NavigationDecision _onNavigation(NavigationRequest request) {
    final url = request.url;
    if (isSignInUrl(url)) return NavigationDecision.prevent;
    // "Watch on YouTube" and channel links open the YouTube app.
    if (url.contains('youtube.com/watch') ||
        url.contains('youtu.be/') ||
        url.contains('youtube.com/@') ||
        url.contains('youtube.com/channel') ||
        url.contains('youtube.com/shorts')) {
      final uri = Uri.tryParse(url);
      if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
      return NavigationDecision.prevent;
    }
    return NavigationDecision.navigate;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return const ColoredBox(color: Colors.black);
    return WebViewWidget(controller: controller);
  }
}
