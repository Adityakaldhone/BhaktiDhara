import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_fonts.dart';
import '../../../domain/entities/media_feed.dart';

/// The Watch tab's light look (design "Watch J"): ivory paper, warm saffron.
abstract final class WatchColors {
  static const bg = Color(0xFFFBF5EA);
  static const card = Color(0xFFFFFDF8);
  static const line = Color(0xFFEEE2CF);
  static const ink = Color(0xFF2B1A12);
  static const sub = Color(0xFF6B5A4C);
  static const accent = Color(0xFF9A3409);
  static const accentBg = Color(0xFFFFE9D2);
  static const track = Color(0xFFEFE3D0);
  static const saffron = Color(0xFFF39A3A);
  static const placeholder = Color(0xFFEADBC4);
}

/// Dark status-bar icons on the ivory page.
const watchStatusBar = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
);

/// Picks the line for the app's language; Hindi for anything else.
String wt(String lang, {required String en, required String hi, required String mr}) => switch (lang) {
  'en' => en,
  'mr' => mr,
  _ => hi,
};

/// Uploaded in the last three days.
bool isNewVideo(WatchVideo video, {DateTime? now}) {
  final at = DateTime.tryParse(video.publishedAt ?? '');
  if (at == null) return false;
  return (now ?? DateTime.now()).difference(at).inHours < 72;
}

/// The kinds of video the server recognises, in the order the home lists them.
const watchTopics = ['aarti', 'bhajan', 'katha', 'mantra'];

String topicName(String topic, String lang) => switch (topic) {
  'aarti' => wt(lang, en: 'Aarti', hi: 'आरती', mr: 'आरती'),
  'bhajan' => wt(lang, en: 'Bhajan', hi: 'भजन', mr: 'भजन'),
  'katha' => wt(lang, en: 'Stories', hi: 'कथा', mr: 'कथा'),
  'mantra' => wt(lang, en: 'Mantra', hi: 'मंत्र', mr: 'मंत्र'),
  _ => topic,
};

String videoCount(int n, String lang) => wt(lang, en: n == 1 ? '1 video' : '$n videos', hi: '$n वीडियो', mr: '$n व्हिडिओ');

/// A video's poster, or a warm placeholder while it loads or when it fails.
class WatchPoster extends StatelessWidget {
  const WatchPoster({super.key, required this.video, this.decodeWidth = 360});

  final WatchVideo video;
  final int decodeWidth;

  @override
  Widget build(BuildContext context) {
    final poster = video.posterUrl;
    const fallback = ColoredBox(color: WatchColors.placeholder);
    if (poster == null) return fallback;
    return CachedNetworkImage(
      imageUrl: poster,
      fit: BoxFit.cover,
      memCacheWidth: decodeWidth,
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => fallback,
    );
  }
}

/// The saffron "new" tag on a card.
class NewBadge extends StatelessWidget {
  const NewBadge({super.key, required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: WatchColors.saffron, borderRadius: BorderRadius.circular(11)),
      child: Text(
        wt(lang, en: 'New', hi: 'नया', mr: 'नवीन'),
        style: AppFonts.mukta(fontSize: 12, fontWeight: FontWeight.w800, color: WatchColors.ink, height: 1.2),
      ),
    );
  }
}

/// A thin progress bar for half-watched videos.
class WatchProgressBar extends StatelessWidget {
  const WatchProgressBar({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 4,
        backgroundColor: WatchColors.track,
        color: WatchColors.saffron,
      ),
    );
  }
}

/// A round 44 pt button with a line icon, for headers.
class WatchRoundButton extends StatelessWidget {
  const WatchRoundButton({super.key, required this.icon, required this.label, required this.onTap, this.selected = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: selected ? WatchColors.accentBg : WatchColors.card,
          shape: const CircleBorder(side: BorderSide(color: WatchColors.line)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 22, color: WatchColors.ink)),
          ),
        ),
      ),
    );
  }
}

/// One video in a list (history, search): a thumbnail of its own shape, the
/// title and channel, and an optional line under them.
class WatchVideoRow extends StatelessWidget {
  const WatchVideoRow({
    super.key,
    required this.video,
    required this.onTap,
    this.below,
    this.trailing,
  });

  final WatchVideo video;
  final VoidCallback onTap;
  final Widget? below;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final (w, h) = video.vertical ? (54.0, 96.0) : (96.0, 54.0);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: WatchColors.line))),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(width: w, height: h, child: WatchPoster(video: video, decodeWidth: 200)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w700, color: WatchColors.ink, height: 1.35),
                  ),
                  if (video.channel.isNotEmpty)
                    Text(
                      video.channel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.mukta(fontSize: 13, color: WatchColors.sub, height: 1.4),
                    ),
                  if (below != null) ...[const SizedBox(height: 4), below!],
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// A short message with an icon, for empty and failed states.
class WatchMessage extends StatelessWidget {
  const WatchMessage({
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
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(color: WatchColors.accentBg, shape: BoxShape.circle),
              child: Icon(icon, size: 48, color: WatchColors.accent),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppFonts.martel(fontSize: 20, fontWeight: FontWeight.w800, color: WatchColors.ink, height: 1.45),
            ),
            if (body != null) ...[
              const SizedBox(height: 6),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: AppFonts.mukta(fontSize: 15, color: WatchColors.sub, height: 1.5),
              ),
            ],
            if (action != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(
                key: actionKey,
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: WatchColors.ink,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 28),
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

/// The dark player and channel pages, like YouTube's.
abstract final class WatchNight {
  static const bg = Color(0xFF0E0906);
  static const sub = Color(0xB3FFFFFF); // white 70%
  static const fill = Color(0x1FFFFFFF); // white 12%
}
