import 'dart:convert';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_android/webview_flutter_android.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../core/image_decode.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/youtube_embed_guard.dart';
import '../../domain/entities/media_feed.dart';
import '../../services/backend_service.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';
import '../widgets/watch/watch_ui.dart';
import 'watch_channel_screen.dart';

const String _kEmbedOrigin = 'https://com.kaldhone.bhaktidhara';

/// Watching. A short opens the Shorts-style pager: one short per screen,
/// swipe up for the next, the channel under it. A long video opens a watch
/// page like YouTube's: the player stays on top and the videos after it are a
/// list that scrolls on its own; tapping one plays it. Nothing is ever drawn
/// over the player (YouTube's embed rules). The tab bar is hidden.
class WatchFeedScreen extends ConsumerStatefulWidget {
  /// A server feed that keeps loading as the devotee goes on.
  const WatchFeedScreen({
    super.key,
    required WatchQuery this.query,
    this.initialIndex = 0,
    this.title,
    this.fromFirstUnseen = false,
  }) : videos = null;

  /// A fixed list, such as the watch history.
  const WatchFeedScreen.list({super.key, required List<WatchVideo> this.videos, this.initialIndex = 0, this.title})
    : query = null,
      fromFirstUnseen = false;

  final WatchQuery? query;
  final List<WatchVideo>? videos;

  /// Where in the whole feed (shorts and long videos together) to start.
  final int initialIndex;

  /// "See all", a kind or a deity: start at the first video not seen yet
  /// rather than at [initialIndex].
  final bool fromFirstUnseen;

  /// Shown in the top bar; worked out from [query] when null.
  final String? title;

  static Future<void> open(
    BuildContext context, {
    WatchQuery? query,
    List<WatchVideo>? videos,
    int? index,
    String? title,
    bool replace = false,
  }) {
    HapticFeedback.selectionClick();
    final route = MaterialPageRoute<void>(
      builder: (_) => query != null
          ? WatchFeedScreen(query: query, initialIndex: index ?? 0, title: title, fromFirstUnseen: index == null)
          : WatchFeedScreen.list(videos: videos ?? const [], initialIndex: index ?? 0, title: title),
    );
    // The root navigator covers the dashboard's tab bar.
    final nav = Navigator.of(context, rootNavigator: true);
    return replace ? nav.pushReplacement(route) : nav.push(route);
  }

  @override
  ConsumerState<WatchFeedScreen> createState() => _WatchFeedScreenState();
}

class _WatchFeedScreenState extends ConsumerState<WatchFeedScreen> with WidgetsBindingObserver {
  final _viewed = <int>{};
  bool _appVisible = true;

  /// Shorts pager or watch page, decided by the video that was tapped.
  late final bool _shorts;
  late final int _startId;

  PageController? _pages;
  int _currentShort = 0;

  /// The long video playing on the watch page.
  WatchVideo? _playing;
  final _list = ScrollController();

  /// Where each video started, read once from the history when it opens.
  final _resumeAt = <int, int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final all = _allItems();
    final seen = ref.read(watchSeenProvider);
    final WatchVideo? first;
    if (widget.fromFirstUnseen && _onceOnly) {
      first = all.where((v) => !seen.contains(v.id)).firstOrNull;
    } else {
      final start = widget.initialIndex.clamp(0, all.isEmpty ? 0 : all.length - 1);
      first = all.isEmpty ? null : all[start];
    }
    _shorts = first?.vertical ?? widget.query?.format != 'long';
    _startId = first?.id ?? -1;
    final items = _items();
    if (_shorts) {
      _currentShort = _shortList(items).indexWhere((v) => v.id == _startId).clamp(0, 1 << 30);
      _pages = PageController(initialPage: _currentShort);
    } else {
      _playing = first;
    }
    BackendService.trackEvent('watch_feed_open', item: _shorts ? 'short' : 'long');
    _syncWakelock();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final v = _shorts ? _shortList(_items()).elementAtOrNull(_currentShort) : _playing;
      if (v != null) _shown(v);
    });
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
    (_appVisible ? WakelockPlus.enable() : WakelockPlus.disable()).catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb) WakelockPlus.disable().catchError((_) {});
    _pages?.dispose();
    _list.dispose();
    super.dispose();
  }

  /// The whole feed as loaded, seen videos included.
  List<WatchVideo> _allItems() {
    final query = widget.query;
    return query != null ? ref.read(watchFeedProvider(query)).items : widget.videos!;
  }

  /// The endless feed shows each video once: one that came on screen in an
  /// earlier visit is left out. A channel, a search and the history (a fixed
  /// list) show everything. What comes on screen now stays, so the pages
  /// don't shift under the devotee, and so does the video that was tapped.
  bool get _onceOnly {
    final q = widget.query;
    return q != null && q.channel.isEmpty && q.q.isEmpty;
  }

  List<WatchVideo> _unseen(List<WatchVideo> all, Set<int> seen) {
    if (!_onceOnly) return all;
    return [
      for (final v in all)
        if (!seen.contains(v.id) || v.id == _startId || _viewed.contains(v.id)) v,
    ];
  }

  List<WatchVideo> _items() => _unseen(_allItems(), ref.read(watchSeenProvider));

  static List<WatchVideo> _shortList(List<WatchVideo> items) => [
    for (final v in items)
      if (v.vertical) v,
  ];

  void _loadMore() {
    final query = widget.query;
    if (query != null) ref.read(watchFeedProvider(query).notifier).loadMore();
  }

  /// A video came on screen: count the view once and put it in the history.
  void _shown(WatchVideo video) {
    if (_viewed.add(video.id)) {
      if (_onceOnly) ref.read(watchSeenProvider.notifier).seen(video.id);
      ref.read(mediaFeedRepositoryProvider).recordView(video.id);
      ref.read(watchHistoryProvider.notifier).opened(video);
    }
  }

  /// A half-watched video goes on from where it was left; read once, before
  /// opening it moves the history.
  int _startFor(WatchVideo video) => _resumeAt.putIfAbsent(video.id, () {
    final entry = ref.read(watchHistoryProvider.notifier).entryFor(video.id);
    return entry != null && entry.resumable ? entry.position : 0;
  });

  void _progress(WatchVideo video, int pos, int dur) =>
      ref.read(watchHistoryProvider.notifier).progress(video.id, pos, dur);

  void _onShortPage(int index, List<WatchVideo> shorts) {
    setState(() => _currentShort = index);
    if (index < shorts.length) _shown(shorts[index]);
    if (index >= shorts.length - 3) _loadMore();
  }

  /// A video YouTube refuses to play here (removed, made private): move on.
  void _skipShort(int index) {
    final pages = _pages;
    if (!mounted || index != _currentShort || pages == null || !pages.hasClients) return;
    pages.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  /// On the watch page: play [video] at the top, or open a short in the pager.
  void _pick(WatchVideo video) {
    if (video.vertical) {
      final all = _allItems();
      final i = all.indexWhere((v) => v.id == video.id);
      WatchFeedScreen.open(
        context,
        query: widget.query,
        videos: widget.query == null ? all : null,
        index: i < 0 ? 0 : i,
        title: widget.title,
      );
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _playing = video);
    _shown(video);
    if (_list.hasClients) _list.jumpTo(0);
  }

  void _skipLong() {
    final current = _playing;
    if (!mounted || current == null) return;
    final next = _upNext(_items(), current).where((v) => !v.vertical).firstOrNull;
    if (next != null) _pick(next);
  }

  /// The videos after [current] in the feed, then the ones before it.
  static List<WatchVideo> _upNext(List<WatchVideo> items, WatchVideo current) {
    final i = items.indexWhere((v) => v.id == current.id);
    if (i < 0) return [...items];
    return [...items.skip(i + 1), ...items.take(i)];
  }

  String _title(String lang) {
    if (widget.title != null) return widget.title!;
    final q = widget.query;
    if (q == null) return wt(lang, en: 'Videos', hi: 'वीडियो', mr: 'व्हिडिओ');
    if (q.q.isNotEmpty) return '“${q.q}”';
    if (q.topic.isNotEmpty) return topicName(q.topic, lang);
    if (_shorts) return wt(lang, en: 'Short videos', hi: 'छोटे वीडियो', mr: 'छोटे व्हिडिओ');
    return wt(lang, en: 'Long videos', hi: 'लंबे वीडियो', mr: 'मोठे व्हिडिओ');
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final query = widget.query;
    final feed = query != null ? ref.watch(watchFeedProvider(query)) : null;
    final items = _unseen(feed?.items ?? widget.videos!, ref.watch(watchSeenProvider));
    final more = feed != null && feed.hasMore && !feed.failed;

    final Widget body;
    // Everything loaded so far was seen before: fetch further on by itself.
    final loading = feed?.loading ?? false;
    if (more && !loading && (items.isEmpty || (_shorts && !items.any((v) => v.vertical)))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadMore();
      });
    }
    final allSeen = items.isEmpty && (feed?.items.isNotEmpty ?? false);
    if (items.isEmpty) {
      body = loading || more
          ? const Center(child: CircularProgressIndicator(color: WatchColors.saffron))
          : _NightMessage(
              icon: feed?.failed == true
                  ? Icons.wifi_off_rounded
                  : allSeen
                  ? Icons.done_all_rounded
                  : Icons.ondemand_video_rounded,
              title: feed?.failed == true
                  ? wt(lang, en: 'Could not load videos', hi: 'वीडियो लोड नहीं हुए', mr: 'व्हिडिओ लोड झाले नाहीत')
                  : allSeen
                  ? wt(
                      lang,
                      en: 'You have seen every video here. New ones will appear as they come.',
                      hi: 'यहां के सभी वीडियो आप देख चुके हैं। नए आते ही यहां दिखेंगे।',
                      mr: 'इथले सगळे व्हिडिओ पाहून झाले. नवीन आले की इथे दिसतील.',
                    )
                  : wt(lang, en: 'No videos here yet', hi: 'अभी यहां कोई वीडियो नहीं', mr: 'इथे अजून व्हिडिओ नाहीत'),
              action: feed?.failed == true
                  ? wt(lang, en: 'Try again', hi: 'फिर कोशिश करें', mr: 'पुन्हा प्रयत्न करा')
                  : null,
              onAction: query == null ? null : () => ref.read(watchFeedProvider(query).notifier).retry(),
            );
    } else if (_shorts) {
      body = _shortsPager(lang, _shortList(items), more);
    } else {
      body = _watchPage(lang, items, more, feed?.loading ?? false);
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: WatchNight.bg,
      ),
      child: Scaffold(
        backgroundColor: WatchNight.bg,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(title: _title(lang), lang: lang),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shortsPager(String lang, List<WatchVideo> shorts, bool more) {
    if (shorts.isEmpty) {
      // A long-video feed with no shorts in it: nothing to swipe.
      return const Center(child: CircularProgressIndicator(color: WatchColors.saffron));
    }
    // The next short becomes the current one only once the swipe has settled:
    // switching players and saving the history mid-swipe made it hitch.
    return NotificationListener<ScrollEndNotification>(
      onNotification: (n) {
        final page = _pages?.hasClients == true ? _pages!.page : null;
        if (n.depth == 0 && page != null) {
          final i = page.round();
          if (i != _currentShort) _onShortPage(i, shorts);
        }
        return false;
      },
      child: PageView.builder(
        key: const Key('watch-feed'),
        controller: _pages,
        scrollDirection: Axis.vertical,
        physics: const _ShortsPagePhysics(),
        // The shorts above and below stay built, with their players loaded and
        // paused, so a swipe starts the next one at once instead of on black.
        allowImplicitScrolling: true,
        // One extra page at the end: a spinner while more load, then the end.
        itemCount: shorts.length + 1,
        itemBuilder: (context, i) {
          if (i >= shorts.length) {
            if (more) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
              return const Center(child: CircularProgressIndicator(color: WatchColors.saffron));
            }
            return _EndCard(lang: lang, onRestart: () => _pages?.jumpToPage(0));
          }
          final video = shorts[i];
          final near = _appVisible && (i - _currentShort).abs() <= 1;
          return LayoutBuilder(
            key: ValueKey('watch-video-${video.id}'),
            builder: (context, box) {
              // As big as fits with the channel row under it.
              var h = box.maxHeight - _ChannelRow.height - 8;
              var w = h * 9 / 16;
              if (w > box.maxWidth) {
                w = box.maxWidth;
                h = w * 16 / 9;
              }
              return Column(
                children: [
                  _Frame(
                    video: video,
                    width: w,
                    height: h,
                    child: near
                        ? _InlinePlayer(
                            key: ValueKey('player-${video.id}'),
                            video: video,
                            active: i == _currentShort,
                            startAt: _startFor(video),
                            onUnplayable: () => _skipShort(i),
                            onProgress: (pos, dur) => _progress(video, pos, dur),
                          )
                        : _Poster(video: video),
                  ),
                  const SizedBox(height: 8),
                  _ChannelRow(video: video, lang: lang),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _watchPage(String lang, List<WatchVideo> items, bool more, bool loading) {
    final video = _playing ?? items.first;
    final next = _upNext(items, video);
    final w = MediaQuery.sizeOf(context).width;
    return Column(
      key: const Key('watch-page'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The player stays put; only the list under it scrolls.
        _Frame(
          video: video,
          width: w,
          height: w * 9 / 16,
          child: _appVisible
              ? _InlinePlayer(
                  key: ValueKey('player-${video.id}'),
                  video: video,
                  startAt: _startFor(video),
                  onUnplayable: _skipLong,
                  onProgress: (pos, dur) => _progress(video, pos, dur),
                )
              : _Poster(video: video),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.extentAfter < 600) _loadMore();
              return false;
            },
            child: ListView.builder(
              key: const Key('watch-upnext-list'),
              controller: _list,
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: next.length + 2,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        child: Text(
                          video.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.mukta(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.4,
                          ),
                        ),
                      ),
                      _ChannelRow(video: video, lang: lang, showTitle: false),
                      const Divider(color: WatchNight.fill, height: 20),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Text(
                          wt(lang, en: 'Up next', hi: 'आगे के वीडियो', mr: 'पुढचे व्हिडिओ'),
                          style: AppFonts.martel(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                      ),
                    ],
                  );
                }
                if (i == next.length + 1) {
                  if (more && !loading) WidgetsBinding.instance.addPostFrameCallback((_) => _loadMore());
                  return more || loading
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(child: CircularProgressIndicator(color: WatchColors.saffron)),
                        )
                      : const SizedBox.shrink();
                }
                final v = next[i - 1];
                return _UpNextRow(video: v, onTap: () => _pick(v));
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// A firm, quick snap like Shorts and Reels: settles in about 0.18 s instead
/// of Flutter's slower default page spring.
class _ShortsPagePhysics extends PageScrollPhysics {
  const _ShortsPagePhysics({super.parent});

  @override
  _ShortsPagePhysics applyTo(ScrollPhysics? ancestor) => _ShortsPagePhysics(parent: buildParent(ancestor));

  static const double _stiffness = 520;

  @override
  SpringDescription get spring => SpringDescription(mass: 1, stiffness: _stiffness, damping: 2 * math.sqrt(_stiffness));
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.lang});

  final String title;
  final String lang;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          const SizedBox(width: 4),
          IconButton(
            key: const Key('watch-feed-back'),
            tooltip: wt(lang, en: 'Back', hi: 'वापस', mr: 'मागे'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.martel(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white, height: 1.3),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.video, required this.width, required this.height, required this.child});

  final WatchVideo video;
  final double width;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: Key('watch-frame-${video.id}'),
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(video.vertical ? 14 : 0),
        child: ColoredBox(color: Colors.black, child: child),
      ),
    );
  }
}

/// Who made the video. Tapping it opens all of that channel's videos.
class _ChannelRow extends StatelessWidget {
  const _ChannelRow({required this.video, required this.lang, this.showTitle = true});

  static const height = 64.0;

  final WatchVideo video;
  final String lang;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final avatar = video.channelAvatar;
    final name = video.channel.isEmpty ? 'YouTube' : video.channel;
    final canOpen = video.channelId.isNotEmpty;
    return Semantics(
      button: canOpen,
      label: canOpen ? wt(lang, en: '$name, all videos', hi: '$name, सभी वीडियो', mr: '$name, सगळे व्हिडिओ') : name,
      excludeSemantics: true,
      child: InkWell(
        key: Key('watch-channel-${video.id}'),
        onTap: canOpen ? () => WatchChannelScreen.open(context, video) : null,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: WatchNight.fill,
                  foregroundImage: avatar != null ? CachedNetworkImageProvider(avatar) : null,
                  child: Text(
                    name.characters.first,
                    style: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.mukta(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.25,
                        ),
                      ),
                      if (showTitle)
                        Text(
                          video.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.mukta(fontSize: 13, color: WatchNight.sub, height: 1.3),
                        ),
                    ],
                  ),
                ),
                if (canOpen) const Icon(Icons.chevron_right_rounded, color: WatchNight.sub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UpNextRow extends StatelessWidget {
  const _UpNextRow({required this.video, required this.onTap});

  final WatchVideo video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('watch-upnext-${video.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 128,
                height: 72,
                child: video.vertical
                    ? ColoredBox(
                        color: Colors.black,
                        child: Center(
                          child: SizedBox(width: 41, height: 72, child: WatchPoster(video: video, decodeWidth: 120)),
                        ),
                      )
                    : WatchPoster(video: video, decodeWidth: 320),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.mukta(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white, height: 1.3),
                  ),
                  Text(
                    video.channel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.mukta(fontSize: 12.5, color: WatchNight.sub, height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NightMessage extends StatelessWidget {
  const _NightMessage({
    super.key,
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.onAction,
    this.actionKey,
  });

  final IconData icon;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: WatchNight.sub, size: 56),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppFonts.martel(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white, height: 1.45),
            ),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: AppFonts.mukta(fontSize: 15, color: WatchNight.sub),
              ),
            ],
            if (action != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton(
                key: actionKey,
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: WatchColors.ink,
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  shape: const StadiumBorder(),
                  textStyle: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                child: Text(action!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.video, this.showPlay = true});

  final WatchVideo video;
  final bool showPlay;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        WatchPoster(video: video, decodeWidth: screenDecodeWidth(context)),
        if (showPlay)
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: Color(0x8C120B07), shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 40),
            ),
          ),
      ],
    );
  }
}

class _EndCard extends StatelessWidget {
  const _EndCard({required this.lang, required this.onRestart});

  final String lang;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return _NightMessage(
      key: const Key('watch-end'),
      icon: Icons.done_all_rounded,
      title: wt(lang, en: 'You have seen all the videos', hi: 'सभी वीडियो देख लिए', mr: 'सगळे व्हिडिओ पाहिले'),
      body: wt(
        lang,
        en: 'New ones will show up first',
        hi: 'नए वीडियो सबसे ऊपर आएंगे',
        mr: 'नवीन व्हिडिओ सर्वात आधी दिसतील',
      ),
      action: wt(lang, en: 'Start again', hi: 'फिर शुरू से', mr: 'पुन्हा सुरुवातीपासून'),
      onAction: onRestart,
      actionKey: const Key('watch-end-restart'),
    );
  }
}

/// HTML for the WebView: YouTube's IFrame player, or an HTML5 video for our
/// own MP4s. Both autoplay and loop, starting at [startAt] seconds. YouTube's
/// own controls and branding stay as YouTube draws them. Messages go back
/// through the `WatchPlayer` channel: `error:<code>` when YouTube won't play
/// it here, and `time:<seconds>:<length>` every few seconds while it plays.
@visibleForTesting
String watchPlayerHtml(WatchVideo video, {int startAt = 0, bool active = true}) {
  const head = '''
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>*{margin:0;padding:0;box-sizing:border-box}html,body{width:100%;height:100%;background:#000;overflow:hidden}
#player,video{width:100%;height:100%;object-fit:contain;background:#000}</style></head><body>''';
  final start = startAt < 0 ? 0 : startAt;
  if (!video.isYoutube) {
    final src = const HtmlEscape(HtmlEscapeMode.attribute).convert(video.videoUrl ?? '');
    final poster = const HtmlEscape(HtmlEscapeMode.attribute).convert(video.posterUrl ?? '');
    return '''$head<video id="v" src="$src" poster="$poster" ${active ? 'autoplay' : 'preload="auto"'} loop playsinline controls controlsList="nodownload"></video><script>
function report(m){try{WatchPlayer.postMessage(m);}catch(e){}}
var v=document.getElementById('v'),active=$active;
v.addEventListener('playing',function(){if(active)report('playing');});
window.wpActivate=function(){active=true;v.play();};
window.wpDeactivate=function(){active=false;v.pause();v.currentTime=0;};
v.addEventListener('loadedmetadata',function(){if($start>0&&$start<v.duration-5)v.currentTime=$start;});
setInterval(function(){if(!v.paused&&v.duration>0)report('time:'+Math.floor(v.currentTime)+':'+Math.floor(v.duration));},5000);
</script></body></html>''';
  }
  final id = video.youtubeId!;
  // A player off screen loads silently and pauses as soon as it can play, so
  // it is ready the moment it is swiped to (wpActivate). wpDeactivate pauses
  // it and goes back to the start, as Shorts do.
  return '''$head<div id="player"></div><script>
var tag=document.createElement('script');tag.src='https://www.youtube.com/iframe_api';document.head.appendChild(tag);
var player,created=false,ready=false,active=$active,start=$start;
function report(m){try{WatchPlayer.postMessage(m);}catch(e){}}
function go(){try{player.unMute();player.setVolume(100);player.playVideo();}catch(e){}}
function prime(){try{player.mute();player.playVideo();}catch(e){}}
window.wpActivate=function(){active=true;if(ready)go();};
window.wpDeactivate=function(){active=false;if(ready){try{player.pauseVideo();player.seekTo(0,true);}catch(e){}}};
function onYouTubeIframeAPIReady(){if(created)return;created=true;
player=new YT.Player('player',{height:'100%',width:'100%',videoId:'$id',host:'https://www.youtube.com',
playerVars:{autoplay:0,playsinline:1,rel:0,controls:1,fs:0,iv_load_policy:3,enablejsapi:1,loop:1,playlist:'$id',start:start,origin:'$_kEmbedOrigin'},
events:{onReady:function(){ready=true;if(active){go();}else{prime();}
setInterval(function(){try{if(active&&player.getPlayerState()===1){report('time:'+Math.floor(player.getCurrentTime())+':'+Math.floor(player.getDuration()));}}catch(e){}},5000);},
onStateChange:function(e){if(e.data!==1)return;if(active){report('playing');}else{try{player.pauseVideo();player.seekTo(start,true);}catch(x){}}},
onError:function(e){report('error:'+e.data);}}});}
window.onYouTubeIframeAPIReady=onYouTubeIframeAPIReady;if(window.YT&&window.YT.Player){onYouTubeIframeAPIReady();}
</script></body></html>''';
}

class _InlinePlayer extends StatefulWidget {
  const _InlinePlayer({
    super.key,
    required this.video,
    this.active = true,
    required this.startAt,
    required this.onUnplayable,
    required this.onProgress,
  });

  final WatchVideo video;

  /// On screen and playing. A player that isn't loads the video, paused and
  /// silent, so it can start the moment it comes on screen.
  final bool active;
  final int startAt;
  final VoidCallback onUnplayable;
  final void Function(int position, int duration) onProgress;

  @override
  State<_InlinePlayer> createState() => _InlinePlayerState();
}

class _InlinePlayerState extends State<_InlinePlayer> {
  WebViewController? _controller;

  /// The video has started playing on screen: until then its picture shows
  /// instead of a black player. Nothing covers it once it plays.
  bool _started = false;

  /// YouTube refused it while it was waiting off screen.
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) return;
    try {
      final PlatformWebViewControllerCreationParams params = WebViewPlatform.instance is WebKitWebViewPlatform
          ? WebKitWebViewControllerCreationParams(
              allowsInlineMediaPlayback: true,
              mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
            )
          : const PlatformWebViewControllerCreationParams();
      final controller = WebViewController.fromPlatformCreationParams(params);
      if (controller.platform is AndroidWebViewController) {
        (controller.platform as AndroidWebViewController).setMediaPlaybackRequiresUserGesture(false);
      }
      controller
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..addJavaScriptChannel('WatchPlayer', onMessageReceived: _onMessage)
        ..setNavigationDelegate(NavigationDelegate(onNavigationRequest: _onNavigation))
        ..loadHtmlString(
          watchPlayerHtml(widget.video, startAt: widget.startAt, active: widget.active),
          baseUrl: '$_kEmbedOrigin/',
        );
      _controller = controller;
    } catch (_) {
      // No WebView (tests, broken system WebView): the poster stays.
    }
  }

  @override
  void didUpdateWidget(_InlinePlayer old) {
    super.didUpdateWidget(old);
    if (old.active == widget.active) return;
    if (widget.active && _failed) {
      widget.onUnplayable();
      return;
    }
    if (!widget.active && _started) setState(() => _started = false);
    _controller?.runJavaScript(widget.active ? 'wpActivate()' : 'wpDeactivate()').catchError((_) {});
  }

  void _onMessage(JavaScriptMessage message) {
    final text = message.message;
    if (text == 'playing') {
      if (mounted && !_started && widget.active) setState(() => _started = true);
      return;
    }
    if (text.startsWith('time:')) {
      final parts = text.split(':');
      final pos = parts.length == 3 ? int.tryParse(parts[1]) : null;
      final dur = parts.length == 3 ? int.tryParse(parts[2]) : null;
      if (pos != null && dur != null) widget.onProgress(pos, dur);
      return;
    }
    if (!text.startsWith('error:')) return;
    BackendService.trackEvent('watch_unplayable', item: '${widget.video.id}');
    _failed = true;
    if (widget.active) widget.onUnplayable();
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
    if (controller == null) return _Poster(video: widget.video);
    return Stack(
      fit: StackFit.expand,
      children: [
        WebViewWidget(controller: controller),
        // Taken away the moment it plays, so YouTube's player is never covered.
        if (!_started) IgnorePointer(child: _Poster(video: widget.video, showPlay: false)),
      ],
    );
  }
}
