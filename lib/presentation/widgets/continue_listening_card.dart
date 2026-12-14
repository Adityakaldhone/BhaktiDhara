import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/theme/theme.dart';
import '../../domain/entities/aarti_item.dart';
import '../../services/backend_service.dart';
import '../providers/aarti_providers.dart';
import '../providers/bhakti_darshan_providers.dart';
import '../providers/listening_progress_provider.dart';
import '../providers/locale_provider.dart';
import '../screens/deferred_screens.dart';
import 'bhakti/deity_cutout_image.dart';

/// "m:ss" or "h:mm:ss" for a position in seconds.
String formatPlaybackTime(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = (s % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
}

/// "सुनना जारी रखें": the last aarti that was stopped part-way, with a Play
/// button that picks up from the same second.
class ContinueListeningCard extends ConsumerWidget {
  const ContinueListeningCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(listeningProgressProvider);
    if (progress == null || !progress.isResumableAt(DateTime.now())) {
      return const SizedBox.shrink();
    }
    final catalog = ref.watch(aartiCatalogProvider).valueOrNull ?? const <AartiItem>[];
    final aarti =
        catalog.where((a) => a.id == progress.aartiId).firstOrNull ??
        ref.watch(bhaktiContentProvider).where((a) => a.id == progress.aartiId).firstOrNull;
    // The video changed since (catalog update): its old position means nothing.
    if (aarti == null ||
        !(aarti.youtubeVideoId == progress.videoId ||
            aarti.backupVideoIds.contains(progress.videoId))) {
      return const SizedBox.shrink();
    }
    final lang = ref.watch(localeProvider).languageCode;
    final deity = ref.watch(allBhaktiDeitiesProvider).where((d) => d.matches(aarti.deity)).firstOrNull;
    final stoppedAt = formatPlaybackTime(progress.positionSec);
    final subtitle = switch (lang) {
      'en' => 'Stopped at $stoppedAt',
      'mr' => '$stoppedAt वर थांबले होते',
      _ => '$stoppedAt पर रुका था',
    };

    void play() {
      HapticFeedback.selectionClick();
      BackendService.trackEvent('continue_listening', item: aarti.id);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          // The altar on this branch cannot start part-way yet, so this
          // opens the aarti from the beginning (progress.positionSec is where
          // it should resume once the altar supports it).
          builder: (_) => DeferredScreens.altar(aarti),
        ),
      );
    }

    return Padding(
      key: const Key('home-continue-listening'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: play,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: MandirTheme.cardBorder),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 54,
                    height: 54,
                    color: MandirTheme.imageSurface,
                    child: deity == null
                        ? const Icon(Icons.music_note_rounded, color: MandirTheme.primarySaffron)
                        : DeityPortraitImage(
                            imageAsset: deity.imageAsset,
                            imageUrl: deity.imageUrl,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            height: 54,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (lang) {
                          'en' => 'Continue listening',
                          'mr' => 'ऐकणे सुरू ठेवा',
                          _ => 'सुनना जारी रखें',
                        },
                        style: AppFonts.mukta(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: MandirTheme.primarySaffron,
                        ),
                      ),
                      Text(
                        aarti.localizedTitle(lang),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.mukta(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: MandirTheme.textDark,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: AppFonts.mukta(fontSize: 13.5, color: MandirTheme.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  key: const Key('home-continue-play'),
                  onPressed: play,
                  style: FilledButton.styleFrom(
                    backgroundColor: MandirTheme.primarySaffron,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(
                    switch (lang) {
                      'en' => 'Play',
                      'mr' => 'चालू करा',
                      _ => 'चलाएँ',
                    },
                    style: AppFonts.mukta(fontSize: 15, fontWeight: FontWeight.w800),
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
