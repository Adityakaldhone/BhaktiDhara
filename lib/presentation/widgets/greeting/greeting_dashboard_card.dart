import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nitya_aarti/core/theme/app_fonts.dart';

import '../../../core/theme/theme.dart';
import '../../greeting/greeting_strings.dart';
import '../../providers/greeting_providers.dart';
import '../../providers/locale_provider.dart';
import '../../screens/deferred_screens.dart';
import 'greeting_tile.dart';

/// Home-screen entry: the Good Morning cover image; tapping anywhere opens
/// the greetings library.
class GreetingDashboardCard extends ConsumerWidget {
  const GreetingDashboardCard({super.key, this.compact = false});

  final bool compact;

  static void _open(BuildContext context) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DeferredScreens.greetings()),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(greetingsEnabledProvider)) return const SizedBox.shrink();
    final s = GreetingStrings(ref.watch(localeProvider).languageCode);
    final categories = ref.watch(greetingCategoriesProvider).valueOrNull ?? const [];
    final cover = categories.map((c) => c.coverUrl).nonNulls.firstOrNull;

    if (compact) {
      return _CompactCard(
        onTap: () => _open(context),
        cover: cover,
        emoji: '🌅',
        title: s.dashboardTitle,
        hint: s.dashboardHint,
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF3D6), Color(0xFFFBE3B8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderColor: const Color(0xFFE8C98A),
        cardKey: const Key('greeting-dashboard-card'),
      );
    }

    return _FullCard(
      onTap: () => _open(context),
      cover: cover,
      emoji: '🌅',
      title: s.dashboardTitle,
      hint: s.dashboardHint,
      viewLabel: s.view,
      gradient: const LinearGradient(
        colors: [Color(0xFFFFF3D6), Color(0xFFFBE3B8)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderColor: const Color(0xFFE8C98A),
      cardKey: const Key('greeting-dashboard-card'),
      viewKey: const Key('greeting-dashboard-view'),
    );
  }
}

/// Home-screen entry for Good Night greetings.
/// Opens the greetings library pre-selected on the "night" category.
class NightGreetingDashboardCard extends ConsumerWidget {
  const NightGreetingDashboardCard({super.key, this.compact = false});

  final bool compact;

  static void _open(BuildContext context, WidgetRef ref) {
    ref.read(selectedGreetingCategoryProvider.notifier).state = 'night';
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DeferredScreens.greetings()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(greetingsEnabledProvider)) return const SizedBox.shrink();
    final s = GreetingStrings(ref.watch(localeProvider).languageCode);
    final categories = ref.watch(greetingCategoriesProvider).valueOrNull ?? const [];
    // Try to get a cover from the night category specifically
    final nightCat = categories.where((c) => c.slug == 'night').firstOrNull;
    final cover = nightCat?.coverUrl ??
        categories.map((c) => c.coverUrl).nonNulls.firstOrNull;

    if (compact) {
      return _CompactCard(
        onTap: () => _open(context, ref),
        cover: cover,
        emoji: '🌙',
        title: s.nightDashboardTitle,
        hint: s.nightDashboardHint,
        gradient: const LinearGradient(
          colors: [Color(0xFF1A1A3E), Color(0xFF2D1B6E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderColor: const Color(0xFF4A3580),
        cardKey: const Key('night-greeting-dashboard-card'),
        titleColor: Colors.white,
        hintColor: const Color(0xFFCCB8F5),
        chevronColor: const Color(0xFFCCB8F5),
        shadowColor: const Color(0xFF1A0A4E),
      );
    }

    return _FullCard(
      onTap: () => _open(context, ref),
      cover: cover,
      emoji: '🌙',
      title: s.nightDashboardTitle,
      hint: s.nightDashboardHint,
      viewLabel: s.view,
      gradient: const LinearGradient(
        colors: [Color(0xFF1A1A3E), Color(0xFF2D1B6E)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderColor: const Color(0xFF4A3580),
      cardKey: const Key('night-greeting-dashboard-card'),
      viewKey: const Key('night-greeting-dashboard-view'),
      titleColor: Colors.white,
      hintColor: const Color(0xFFCCB8F5),
      shadowColor: const Color(0xFF1A0A4E),
    );
  }
}

// ── Shared private widgets ────────────────────────────────────────────────────

class _CompactCard extends StatelessWidget {
  const _CompactCard({
    required this.onTap,
    required this.cover,
    required this.emoji,
    required this.title,
    required this.hint,
    required this.gradient,
    required this.borderColor,
    required this.cardKey,
    this.titleColor,
    this.hintColor,
    this.chevronColor,
    this.shadowColor,
  });

  final VoidCallback onTap;
  final String? cover;
  final String emoji;
  final String title;
  final String hint;
  final Gradient gradient;
  final Color borderColor;
  final Key cardKey;
  final Color? titleColor;
  final Color? hintColor;
  final Color? chevronColor;
  final Color? shadowColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: cardKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: (shadowColor ?? const Color(0xFF8A5A2B)).withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 32,
                  height: 40,
                  child: cover == null
                      ? ColoredBox(
                          color: kGreetingPlaceholder,
                          child: Center(child: Text(emoji, style: const TextStyle(fontSize: 16))),
                        )
                      : CachedNetworkImage(
                          imageUrl: cover!,
                          fit: BoxFit.cover,
                          memCacheWidth: 100,
                          placeholder: (_, _) => const ColoredBox(color: kGreetingPlaceholder),
                          errorWidget: (_, _, _) => ColoredBox(
                            color: kGreetingPlaceholder,
                            child: Center(child: Text(emoji, style: const TextStyle(fontSize: 16))),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.mukta(
                        fontSize: 17.5,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: titleColor ?? MandirTheme.secondaryMaroon,
                      ),
                    ),
                    Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.mukta(
                        fontSize: 13.5,
                        height: 1.15,
                        fontWeight: FontWeight.w600,
                        color: hintColor ?? MandirTheme.textDark,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: chevronColor ?? MandirTheme.secondaryMaroon,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FullCard extends StatelessWidget {
  const _FullCard({
    required this.onTap,
    required this.cover,
    required this.emoji,
    required this.title,
    required this.hint,
    required this.viewLabel,
    required this.gradient,
    required this.borderColor,
    required this.cardKey,
    required this.viewKey,
    this.titleColor,
    this.hintColor,
    this.shadowColor,
  });

  final VoidCallback onTap;
  final String? cover;
  final String emoji;
  final String title;
  final String hint;
  final String viewLabel;
  final Gradient gradient;
  final Color borderColor;
  final Key cardKey;
  final Key viewKey;
  final Color? titleColor;
  final Color? hintColor;
  final Color? shadowColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: cardKey,
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: (shadowColor ?? const Color(0xFF8A5A2B)).withValues(alpha: 0.10),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 48,
                    height: 72,
                    child: cover == null
                        ? ColoredBox(
                            color: kGreetingPlaceholder,
                            child: Center(child: Text(emoji, style: const TextStyle(fontSize: 24))),
                          )
                        : CachedNetworkImage(
                            imageUrl: cover!,
                            fit: BoxFit.cover,
                            memCacheWidth: 150,
                            placeholder: (_, _) => const ColoredBox(color: kGreetingPlaceholder),
                            errorWidget: (_, _, _) => ColoredBox(
                              color: kGreetingPlaceholder,
                              child: Center(child: Text(emoji, style: const TextStyle(fontSize: 24))),
                            ),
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
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.mukta(
                          fontSize: 19,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: titleColor ?? MandirTheme.secondaryMaroon,
                        ),
                      ),
                      Text(
                        hint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.mukta(
                          fontSize: 15,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: hintColor ?? MandirTheme.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: viewKey,
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: MandirTheme.cardPrimaryButton,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  ),
                  child: Text(viewLabel, style: AppFonts.mukta(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
