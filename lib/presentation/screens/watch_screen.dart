import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_fonts.dart';
import '../../domain/entities/bhakti_deity.dart';
import '../../domain/entities/media_feed.dart';
import '../../services/backend_service.dart';
import '../providers/bhakti_darshan_providers.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';
import '../widgets/watch/watch_ui.dart';
import 'watch_feed_screen.dart';
import 'watch_history_screen.dart';
import 'watch_search_screen.dart';

export 'watch_feed_screen.dart' show watchPlayerHtml;

/// Watch tab home (design "Watch J"): the newest short videos and the newest
/// long videos in two rows, then continue watching, kinds and deities. Any
/// card opens the endless full-screen feed at that video. Nothing plays here.
class WatchScreen extends ConsumerStatefulWidget {
  const WatchScreen({super.key, required this.active, this.bottomInset = 0});

  /// False while another dashboard tab is showing.
  final bool active;

  /// Room kept free at the bottom for the floating tab bar.
  final double bottomInset;

  /// How many videos each home row shows.
  static const shelfSize = 10;

  @override
  ConsumerState<WatchScreen> createState() => _WatchScreenState();
}

final _shorts = watchQuery(format: 'short');
final _longs = watchQuery(format: 'long');

class _WatchScreenState extends ConsumerState<WatchScreen> {
  @override
  void initState() {
    super.initState();
    BackendService.trackEvent('watch_open');
  }

  Future<void> _refresh() async {
    await Future.wait([
      ref.read(watchFeedProvider(_shorts).notifier).retry(),
      ref.read(watchFeedProvider(_longs).notifier).retry(),
    ]);
  }

  /// [index] is the card that was tapped; null opens from the first video not yet seen.
  void _open(WatchQuery query, int? index, {String? title}) =>
      WatchFeedScreen.open(context, query: query, index: index, title: title);

  /// The first [WatchScreen.shelfSize] videos not seen yet, each with its
  /// place in the whole feed (where the feed opens when it is tapped). Short
  /// of that, the next page is fetched.
  List<(int, WatchVideo)> _row(WatchQuery query, FeedState<WatchVideo> feed, Set<int> seen) {
    final row = [
      for (final (i, v) in feed.items.indexed)
        if (!seen.contains(v.id)) (i, v),
    ].take(WatchScreen.shelfSize).toList();
    if (row.length < WatchScreen.shelfSize && feed.hasMore && !feed.loading && !feed.failed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(watchFeedProvider(query).notifier).loadMore();
      });
    }
    return row;
  }

  void _openHistory() {
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(MaterialPageRoute<void>(builder: (_) => const WatchHistoryScreen()));
  }

  void _openSearch() {
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const WatchSearchScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final shorts = ref.watch(watchFeedProvider(_shorts));
    final longs = ref.watch(watchFeedProvider(_longs));
    final history = ref.watch(watchHistoryProvider);
    // A video seen in the feed leaves the rows too: the next ones in line move
    // up. (Its channel, search and the history still have it.)
    final seen = ref.watch(watchSeenProvider);
    final shortRow = _row(_shorts, shorts, seen);
    final longRow = _row(_longs, longs, seen);
    final resumable = history.where((e) => e.resumable).take(10).toList();

    final loading = shorts.items.isEmpty && longs.items.isEmpty && (shorts.loading || longs.loading);
    final empty = shorts.items.isEmpty && longs.items.isEmpty && !loading;

    final children = <Widget>[
      _Header(lang: lang, onSearch: _openSearch, onHistory: _openHistory),
      if (loading) ...[
        const _SkeletonShelf(vertical: true),
        const _SkeletonShelf(vertical: false),
      ] else if (empty)
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: WatchMessage(
            icon: shorts.failed || longs.failed ? Icons.wifi_off_rounded : Icons.ondemand_video_rounded,
            title: shorts.failed || longs.failed
                ? wt(lang, en: 'Could not load videos', hi: 'वीडियो लोड नहीं हुए', mr: 'व्हिडिओ लोड झाले नाहीत')
                : wt(
                    lang,
                    en: 'New videos coming soon 🙏',
                    hi: 'नए वीडियो जल्द आ रहे हैं 🙏',
                    mr: 'नवीन व्हिडिओ लवकरच 🙏',
                  ),
            action: shorts.failed || longs.failed
                ? wt(lang, en: 'Try again', hi: 'फिर कोशिश करें', mr: 'पुन्हा प्रयत्न करा')
                : null,
            onAction: _refresh,
            actionKey: const Key('watch-retry'),
          ),
        )
      else ...[
        if (shortRow.isNotEmpty)
          _Shelf(
            key: const Key('watch-shelf-short'),
            title: wt(lang, en: 'New short videos', hi: 'नए छोटे वीडियो', mr: 'नवीन छोटे व्हिडिओ'),
            subtitle: wt(lang, en: 'Just added', hi: 'अभी आए', mr: 'नुकतेच आलेले'),
            lang: lang,
            onAll: () => _open(_shorts, null),
            height: 228 + 56,
            children: [
              for (final (i, v) in shortRow)
                _VideoCard(video: v, lang: lang, width: 128, height: 228, onTap: () => _open(_shorts, i)),
            ],
          ),
        if (longRow.isNotEmpty)
          _Shelf(
            key: const Key('watch-shelf-long'),
            title: wt(lang, en: 'New long videos', hi: 'नए लंबे वीडियो', mr: 'नवीन मोठे व्हिडिओ'),
            subtitle: wt(lang, en: 'Just added', hi: 'अभी आए', mr: 'नुकतेच आलेले'),
            lang: lang,
            onAll: () => _open(_longs, null),
            height: 144 + 56,
            children: [
              for (final (i, v) in longRow)
                _VideoCard(video: v, lang: lang, width: 256, height: 144, onTap: () => _open(_longs, i)),
            ],
          ),
        if (resumable.isNotEmpty)
          _Shelf(
            key: const Key('watch-shelf-continue'),
            title: wt(lang, en: 'Continue watching', hi: 'आगे देखें', mr: 'पुढे पाहा'),
            lang: lang,
            onAll: _openHistory,
            height: 112 + 60,
            children: [
              for (final (i, e) in resumable.indexed)
                _ContinueCard(
                  entry: e,
                  onTap: () => WatchFeedScreen.open(
                    context,
                    videos: [for (final r in resumable) r.video],
                    index: i,
                    title: wt(lang, en: 'Continue watching', hi: 'आगे देखें', mr: 'पुढे पाहा'),
                  ),
                ),
            ],
          ),
        _Topics(
          lang: lang,
          counts: _merge([shorts.topics, longs.topics]),
          onOpen: (t) => _open(watchQuery(topic: t), null),
        ),
        _Deities(
          lang: lang,
          counts: _merge([shorts.deities, longs.deities]),
          onOpen: (d, name) => _open(watchQuery(deity: d), null, title: name),
        ),
      ],
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: watchStatusBar,
      child: ColoredBox(
        color: WatchColors.bg,
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            color: WatchColors.accent,
            onRefresh: _refresh,
            child: ListView(
              key: const Key('watch-home'),
              padding: EdgeInsets.only(bottom: widget.bottomInset + 24),
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// Short and long counts added together, biggest first.
List<DeityCount> _merge(List<List<DeityCount>> lists) {
  final total = <String, int>{};
  for (final list in lists) {
    for (final c in list) {
      total[c.deity] = (total[c.deity] ?? 0) + c.count;
    }
  }
  return [for (final e in total.entries) DeityCount(e.key, e.value)]..sort((a, b) => b.count.compareTo(a.count));
}

class _Header extends StatelessWidget {
  const _Header({required this.lang, required this.onSearch, required this.onHistory});

  final String lang;
  final VoidCallback onSearch;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final historyLabel = wt(lang, en: 'Watched videos', hi: 'देखे गए वीडियो', mr: 'पाहिलेले व्हिडिओ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              wt(lang, en: 'Watch', hi: 'देखें', mr: 'पहा'),
              style: AppFonts.martel(fontSize: 26, fontWeight: FontWeight.w800, color: WatchColors.ink, height: 1.3),
            ),
          ),
          WatchRoundButton(
            key: const Key('watch-search'),
            icon: Icons.search_rounded,
            label: wt(lang, en: 'Search', hi: 'खोजें', mr: 'शोधा'),
            onTap: onSearch,
          ),
          const SizedBox(width: 8),
          // The menu: one item for now, room for more later.
          PopupMenuButton<String>(
            key: const Key('watch-menu'),
            tooltip: wt(lang, en: 'Menu', hi: 'मेनू', mr: 'मेनू'),
            position: PopupMenuPosition.under,
            offset: const Offset(0, 8),
            constraints: const BoxConstraints(minWidth: 260, maxWidth: 320),
            color: WatchColors.card,
            elevation: 10,
            shadowColor: const Color(0x66502310),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: WatchColors.line),
            ),
            onSelected: (value) {
              if (value == 'history') onHistory();
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                key: const Key('watch-menu-history'),
                value: 'history',
                height: 60,
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: WatchColors.accentBg, borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.history_rounded, color: WatchColors.accent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            historyLabel,
                            style: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w800, color: WatchColors.ink),
                          ),
                          Text(
                            wt(lang, en: 'Everything you watched', hi: 'आपने जो भी देखा', mr: 'तुम्ही पाहिलेले सगळे'),
                            style: AppFonts.mukta(fontSize: 13, color: WatchColors.sub),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            child: const IgnorePointer(child: _MenuIcon()),
          ),
        ],
      ),
    );
  }
}

class _MenuIcon extends StatelessWidget {
  const _MenuIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: WatchColors.card,
        shape: BoxShape.circle,
        border: Border.all(color: WatchColors.line),
      ),
      child: const Icon(Icons.menu_rounded, size: 22, color: WatchColors.ink),
    );
  }
}

/// A section title with "see all", over a sideways row of cards.
class _Shelf extends StatelessWidget {
  const _Shelf({
    super.key,
    required this.title,
    this.subtitle,
    required this.lang,
    required this.onAll,
    required this.height,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final String lang;
  final VoidCallback onAll;
  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: title, subtitle: subtitle, lang: lang, onAll: onAll),
          const SizedBox(height: 10),
          SizedBox(
            height: height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: children.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => children[i],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.subtitle, required this.lang, this.onAll});

  final String title;
  final String? subtitle;
  final String lang;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 18, right: 8),
      child: Row(
        crossAxisAlignment: subtitle == null ? CrossAxisAlignment.center : CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: AppFonts.martel(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: WatchColors.ink,
                      height: 1.35,
                    ),
                  ),
                ),
                if (subtitle != null)
                  Text(subtitle!, style: AppFonts.mukta(fontSize: 13, color: WatchColors.sub, height: 1.3)),
              ],
            ),
          ),
          if (onAll != null)
            TextButton(
              onPressed: onAll,
              style: TextButton.styleFrom(
                foregroundColor: WatchColors.accent,
                minimumSize: const Size(44, 44),
                textStyle: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(wt(lang, en: 'See all', hi: 'सभी देखें', mr: 'सर्व पाहा')),
                  const Icon(Icons.chevron_right_rounded, size: 20),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A poster card: tall for short videos, wide for long ones.
class _VideoCard extends StatelessWidget {
  const _VideoCard({
    required this.video,
    required this.lang,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final WatchVideo video;
  final String lang;
  final double width;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: video.title,
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('watch-card-${video.id}'),
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: width,
                height: height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33782D0A), blurRadius: 18, offset: Offset(0, 10), spreadRadius: -8),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      WatchPoster(video: video, decodeWidth: (width * 2.5).round()),
                      if (isNewVideo(video)) Positioned(left: 8, top: 8, child: NewBadge(lang: lang)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                video.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w700, color: WatchColors.ink, height: 1.35),
              ),
              Text(
                video.channel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.mukta(fontSize: 13, color: WatchColors.sub, height: 1.3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.entry, required this.onTap});

  final WatchHistoryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final video = entry.video;
    return Semantics(
      button: true,
      label: video.title,
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('watch-continue-${video.id}'),
        onTap: onTap,
        child: SizedBox(
          width: 200,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(width: 200, height: 112, child: WatchPoster(video: video, decodeWidth: 500)),
              ),
              const SizedBox(height: 8),
              WatchProgressBar(value: entry.progress),
              const SizedBox(height: 6),
              Text(
                video.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w700, color: WatchColors.ink, height: 1.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "What to watch": one lane per kind that has videos.
class _Topics extends StatelessWidget {
  const _Topics({required this.lang, required this.counts, required this.onOpen});

  final String lang;
  final List<DeityCount> counts;
  final ValueChanged<String> onOpen;

  static const _tints = [Color(0xFFFFF0DD), Color(0xFFFCEBDC), Color(0xFFFFF4D6), Color(0xFFFDEFD9)];

  @override
  Widget build(BuildContext context) {
    final byTopic = {for (final c in counts) c.deity: c.count};
    final shown = [
      for (final t in watchTopics)
        if ((byTopic[t] ?? 0) > 0) t,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            title: wt(lang, en: 'What to watch?', hi: 'क्या देखें?', mr: 'काय पाहायचे?'),
            lang: lang,
          ),
          const SizedBox(height: 10),
          for (final t in shown)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Material(
                color: WatchColors.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: WatchColors.line),
                ),
                child: InkWell(
                  key: Key('watch-topic-$t'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onOpen(t),
                  child: SizedBox(
                    height: 72,
                    child: Row(
                      children: [
                        const SizedBox(width: 14),
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _tints[watchTopics.indexOf(t) % _tints.length],
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.center,
                          child: _TopicIcon(topic: t),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                topicName(t, lang),
                                style: AppFonts.mukta(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: WatchColors.ink,
                                ),
                              ),
                              Text(
                                videoCount(byTopic[t]!, lang),
                                style: AppFonts.mukta(fontSize: 13, color: WatchColors.sub),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: WatchColors.sub),
                        const SizedBox(width: 10),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TopicIcon extends StatelessWidget {
  const _TopicIcon({required this.topic});

  final String topic;

  @override
  Widget build(BuildContext context) {
    const color = WatchColors.accent;
    return switch (topic) {
      'aarti' => const Icon(Icons.local_fire_department_rounded, color: Color(0xFFE0701A), size: 28),
      'bhajan' => const Icon(Icons.music_note_rounded, color: color, size: 28),
      'katha' => const Icon(Icons.menu_book_rounded, color: Color(0xFF8A5A12), size: 26),
      _ => Text(
        'ॐ',
        style: AppFonts.martel(fontSize: 24, fontWeight: FontWeight.w800, color: color, height: 1.2),
      ),
    };
  }
}

/// "By deity": a round picture per deity that has videos.
class _Deities extends ConsumerWidget {
  const _Deities({required this.lang, required this.counts, required this.onOpen});

  final String lang;
  final List<DeityCount> counts;
  final void Function(String deity, String name) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (counts.isEmpty) return const SizedBox.shrink();
    final all = ref.watch(allBhaktiDeitiesProvider);
    BhaktiDeity? find(String key) => all.where((d) => d.matches(key)).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            title: wt(lang, en: 'By deity', hi: 'देवता अनुसार', mr: 'देवतेनुसार'),
            lang: lang,
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 104,
            child: ListView.separated(
              key: const Key('watch-deities'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: counts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, i) {
                final key = counts[i].deity;
                final deity = find(key);
                final name = deity?.localizedName(lang) ?? key;
                return Semantics(
                  button: true,
                  label: name,
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: Key('watch-deity-$key'),
                    onTap: () => onOpen(key, name),
                    child: SizedBox(
                      width: 72,
                      child: Column(
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                center: Alignment(0, -0.3),
                                colors: [Color(0xFFFFE3B0), Color(0xFFF39A3A), Color(0xFFB23A0E)],
                                stops: [0, 0.6, 1],
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: deity != null && deity.imageAsset.isNotEmpty
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Image.asset(
                                      deity.imageAsset,
                                      fit: BoxFit.cover,
                                      alignment: Alignment.topCenter,
                                      cacheWidth: 200,
                                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                    ),
                                  )
                                : Center(
                                    child: Text(
                                      name.characters.first,
                                      style: AppFonts.martel(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: AppFonts.mukta(fontSize: 13, fontWeight: FontWeight.w700, color: WatchColors.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Grey cards in the shape of a shelf while the first page loads.
class _SkeletonShelf extends StatelessWidget {
  const _SkeletonShelf({required this.vertical});

  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final (w, h) = vertical ? (128.0, 228.0) : (256.0, 144.0);
    Widget bar(double width) => Container(
      width: width,
      height: 14,
      decoration: BoxDecoration(color: WatchColors.track, borderRadius: BorderRadius.circular(7)),
    );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 22, 0, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bar(160),
            const SizedBox(height: 14),
            SizedBox(
              height: h,
              child: ListView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 4; i++)
                    Container(
                      width: w,
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(color: WatchColors.track, borderRadius: BorderRadius.circular(18)),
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
