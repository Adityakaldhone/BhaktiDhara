import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cached_network_image/cached_network_image.dart';

import '../../core/theme/app_fonts.dart';
import '../../domain/entities/media_feed.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';
import '../widgets/watch/watch_ui.dart';
import 'watch_channel_screen.dart';
import 'watch_feed_screen.dart';

/// Search the Watch videos by words in the title or the channel's name.
/// Tapping a result opens the full-screen feed of the results from there.
class WatchSearchScreen extends ConsumerStatefulWidget {
  const WatchSearchScreen({super.key});

  @override
  ConsumerState<WatchSearchScreen> createState() => _WatchSearchScreenState();
}

class _WatchSearchScreenState extends ConsumerState<WatchSearchScreen> {
  final _text = TextEditingController();
  Timer? _debounce;
  String _q = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final q = value.trim();
      if (mounted && q != _q) setState(() => _q = q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final query = watchQuery(q: _q);
    final searching = _q.length >= 2;
    final feed = searching ? ref.watch(watchFeedProvider(query)) : null;

    final Widget body;
    if (feed == null) {
      body = WatchMessage(
        icon: Icons.search_rounded,
        title: wt(lang, en: 'Search videos', hi: 'वीडियो खोजें', mr: 'व्हिडिओ शोधा'),
        body: wt(
          lang,
          en: 'Type an aarti, a bhajan, a deity or a channel name',
          hi: 'आरती, भजन, देवता या चैनल का नाम लिखें',
          mr: 'आरती, भजन, देवता किंवा चॅनेलचे नाव लिहा',
        ),
      );
    } else if (feed.items.isEmpty && (feed.loading || (feed.hasMore && !feed.failed))) {
      body = const Center(child: CircularProgressIndicator(color: WatchColors.saffron));
    } else if (feed.items.isEmpty) {
      body = WatchMessage(
        icon: feed.failed ? Icons.wifi_off_rounded : Icons.search_off_rounded,
        title: feed.failed
            ? wt(lang, en: 'Could not search', hi: 'खोज नहीं हो पाई', mr: 'शोधता आले नाही')
            : wt(lang, en: 'No videos found', hi: 'कोई वीडियो नहीं मिला', mr: 'एकही व्हिडिओ सापडला नाही'),
        body: feed.failed
            ? null
            : wt(lang, en: 'Try other words', hi: 'दूसरे शब्द लिखकर देखें', mr: 'दुसरे शब्द लिहून पाहा'),
        action: feed.failed ? wt(lang, en: 'Try again', hi: 'फिर कोशिश करें', mr: 'पुन्हा प्रयत्न करा') : null,
        onAction: () => ref.read(watchFeedProvider(query).notifier).retry(),
      );
    } else {
      final channels = _channelsMatching(feed.items, _q);
      final top = channels.isEmpty ? 0 : channels.length + 2; // heading, channels, "videos" heading
      body = NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 400) ref.read(watchFeedProvider(query).notifier).loadMore();
          return false;
        },
        child: ListView.builder(
          key: const Key('watch-search-results'),
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 32),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: top + feed.items.length + (feed.hasMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index < top) {
              if (index == 0) return _Heading(wt(lang, en: 'Channels', hi: 'चैनल', mr: 'चॅनेल'));
              if (index == top - 1) return _Heading(wt(lang, en: 'Videos', hi: 'वीडियो', mr: 'व्हिडिओ'));
              final c = channels[index - 1];
              return _ChannelResult(video: c);
            }
            final i = index - top;
            if (i >= feed.items.length) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator(color: WatchColors.saffron)),
              );
            }
            final video = feed.items[i];
            return WatchVideoRow(
              key: Key('watch-search-${video.id}'),
              video: video,
              onTap: () => WatchFeedScreen.open(context, query: query, index: i),
            );
          },
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: watchStatusBar,
      child: Scaffold(
        backgroundColor: WatchColors.bg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                child: Row(
                  children: [
                    WatchRoundButton(
                      icon: Icons.arrow_back_rounded,
                      label: wt(lang, en: 'Back', hi: 'वापस', mr: 'मागे'),
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const Key('watch-search-field'),
                        controller: _text,
                        autofocus: true,
                        onChanged: _changed,
                        onSubmitted: (v) {
                          _debounce?.cancel();
                          setState(() => _q = v.trim());
                        },
                        textInputAction: TextInputAction.search,
                        style: AppFonts.mukta(fontSize: 17, color: WatchColors.ink),
                        decoration: InputDecoration(
                          hintText: wt(lang, en: 'Search videos', hi: 'वीडियो खोजें', mr: 'व्हिडिओ शोधा'),
                          hintStyle: AppFonts.mukta(fontSize: 17, color: WatchColors.sub),
                          filled: true,
                          fillColor: WatchColors.card,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: const BorderSide(color: WatchColors.line),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: const BorderSide(color: WatchColors.line),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: const BorderSide(color: WatchColors.saffron, width: 1.5),
                          ),
                          suffixIcon: _text.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: wt(lang, en: 'Clear', hi: 'मिटाएं', mr: 'पुसा'),
                                  icon: const Icon(Icons.close_rounded, color: WatchColors.sub),
                                  onPressed: () {
                                    _text.clear();
                                    setState(() => _q = '');
                                  },
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// The channels among the results whose name matches what was typed, with
/// or without spaces ("jivan rang", "jivanrang"), one video standing for each.
List<WatchVideo> _channelsMatching(List<WatchVideo> items, String q) {
  String squash(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  final want = squash(q);
  if (want.length < 2) return const [];
  final seen = <String>{};
  return [
    for (final v in items)
      if (v.channelId.isNotEmpty && squash(v.channel).contains(want) && seen.add(v.channelId)) v,
  ];
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
    child: Text(
      text,
      style: AppFonts.martel(fontSize: 16, fontWeight: FontWeight.w800, color: WatchColors.ink),
    ),
  );
}

/// A channel found by its name: opens all of its videos.
class _ChannelResult extends StatelessWidget {
  const _ChannelResult({required this.video});

  final WatchVideo video;

  @override
  Widget build(BuildContext context) {
    final avatar = video.channelAvatar;
    final name = video.channel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: WatchColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: WatchColors.line),
        ),
        child: InkWell(
          key: Key('watch-search-channel-${video.channelId}'),
          customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          onTap: () => WatchChannelScreen.open(context, video),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: WatchColors.accentBg,
                  foregroundImage: avatar != null ? CachedNetworkImageProvider(avatar) : null,
                  child: Text(
                    name.isEmpty ? '?' : name.characters.first,
                    style: AppFonts.mukta(fontSize: 20, fontWeight: FontWeight.w800, color: WatchColors.accent),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.mukta(fontSize: 17, fontWeight: FontWeight.w800, color: WatchColors.ink),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: WatchColors.sub),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
