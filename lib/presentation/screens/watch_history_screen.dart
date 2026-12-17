import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_fonts.dart';
import '../../domain/entities/media_feed.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';
import '../widgets/watch/watch_ui.dart';
import 'watch_feed_screen.dart';

/// Watched videos, newest first, grouped by day. Kept only on this phone.
/// Tapping one plays the list from there; half-watched videos go on from
/// where they were left.
class WatchHistoryScreen extends ConsumerWidget {
  const WatchHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final history = ref.watch(watchHistoryProvider);
    final title = wt(lang, en: 'Watched videos', hi: 'देखे गए वीडियो', mr: 'पाहिलेले व्हिडिओ');

    Future<void> clearAll() async {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: WatchColors.card,
          title: Text(
            wt(lang, en: 'Clear watch history?', hi: 'पूरा इतिहास हटाएं?', mr: 'सगळा इतिहास काढायचा?'),
            style: AppFonts.martel(fontSize: 19, fontWeight: FontWeight.w800, color: WatchColors.ink),
          ),
          content: Text(
            wt(
              lang,
              en: 'Every video you watched is removed from this list. This cannot be undone.',
              hi: 'आपके देखे सभी वीडियो इस सूची से हट जाएंगे। यह वापस नहीं होगा।',
              mr: 'तुम्ही पाहिलेले सगळे व्हिडिओ या यादीतून जातील. हे परत आणता येणार नाही.',
            ),
            style: AppFonts.mukta(fontSize: 15, color: WatchColors.sub, height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(wt(lang, en: 'Cancel', hi: 'रद्द करें', mr: 'रद्द करा')),
            ),
            TextButton(
              key: const Key('watch-history-clear-yes'),
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFB3261E)),
              child: Text(wt(lang, en: 'Clear all', hi: 'सब हटाएं', mr: 'सगळे काढा')),
            ),
          ],
        ),
      );
      if (yes == true) await ref.read(watchHistoryProvider.notifier).clear();
    }

    void remove(WatchHistoryEntry entry) {
      HapticFeedback.selectionClick();
      final notifier = ref.read(watchHistoryProvider.notifier);
      final index = history.indexOf(entry);
      notifier.remove(entry.video.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(wt(lang, en: 'Removed from history', hi: 'इतिहास से हटाया', mr: 'इतिहासातून काढला')),
            action: SnackBarAction(
              label: wt(lang, en: 'Undo', hi: 'वापस लाएं', mr: 'परत आणा'),
              onPressed: () => notifier.restore(entry, index),
            ),
          ),
        );
    }

    final videos = [for (final e in history) e.video];
    final children = <Widget>[];
    String? lastGroup;
    for (final (i, e) in history.indexed) {
      final group = _dayGroup(e.watchedAt, lang);
      if (group != lastGroup) {
        lastGroup = group;
        children.add(
          Padding(
            padding: EdgeInsets.only(top: children.isEmpty ? 4 : 18, bottom: 2),
            child: Semantics(
              header: true,
              child: Text(
                group,
                style: AppFonts.mukta(fontSize: 13, fontWeight: FontWeight.w800, color: WatchColors.sub),
              ),
            ),
          ),
        );
      }
      children.add(
        WatchVideoRow(
          key: Key('watch-history-${e.video.id}'),
          video: e.video,
          onTap: () => WatchFeedScreen.open(context, videos: videos, index: i, title: title),
          below: e.finished
              ? Text(
                  wt(lang, en: 'Watched', hi: 'पूरा देखा', mr: 'पूर्ण पाहिला'),
                  style: AppFonts.mukta(fontSize: 13, color: WatchColors.sub),
                )
              : e.resumable
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WatchProgressBar(value: e.progress),
                    const SizedBox(height: 4),
                    Text(
                      wt(lang, en: 'Continue', hi: 'आगे देखें', mr: 'पुढे पाहा'),
                      style: AppFonts.mukta(fontSize: 13, fontWeight: FontWeight.w800, color: WatchColors.accent),
                    ),
                  ],
                )
              : null,
          trailing: IconButton(
            key: Key('watch-history-remove-${e.video.id}'),
            tooltip: wt(lang, en: 'Remove from history', hi: 'इतिहास से हटाएं', mr: 'इतिहासातून काढा'),
            onPressed: () => remove(e),
            icon: const Icon(Icons.close_rounded, size: 20, color: WatchColors.sub),
          ),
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
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Row(
                  children: [
                    WatchRoundButton(
                      icon: Icons.arrow_back_rounded,
                      label: wt(lang, en: 'Back', hi: 'वापस', mr: 'मागे'),
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.martel(fontSize: 21, fontWeight: FontWeight.w800, color: WatchColors.ink, height: 1.3),
                        ),
                      ),
                    ),
                    if (history.isNotEmpty)
                      OutlinedButton(
                        key: const Key('watch-history-clear'),
                        onPressed: clearAll,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: WatchColors.accent,
                          backgroundColor: WatchColors.card,
                          side: const BorderSide(color: WatchColors.line),
                          minimumSize: const Size(0, 44),
                          shape: const StadiumBorder(),
                          textStyle: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        child: Text(wt(lang, en: 'Clear all', hi: 'सब हटाएं', mr: 'सगळे काढा')),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: history.isEmpty
                    ? WatchMessage(
                        icon: Icons.history_rounded,
                        title: wt(lang, en: 'Nothing watched yet', hi: 'अभी कुछ नहीं देखा', mr: 'अजून काही पाहिले नाही'),
                        body: wt(
                          lang,
                          en: 'Videos you watch show up here, and half-watched ones go on from where you left.',
                          hi: 'आपके देखे वीडियो यहां दिखेंगे। अधूरे वीडियो यहीं से आगे देख सकेंगे।',
                          mr: 'तुम्ही पाहिलेले व्हिडिओ इथे दिसतील. अर्धवट राहिलेले इथूनच पुढे पाहता येतील.',
                        ),
                        action: wt(lang, en: 'Watch new videos', hi: 'नए वीडियो देखें', mr: 'नवीन व्हिडिओ पाहा'),
                        actionKey: const Key('watch-history-start'),
                        onAction: () {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute<void>(builder: (_) => WatchFeedScreen(query: watchQuery())),
                          );
                        },
                      )
                    : ListView(
                        key: const Key('watch-history-list'),
                        padding: const EdgeInsets.fromLTRB(18, 8, 8, 32),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                const Icon(Icons.lock_outline_rounded, size: 15, color: WatchColors.sub),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    wt(
                                      lang,
                                      en: 'This history stays only on this phone',
                                      hi: 'यह इतिहास सिर्फ इसी फ़ोन पर रहता है',
                                      mr: 'हा इतिहास फक्त या फोनवर राहतो',
                                    ),
                                    style: AppFonts.mukta(fontSize: 13, color: WatchColors.sub),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...children,
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// आज, काल, this week, or older.
String _dayGroup(DateTime at, String lang, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  final day = DateUtils.dateOnly(at.toLocal());
  final days = today.difference(day).inDays;
  if (days <= 0) return wt(lang, en: 'Today', hi: 'आज', mr: 'आज');
  if (days == 1) return wt(lang, en: 'Yesterday', hi: 'कल', mr: 'काल');
  if (days < 7) return wt(lang, en: 'This week', hi: 'इस हफ़्ते', mr: 'या आठवड्यात');
  return wt(lang, en: 'Earlier', hi: 'पहले', mr: 'आधीचे');
}
