import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_fonts.dart';
import '../../domain/entities/media_feed.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';
import '../widgets/watch/watch_ui.dart';
import 'watch_feed_screen.dart';

/// Every video of one channel, newest first, as a grid that keeps loading as
/// you scroll: short videos three to a row, long videos two to a row.
class WatchChannelScreen extends ConsumerStatefulWidget {
  const WatchChannelScreen({
    super.key,
    required this.channelId,
    required this.name,
    this.avatar,
    this.startWithShorts = true,
  });

  final String channelId;
  final String name;
  final String? avatar;
  final bool startWithShorts;

  static Future<void> open(BuildContext context, WatchVideo from) {
    HapticFeedback.selectionClick();
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => WatchChannelScreen(
          channelId: from.channelId,
          name: from.channel,
          avatar: from.channelAvatar,
          startWithShorts: from.vertical,
        ),
      ),
    );
  }

  @override
  ConsumerState<WatchChannelScreen> createState() => _WatchChannelScreenState();
}

class _WatchChannelScreenState extends ConsumerState<WatchChannelScreen> {
  late bool _shorts = widget.startWithShorts;

  WatchQuery get _shortQ => watchQuery(channel: widget.channelId, format: 'short');
  WatchQuery get _longQ => watchQuery(channel: widget.channelId, format: 'long');

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final shortFeed = ref.watch(watchFeedProvider(_shortQ));
    final longFeed = ref.watch(watchFeedProvider(_longQ));
    final hasShorts = shortFeed.items.isNotEmpty;
    final hasLongs = longFeed.items.isNotEmpty;
    // Fall back to whichever kind the channel actually has.
    final shorts = (_shorts && hasShorts) || (!hasLongs && !longFeed.loading);
    final query = shorts ? _shortQ : _longQ;
    final feed = shorts ? shortFeed : longFeed;

    Widget tab(bool forShorts, String label) {
      final on = forShorts == shorts;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Semantics(
          selected: on,
          button: true,
          child: Material(
            color: on ? Colors.white : WatchNight.fill,
            shape: const StadiumBorder(),
            child: InkWell(
              key: Key('watch-channel-tab-${forShorts ? 'short' : 'long'}'),
              customBorder: const StadiumBorder(),
              onTap: () => setState(() => _shorts = forShorts),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: Text(
                  label,
                  style: AppFonts.mukta(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: on ? WatchColors.ink : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final avatar = widget.avatar;
    final header = SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: WatchNight.fill,
                  foregroundImage: avatar != null ? CachedNetworkImageProvider(avatar) : null,
                  child: Text(
                    widget.name.isEmpty ? '?' : widget.name.characters.first,
                    style: AppFonts.mukta(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    widget.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.martel(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
            if (hasShorts && hasLongs) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  tab(true, wt(lang, en: 'Short', hi: 'छोटे', mr: 'छोटे')),
                  tab(false, wt(lang, en: 'Long', hi: 'लंबे', mr: 'मोठे')),
                ],
              ),
            ],
          ],
        ),
      ),
    );

    final Widget grid;
    if (feed.items.isEmpty) {
      grid = SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: feed.loading || (feed.hasMore && !feed.failed)
              ? const CircularProgressIndicator(color: WatchColors.saffron)
              : Text(
                  feed.failed
                      ? wt(lang, en: 'Could not load videos', hi: 'वीडियो लोड नहीं हुए', mr: 'व्हिडिओ लोड झाले नाहीत')
                      : wt(lang, en: 'No videos yet', hi: 'अभी कोई वीडियो नहीं', mr: 'अजून व्हिडिओ नाहीत'),
                  style: AppFonts.mukta(fontSize: 15, color: WatchNight.sub),
                ),
        ),
      );
    } else {
      grid = SliverPadding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        sliver: SliverGrid.builder(
          itemCount: feed.items.length,
          gridDelegate: shorts
              ? const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 9 / 16,
                )
              : SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 10,
                  // A 16:9 picture with two lines of title under it.
                  mainAxisExtent: _longTileHeight(context),
                ),
          itemBuilder: (context, i) {
            final v = feed.items[i];
            return _Tile(
              video: v,
              onTap: () => WatchFeedScreen.open(context, query: query, index: i, title: widget.name),
            );
          },
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: WatchNight.bg,
        body: SafeArea(
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.metrics.extentAfter < 800) ref.read(watchFeedProvider(query).notifier).loadMore();
              return false;
            },
            child: CustomScrollView(
              key: const Key('watch-channel-grid'),
              slivers: [
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 52,
                    child: Row(
                      children: [
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: wt(lang, en: 'Back', hi: 'वापस', mr: 'मागे'),
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 26),
                        ),
                      ],
                    ),
                  ),
                ),
                header,
                grid,
                if (feed.items.isNotEmpty && feed.hasMore && !feed.failed)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator(color: WatchColors.saffron)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two to a row: the 16:9 picture, a gap and two lines of 13pt title.
double _longTileHeight(BuildContext context) {
  final w = (MediaQuery.sizeOf(context).width - 24 - 10) / 2;
  return w * 9 / 16 + 6 + MediaQuery.textScalerOf(context).scale(13) * 1.3 * 2 + 4;
}

class _Tile extends StatelessWidget {
  const _Tile({required this.video, required this.onTap});

  final WatchVideo video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = Text(
      video.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppFonts.mukta(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white, height: 1.3),
    );
    return Semantics(
      button: true,
      label: video.title,
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('watch-channel-video-${video.id}'),
        onTap: onTap,
        child: video.vertical
            // A short: the title sits on a shade at the bottom of the picture.
            ? ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    WatchPoster(video: video, decodeWidth: 300),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.center,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x00000000), Color(0xCC000000)],
                        ),
                      ),
                    ),
                    Positioned(left: 8, right: 8, bottom: 8, child: title),
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: WatchPoster(video: video, decodeWidth: 400),
                    ),
                  ),
                  const SizedBox(height: 6),
                  title,
                ],
              ),
      ),
    );
  }
}
