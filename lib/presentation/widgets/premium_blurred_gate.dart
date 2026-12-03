import 'dart:io' show Platform;
import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/theme/theme.dart';
import '../../domain/entities/app_remote_config.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../services/backend_service.dart';
import '../../services/subscription_service.dart';
import '../providers/premium_provider.dart';
import '../providers/remote_config_provider.dart';
import '../providers/subscription_provider.dart';

/// Wraps sensitive / deep astrological content with a frosted blur and an aesthetic
/// Premium unlock gate for free users.
///
/// If [isPremiumProvider] is true, renders [child] completely unblurred.
///
/// ### Blur Behavior (per user request):
/// - Titles/headers of cards remain **visible**
/// - Only the **content below the title** gets blurred
/// - This creates a teaser effect — users see WHAT they're missing, not just a wall
class PremiumBlurredGate extends ConsumerWidget {
  final Widget child;
  final String title;
  final String subtitle;
  final String langCode;

  const PremiumBlurredGate({
    super.key,
    required this.child,
    required this.title,
    required this.subtitle,
    required this.langCode,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPremium = ref.watch(premiumAccessProvider);

    // If user has unlocked Premium, show everything sharp and crystal clear!
    if (isPremium) {
      return child;
    }

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        // The partially blurred content
        ClipRect(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: IgnorePointer(child: child),
          ),
        ),

        // Gradient fade over the blur for a refined frosted glass effect
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFFFFFBF2).withValues(alpha: 0.15),
                    const Color(0xFFFFFBF2).withValues(alpha: 0.75),
                    const Color(0xFFFFFBF2).withValues(alpha: 0.96),
                  ],
                  stops: const [0.0, 0.35, 0.95],
                ),
              ),
            ),
          ),
        ),

        // Floating Unlock Premium Banner Card
        Padding(
          padding: const EdgeInsets.only(top: 24, left: 16, right: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF8B1D18).withValues(alpha: 0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Crown / Sparkle Emblem
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFD54F), Color(0xFFFF8F00)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF8F00).withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.workspace_premium_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Special Offer Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3D6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFD4AF37),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        color: Color(0xFF8B1D18),
                        size: 14,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          SubscriptionPromptCopy.forLanguage(langCode).offerBadge,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.mukta(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF7A0C08),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Title
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.mukta(
                    fontSize: 18.5,
                    fontWeight: FontWeight.bold,
                    color: MandirTheme.textDark,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),

                // Subtitle
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.mukta(
                    fontSize: 13,
                    color: MandirTheme.textMuted,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 16),

                // Big Golden CTA Button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF8B1D18), Color(0xFFE65100)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFF8B1D18,
                          ).withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () =>
                          showPremiumPaywallSheet(context, ref, langCode),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.lock_open_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.center,
                              child: Text(
                                SubscriptionPromptCopy.forLanguage(langCode).buttonLabel,
                                style: GoogleFonts.mukta(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  SubscriptionPromptCopy.forLanguage(langCode).disclosure,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.mukta(
                    fontSize: 11,
                    color: MandirTheme.textMuted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Shared localized copy for subscription lock prompts so every teaser card
/// matches the user's Google Play offer eligibility and shows full terms.
class SubscriptionPromptCopy {
  final String offerBadge;
  final String buttonLabel;
  final String disclosure;

  const SubscriptionPromptCopy({
    required this.offerBadge,
    required this.buttonLabel,
    required this.disclosure,
  });

  factory SubscriptionPromptCopy.forLanguage(String lang) {
    final service = SubscriptionService.instance;
    final eligibleTrial = service.accountEligibleForFreeTrial;
    if (eligibleTrial == false) {
      final monthlyPlan = kSubscriptionPlans.firstWhere((p) => p.durationMonths == 1);
      final monthly = service.hasLoadedStoreProducts
          ? service.offerInfoFor(monthlyPlan)
          : null;
      if (monthly != null &&
          monthly.hasIntroOffer &&
          monthly.introFormattedPrice != null) {
        final intro = monthly.introFormattedPrice!;
        final rec = monthly.recurringFormattedPrice;
        return SubscriptionPromptCopy(
          offerBadge: lang == 'hi'
              ? 'दिवाली ऑफर • पहला महीना $intro, फिर $rec/माह'
              : (lang == 'en'
                    ? 'Diwali Offer • 1st month $intro, then $rec/mo'
                    : 'दिवाळी ऑफर • पहिला महिना $intro, नंतर $rec/महिना'),
          buttonLabel: lang == 'hi'
              ? 'दिवाली ऑफर प्लान देखें'
              : (lang == 'en' ? 'View Intro Offer Plans' : 'दिवाळी ऑफर प्लान पहा'),
          disclosure: lang == 'hi'
              ? 'पहला महीना $intro; 1 महीने बाद $rec/माह पर स्वतः रिन्यू। Google Play → सदस्यताएं से कभी भी रद्द करें।'
              : (lang == 'en'
                    ? '$intro for 1st month; after 1 month renews at $rec/month. Cancel anytime in Google Play → Subscriptions.'
                    : 'पहिला महिना $intro; १ महिन्यानंतर $rec/महिना दराने रिन्यू होईल. Google Play → सदस्यता मधून कधीही रद्द करा.'),
        );
      }
      return SubscriptionPromptCopy(
        offerBadge: lang == 'hi'
            ? 'प्रीमियम प्लान • ₹51/माह या ₹399/साल'
            : (lang == 'en'
                  ? 'Premium Plans • ₹51/mo or ₹399/year'
                  : 'प्रीमियम प्लान • ₹५१/महिना किंवा ₹३९९/वर्ष'),
        buttonLabel: lang == 'hi'
            ? 'प्रीमियम प्लान देखें'
            : (lang == 'en' ? 'View Premium Plans' : 'प्रीमियम प्लान पहा'),
        disclosure: lang == 'hi'
            ? 'चुना गया प्लान हर अवधि में स्वतः रिन्यू होता है। Google Play → सदस्यताएं से कभी भी रद्द करें।'
            : (lang == 'en'
                  ? 'Renews automatically each billing cycle until cancelled in Google Play → Subscriptions.'
                  : 'निवडलेला प्लान प्रत्येक कालावधीत रिन्यू होतो. Google Play → सदस्यता मधून कधीही रद्द करा.'),
      );
    }
    return SubscriptionPromptCopy(
      offerBadge: lang == 'hi'
          ? '7 दिन मुफ्त ट्रायल • फिर ₹399/साल (₹33/माह)'
          : (lang == 'en'
                ? '7-Day Free Trial • Then ₹399/year (₹33/mo)'
                : '७ दिवस मोफत ट्रायल • मग ₹३९९/वर्ष (₹३३/महिना)'),
      buttonLabel: lang == 'hi'
          ? 'मुफ्त ट्रायल शुरू करें — 7 दिन'
          : (lang == 'en'
                ? 'Start Free Trial — 7 Days'
                : 'मोफत ट्रायल सुरू करा — ७ दिवस'),
      disclosure: lang == 'hi'
          ? '7 दिन बाद ट्रायल समाप्त होने पर चुना गया प्लान (₹51/माह से ₹399/साल) स्वतः रिन्यू होगा। ट्रायल से पहले Google Play → सदस्यताएं में रद्द करें।'
          : (lang == 'en'
                ? 'Free for 7 days. After the 7-day trial ends, renews at your selected plan (₹51/mo to ₹399/yr). Cancel anytime in Google Play → Subscriptions before trial ends.'
                : '७ दिवस मोफत. ७ दिवसांचा ट्रायल संपल्यानंतर निवडलेला प्लान (₹५१/महिना ते ₹३९९/वर्ष) रिन्यू होईल. ट्रायलपूर्वी Google Play → सदस्यता मधून कधीही रद्द करा.'),
    );
  }
}

/// Formats a recurring price + billing cycle clearly across languages.
String formatRecurringCycle(String lang, String priceLabel, int months) {
  switch (lang) {
    case 'hi':
      if (months == 1) return '$priceLabel/महीना';
      if (months == 12) return '$priceLabel/साल';
      return '$priceLabel हर $months महीने';
    case 'en':
      if (months == 1) return '$priceLabel/month';
      if (months == 12) return '$priceLabel/year';
      return '$priceLabel every $months months';
    case 'mr':
    default:
      if (months == 1) return '$priceLabel/महिना';
      if (months == 12) return '$priceLabel/वर्ष';
      return '$priceLabel दर ${_mrDigits(months)} महिन्यांनी';
  }
}

/// Formats an introductory period label (e.g. "1st month", "first 3 months").
String formatIntroDuration(String lang, int months) {
  switch (lang) {
    case 'hi':
      if (months == 1) return 'पहला महीना';
      if (months == 12) return 'पहला साल';
      return 'पहले $months महीने';
    case 'en':
      if (months == 1) return '1st month';
      if (months == 12) return '1st year';
      return 'first $months months';
    case 'mr':
    default:
      if (months == 1) return 'पहिला महिना';
      if (months == 12) return 'पहिले वर्ष';
      return 'पहिले ${_mrDigits(months)} महिने';
  }
}

/// Formats when an introductory period ends (e.g. "1 month", "3 months", "1 year").
String formatIntroEndDuration(String lang, int months) {
  switch (lang) {
    case 'hi':
      if (months == 1) return '1 महीने';
      if (months == 12) return '1 साल';
      return '$months महीने';
    case 'en':
      if (months == 1) return '1 month';
      if (months == 12) return '1 year';
      return '$months months';
    case 'mr':
    default:
      if (months == 1) return '१ महिना';
      if (months == 12) return '१ वर्ष';
      return '${_mrDigits(months)} महिने';
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// PREMIUM PAYWALL BOTTOM SHEET — Full multi-plan subscription UI
// ═══════════════════════════════════════════════════════════════════════════════

/// Opens the royal BhaktiDhara Premium bottom sheet with full plan selection,
/// ~~₹99~~ strikethrough pricing, 7-day free trial, and instant activation.
void showPremiumPaywallSheet(
  BuildContext context,
  WidgetRef ref,
  String langCode, {
  @visibleForTesting Map<String, StoreOfferInfo>? offerOverrides,
}) {
  if (!ref.read(featureEnabledProvider(AppRemoteConfig.premiumPaywall))) return;
  final isPremium = ref.read(isPremiumProvider);
  if (!isPremium) {
    BackendService.trackEvent('paywall_view', item: 'subscription_sheet');
    AnalyticsService.logFunnelEvent(
      FunnelEvent.paywallView,
      parameters: {'source': 'subscription_sheet'},
    );
  }

  // Reset selected plan to the first (monthly)
  ref.read(selectedPlanIndexProvider.notifier).state = 0;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return _SubscriptionPaywallSheet(
        langCode: langCode,
        offerOverrides: offerOverrides,
      );
    },
  );
}

String _mrDigits(int n) =>
    n.toString().split('').map((c) => '०१२३४५६७८९'[int.parse(c)]).join();

class _SubscriptionPaywallSheet extends ConsumerStatefulWidget {
  final String langCode;
  final Map<String, StoreOfferInfo>? offerOverrides;

  const _SubscriptionPaywallSheet({
    required this.langCode,
    this.offerOverrides,
  });

  @override
  ConsumerState<_SubscriptionPaywallSheet> createState() =>
      _SubscriptionPaywallSheetState();
}

class _SubscriptionPaywallSheetState
    extends ConsumerState<_SubscriptionPaywallSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerController;
  bool _isPurchasing = false;

  /// Effective Google Play offer details per product ID once loaded.
  Map<String, StoreOfferInfo> _offerInfo = const {};

  /// Until Play answers, plans are presented with the trial.
  bool _offersLoaded = false;

  bool get _hasIntroOffer => _offerInfo.values.any((o) => o.hasIntroOffer);

  bool _hasTrial(SubscriptionPlan plan) =>
      !_offersLoaded || (_offerInfo[plan.productId]?.isTrial ?? false);

  int _trialDaysFor(SubscriptionPlan plan) =>
      _offerInfo[plan.productId]?.trialDays ?? 7;

  StoreOfferInfo? _infoFor(SubscriptionPlan plan) => _offerInfo[plan.productId];

  String _recurringPriceLabel(SubscriptionPlan plan) =>
      _infoFor(plan)?.recurringFormattedPrice ?? '₹${plan.priceInr}';

  int _recurringMonths(SubscriptionPlan plan) =>
      _infoFor(plan)?.recurringDurationMonths ?? plan.durationMonths;

  @override
  void initState() {
    super.initState();
    if (widget.offerOverrides != null) {
      _offerInfo = widget.offerOverrides!;
      _offersLoaded = true;
    } else if (SubscriptionService.instance.hasLoadedStoreProducts) {
      _offerInfo = {
        for (final plan in kSubscriptionPlans)
          if (SubscriptionService.instance.offerInfoFor(plan) != null)
            plan.productId: SubscriptionService.instance.offerInfoFor(plan)!,
      };
      _offersLoaded = _offerInfo.isNotEmpty;
    }
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      _shimmerController.value = 0.5;
    } else {
      _shimmerController.repeat();
      if (widget.offerOverrides == null) {
        _loadOffers();
      }
    }
  }

  Future<void> _loadOffers() async {
    if (kIsWeb) return;
    final service = SubscriptionService.instance;
    await service.initialize();
    if (service.isBillingAvailable && service.storeProducts.isEmpty) {
      await service.refreshProducts();
    }
    if (service.storeProducts.isEmpty) return;
    final offers = <String, StoreOfferInfo>{};
    for (final plan in kSubscriptionPlans) {
      final info = service.offerInfoFor(plan);
      if (info != null) offers[plan.productId] = info;
    }
    if (!mounted || offers.isEmpty) return;
    setState(() {
      _offerInfo = offers;
      _offersLoaded = true;
    });
  }

  String _trialTerms(String lang, SubscriptionPlan plan) {
    final d = _trialDaysFor(plan);
    final recurring = formatRecurringCycle(
      lang,
      _recurringPriceLabel(plan),
      _recurringMonths(plan),
    );
    switch (lang) {
      case 'hi':
        return '$d दिन मुफ्त (बाद में $recurring)';
      case 'en':
        return '$d days free, then $recurring';
      case 'mr':
      default:
        return '${_mrDigits(d)} दिवस मोफत, नंतर $recurring';
    }
  }

  String _introTerms(String lang, SubscriptionPlan plan, StoreOfferInfo info) {
    final introPrice = info.introFormattedPrice ?? '₹${info.introPriceAmount}';
    final introPeriod = formatIntroDuration(lang, info.introDurationMonths);
    final recurring = formatRecurringCycle(
      lang,
      info.recurringFormattedPrice,
      info.recurringDurationMonths,
    );
    switch (lang) {
      case 'hi':
        return '$introPeriod $introPrice, फिर $recurring';
      case 'en':
        return '$introPrice for $introPeriod, then $recurring';
      case 'mr':
      default:
        return '$introPeriod $introPrice, नंतर $recurring';
    }
  }

  @override
  void dispose() {
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = ref.watch(selectedPlanIndexProvider);
    final isPremium = ref.watch(isPremiumProvider);
    final lang = widget.langCode;
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      constraints: BoxConstraints(maxHeight: screenHeight * 0.88),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFBF2),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),

            // Header
            _buildHeader(lang),
            const SizedBox(height: 16),

            // Free Trial Banner
            _buildTrialBanner(lang),
            const SizedBox(height: 16),

            // Plan Cards
            ...List.generate(kSubscriptionPlans.length, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildPlanCard(
                  kSubscriptionPlans[index],
                  isSelected: selectedIndex == index,
                  index: index,
                  lang: lang,
                ),
              );
            }),
            const SizedBox(height: 12),

            // Benefits list
            _buildBenefits(lang),
            const SizedBox(height: 14),

            // Selected plan offer & cancellation terms summary
            _buildSelectedPlanTermsCard(
              lang,
              kSubscriptionPlans[selectedIndex],
            ),
            const SizedBox(height: 12),

            // Subscribe Button
            _buildSubscribeButton(lang, selectedIndex, isPremium),
            const SizedBox(height: 10),

            // Restore purchase + Terms + Dynamic Legal Footnote
            _buildFooterActions(lang, selectedIndex, isPremium),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(String lang) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3D6),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
          ),
          child: const Icon(
            Icons.workspace_premium_rounded,
            color: Color(0xFF8B1D18),
            size: 26,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lang == 'en' ? 'BhaktiDhara Premium' : 'भक्तिधारा प्रीमियम',
              style: GoogleFonts.mukta(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF7A0C08),
                height: 1.1,
              ),
            ),
            Text(
              lang == 'en'
                  ? 'Divine Astrology & Sacred Panchang'
                  : (lang == 'hi'
                        ? 'दैनिक ज्योतिष व संपूर्ण पंचांग'
                        : 'दैवी ज्योतिष व पवित्र पंचांग'),
              style: GoogleFonts.mukta(
                fontSize: 12.5,
                color: MandirTheme.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTrialBanner(String lang) {
    final trial =
        !_offersLoaded || _offerInfo.values.any((o) => o.isTrial);
    final festive = !trial && _hasIntroOffer;
    if (!trial && !festive) return const SizedBox.shrink();
    final base = festive ? const Color(0xFFE65100) : const Color(0xFF2E7D32);
    final glow = festive ? const Color(0xFFFFA000) : const Color(0xFF43A047);
    final String text;
    if (festive) {
      text = lang == 'en'
          ? '🪔 Diwali Intro Offer — Discounted 1st period, cancel anytime'
          : (lang == 'hi'
                ? '🪔 दिवाली ऑफर — पहली अवधि पर छूट, कभी भी रद्द करें'
                : '🪔 दिवाळी ऑफर — पहिल्या कालावधीवर सवलत, कधीही रद्द करा');
    } else {
      final trialEntry = _offerInfo.values.where((o) => o.isTrial).firstOrNull;
      final d = trialEntry?.trialDays ?? 7;
      text = lang == 'en'
          ? '🎉 $d Days FREE Trial — cancel anytime'
          : (lang == 'hi'
                ? '🎉 $d दिन मुफ्त ट्रायल — कभी भी रद्द करें'
                : '🎉 ${_mrDigits(d)} दिवस मोफत ट्रायल — कधीही रद्द करा');
    }
    return AnimatedBuilder(
      animation: _shimmerController,
      builder: (context, child) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                base,
                Color.lerp(base, glow, _shimmerController.value)!,
                base,
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: base.withValues(alpha: 0.3),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.celebration_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: GoogleFonts.mukta(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlanCard(
    SubscriptionPlan plan, {
    required bool isSelected,
    required int index,
    required String lang,
  }) {
    final info = _infoFor(plan);
    final hasIntro = info != null && info.hasIntroOffer;
    final recurringAmount = info?.recurringPriceAmount ?? plan.priceInr;
    final recurringLabel = _recurringPriceLabel(plan);
    final strikeLabel = hasIntro ? recurringLabel : '₹${plan.mrpInr}';
    final shownLabel = hasIntro
        ? (info.introFormattedPrice ?? '₹${info.introPriceAmount}')
        : recurringLabel;
    final discount = hasIntro && info.introPriceAmount != null && recurringAmount > 0
        ? (((recurringAmount - info.introPriceAmount!) / recurringAmount) * 100).round()
        : plan.discountPercent;
    return GestureDetector(
      onTap: () {
        ref.read(selectedPlanIndexProvider.notifier).state = index;
        BackendService.trackEvent('plan_select', item: plan.productId);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFFF8E7) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFD4AF37)
                : const Color(0xFFEEDCC7),
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            // Radio indicator
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF8B1D18)
                      : const Color(0xFFBDAB8E),
                  width: isSelected ? 2.5 : 1.5,
                ),
                color: isSelected
                    ? const Color(0xFF8B1D18)
                    : Colors.transparent,
              ),
              child: isSelected
                  ? const Icon(Icons.check, color: Colors.white, size: 14)
                  : null,
            ),
            const SizedBox(width: 12),

            // Plan name + per month
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        plan.label(lang),
                        style: GoogleFonts.mukta(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: MandirTheme.textDark,
                        ),
                      ),
                      if (plan.isRecommended) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFD4AF37), Color(0xFFFF8F00)],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            lang == 'en'
                                ? '⭐ BEST VALUE'
                                : (lang == 'hi'
                                      ? '⭐ सर्वश्रेष्ठ'
                                      : '⭐ सर्वोत्तम'),
                            style: GoogleFonts.mukta(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (_hasTrial(plan))
                    Text(
                      _trialTerms(lang, plan),
                      style: GoogleFonts.mukta(
                        fontSize: 12,
                        color: const Color(0xFF2E7D32),
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    )
                  else if (hasIntro)
                    Text(
                      _introTerms(lang, plan, info),
                      style: GoogleFonts.mukta(
                        fontSize: 12,
                        color: const Color(0xFFE65100),
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    )
                  else if (_recurringMonths(plan) > 1)
                    Text(
                      '${formatRecurringCycle(lang, recurringLabel, _recurringMonths(plan))} (₹${plan.perMonth}/${lang == 'en' ? 'mo' : 'मा.'})',
                      style: GoogleFonts.mukta(
                        fontSize: 12.5,
                        color: const Color(0xFF2E7D32),
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    Text(
                      formatRecurringCycle(lang, recurringLabel, 1),
                      style: GoogleFonts.mukta(
                        fontSize: 12.5,
                        color: const Color(0xFF2E7D32),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),

            // Price column with strikethrough MRP & period caption
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Strikethrough MRP / regular price
                Text(
                  strikeLabel,
                  style: GoogleFonts.mukta(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    decoration: TextDecoration.lineThrough,
                    decorationColor: Colors.red.shade400,
                    decorationThickness: 2,
                  ),
                ),
                // Actual price
                Text(
                  plan.durationMonths == 1 && !hasIntro
                      ? (lang == 'en' ? '$shownLabel/mo' : '$shownLabel/मा.')
                      : shownLabel,
                  style: GoogleFonts.mukta(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF8B1D18),
                    height: 1.05,
                  ),
                ),
                if (hasIntro)
                  Text(
                    formatIntroDuration(lang, info.introDurationMonths),
                    style: GoogleFonts.mukta(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFE65100),
                      height: 1.1,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 6),

            // Discount badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF8B1D18),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$discount%',
                style: GoogleFonts.mukta(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefits(String lang) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEEDCC7)),
      ),
      child: Column(
        children: [
          _buildBenefitRow(
            icon: Icons.auto_awesome,
            title: lang == 'en'
                ? 'Full 12 Rashi Forecast'
                : (lang == 'hi'
                      ? 'संपूर्ण 12 राशियों का विस्तृत राशिफल'
                      : 'संपूर्ण १२ राशींचे सविस्तर भविष्य'),
            subtitle: lang == 'en'
                ? 'Career, Wealth, Family & Health predictions'
                : (lang == 'hi'
                      ? 'करियर, धन, परिवार व स्वास्थ्य की भविष्यवाणी'
                      : 'करिअर, धन, कुटुंब व आरोग्याची अचूक माहिती'),
          ),
          const Divider(height: 16, color: Color(0xFFF3E7D5)),
          _buildBenefitRow(
            icon: Icons.wb_sunny_rounded,
            title: lang == 'en'
                ? 'All Sacred Muhurats & Kaal'
                : (lang == 'hi'
                      ? 'सभी शुभ मुहूर्त, अभिजित व राहु काल'
                      : 'सर्व शुभ मुहूर्त, अभिजीत व राहु काळ'),
            subtitle: lang == 'en'
                ? 'Accurate timings calculated for your city'
                : (lang == 'hi'
                      ? 'आपके शहर के अनुसार सटीक गणितीय समय'
                      : 'आपल्या शहरासाठी अचूक स्थानिक वेळ'),
          ),
          const Divider(height: 16, color: Color(0xFFF3E7D5)),
          _buildBenefitRow(
            icon: Icons.shield_rounded,
            title: lang == 'en'
                ? 'Astrological Remedies & Mantras'
                : (lang == 'hi'
                      ? 'दैनिक अचूक ज्योतिषीय उपाय व मंत्र'
                      : 'दैनिक अचूक ज्योतिषीय उपाय व प्रभावी मंत्र'),
            subtitle: lang == 'en'
                ? 'Deity worship guidance and lucky charms'
                : (lang == 'hi'
                      ? 'ईष्टदेव उपासना व भाग्यशाली रत्न मार्गदर्शन'
                      : 'इष्टदेवता उपासना व भाग्यशाली रत्न मार्गदर्शन'),
          ),
          const Divider(height: 16, color: Color(0xFFF3E7D5)),
          _buildBenefitRow(
            icon: Icons.block_rounded,
            title: lang == 'en'
                ? 'Completely Ad-Free Experience'
                : (lang == 'hi'
                      ? 'पूर्णतः विज्ञापन-मुक्त अनुभव'
                      : 'पूर्णतः जाहिरात-मुक्त अनुभव'),
            subtitle: lang == 'en'
                ? 'No banners, no interruptions — pure devotion'
                : (lang == 'hi'
                      ? 'कोई बैनर नहीं, कोई बाधा नहीं — शुद्ध भक्ति'
                      : 'कोणतेही बॅनर नाही, कोणताही अडथळा नाही — शुद्ध भक्ती'),
          ),
          const Divider(height: 16, color: Color(0xFFF3E7D5)),
          _buildBenefitRow(
            icon: Icons.photo_library_rounded,
            title: lang == 'en'
                ? 'Unlimited Greeting Cards'
                : (lang == 'hi'
                      ? 'असीमित शुभकामना कार्ड'
                      : 'अमर्यादित शुभेच्छा कार्ड'),
            subtitle: lang == 'en'
                ? 'No watermark, custom backgrounds'
                : (lang == 'hi'
                      ? 'बिना वॉटरमार्क, कस्टम बैकग्राउंड'
                      : 'वॉटरमार्क नाही, कस्टम बॅकग्राउंड'),
          ),
        ],
      ),
    );
  }

  Future<void> _purchase(
    SubscriptionPlan plan,
    String lang, {
    required String source,
  }) async {
    if (_isPurchasing) return;
    setState(() => _isPurchasing = true);
    BackendService.trackEvent(
      'subscribe_tap',
      item: plan.productId,
      props: {'source': source},
    );

    final success = await ref
        .read(subscriptionProvider.notifier)
        .purchasePlan(plan);

    if (mounted) {
      setState(() => _isPurchasing = false);
    }

    if (success && mounted) {
      final onTrial = ref.read(subscriptionProvider).isTrial;
      final days = _trialDaysFor(plan);
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF8B1D18),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Row(
            children: [
              const Icon(
                Icons.stars_rounded,
                color: Color(0xFFFFD54F),
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  onTrial
                      ? (lang == 'en'
                            ? '🎉 Your $days-day free trial has started!'
                            : (lang == 'hi'
                                  ? '🎉 आपका $days दिन का मुफ्त ट्रायल शुरू!'
                                  : '🎉 तुमचा ${_mrDigits(days)} दिवसांचा मोफत ट्रायल सुरू!'))
                      : (lang == 'en'
                            ? '🎉 Premium is now active!'
                            : (lang == 'hi'
                                  ? '🎉 प्रीमियम सक्रिय!'
                                  : '🎉 प्रीमियम सक्रिय!')),
                  style: GoogleFonts.mukta(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } else if (mounted) {
      final errorMsg = ref.read(subscriptionProvider.notifier).lastError;
      if (errorMsg == null) {
        BackendService.trackEvent(
          'subscription_purchase_cancel',
          item: plan.productId,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor:
                errorMsg == SubscriptionService.pendingPaymentMessage
                    ? Colors.orange.shade800
                    : Colors.red.shade900,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            content: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    errorMsg,
                    style: GoogleFonts.mukta(fontSize: 13, color: Colors.white),
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    }
  }

  Widget _buildSelectedPlanTermsCard(String lang, SubscriptionPlan plan) {
    final info = _infoFor(plan);
    final isTrial = _hasTrial(plan);
    final hasIntro = !isTrial && info != null && info.hasIntroOffer;
    final recurring = formatRecurringCycle(
      lang,
      _recurringPriceLabel(plan),
      _recurringMonths(plan),
    );
    final String summary;

    if (isTrial) {
      final d = _trialDaysFor(plan);
      summary = lang == 'en'
          ? '• Offer ends: Your $d-day free trial ends after $d days.\n'
                '• Cost after trial: Automatically renews at $recurring once the trial ends.\n'
                '• How to cancel: Cancel anytime at least 24 hours before the trial ends via Google Play Store → Profile → Payments & subscriptions → Subscriptions → BhaktiDhara → Cancel.'
          : (lang == 'hi'
                ? '• ऑफर समाप्ति: $d दिन का मुफ्त ट्रायल $d दिन बाद समाप्त होगा।\n'
                      '• ट्रायल के बाद शुल्क: ट्रायल समाप्त होने पर $recurring की दर से स्वतः नवीनीकरण होगा।\n'
                      '• रद्द कैसे करें: ट्रायल खत्म होने से कम से कम 24 घंटे पहले Google Play Store → प्रोफाइल → भुगतान और सदस्यताएं → सदस्यता → BhaktiDhara → रद्द करें से कभी भी रद्द करें।'
                : '• ऑफर समाप्ती: तुमचा ${_mrDigits(d)} दिवसांचा मोफत ट्रायल ${_mrDigits(d)} दिवसांनंतर संपेल.\n'
                      '• ट्रायलनंतर शुल्क: ट्रायल संपल्यानंतर $recurring दराने सदस्यता आपोआप रिन्यू होईल.\n'
                      '• रद्द कसे करावे: ट्रायल संपण्याच्या किमान २४ तास आधी Google Play Store → प्रोफाईल → पेमेंट्स आणि सदस्यता → BhaktiDhara → सदस्यता रद्द करा मधून कधीही रद्द करा.');
    } else if (hasIntro) {
      final introPrice = info.introFormattedPrice ?? '₹${info.introPriceAmount}';
      final introPeriod = formatIntroDuration(lang, info.introDurationMonths);
      final introEnd = formatIntroEndDuration(lang, info.introDurationMonths);
      summary = lang == 'en'
          ? '• Offer ends: Pay $introPrice today for $introPeriod. Introductory pricing ends after $introEnd.\n'
                '• Cost after offer: Automatically renews at $recurring once the introductory period ends.\n'
                '• How to cancel: Cancel anytime at least 24 hours before renewal via Google Play Store → Profile → Payments & subscriptions → Subscriptions → BhaktiDhara → Cancel.'
          : (lang == 'hi'
                ? '• ऑफर समाप्ति: $introPeriod के लिए आज $introPrice दें। यह शुरुआती ऑफर $introEnd बाद समाप्त होगा।\n'
                      '• ऑफर के बाद शुल्क: शुरुआती अवधि समाप्त होने पर $recurring की दर से स्वतः नवीनीकरण होगा।\n'
                      '• रद्द कैसे करें: नवीनीकरण से कम से कम 24 घंटे पहले Google Play Store → प्रोफाइल → भुगतान और सदस्यताएं → सदस्यता → BhaktiDhara → रद्द करें से कभी भी रद्द करें।'
                : '• ऑफर समाप्ती: $introPeriod साठी आज $introPrice भरा. ही प्रारंभिक ऑफर $introEnd नंतर संपेल.\n'
                      '• ऑफरनंतर शुल्क: प्रारंभिक कालावधी संपल्यानंतर $recurring दराने सदस्यता आपोआप रिन्यू होईल.\n'
                      '• रद्द कसे करावे: नूतनीकरणाच्या किमान २४ तास आधी Google Play Store → प्रोफाईल → पेमेंट्स आणि सदस्यता → BhaktiDhara → सदस्यता रद्द करा मधून कधीही रद्द करा.');
    } else {
      summary = lang == 'en'
          ? '• Billing & renewal: Charged $recurring today and renews automatically each billing period until cancelled.\n'
                '• How to cancel: Cancel anytime at least 24 hours before renewal via Google Play Store → Profile → Payments & subscriptions → Subscriptions → BhaktiDhara → Cancel.'
          : (lang == 'hi'
                ? '• बिलिंग व नवीनीकरण: आज $recurring शुल्क लगेगा और रद्द करने तक हर अवधि में स्वतः नवीनीकरण होगा।\n'
                      '• रद्द कैसे करें: नवीनीकरण से कम से कम 24 घंटे पहले Google Play Store → प्रोफाइल → भुगतान और सदस्यताएं → सदस्यता → BhaktiDhara → रद्द करें से कभी भी रद्द करें।'
                : '• बिलिंग व नूतनीकरण: आज $recurring शुल्क आकारले जाईल आणि रद्द करेपर्यंत प्रत्येक कालावधीत आपोआप रिन्यू होईल.\n'
                      '• रद्द कसे करावे: नूतनीकरणाच्या किमान २४ तास आधी Google Play Store → प्रोफाईल → पेमेंट्स आणि सदस्यता → BhaktiDhara → सदस्यता रद्द करा मधून कधीही रद्द करा.');
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E8),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD4AF37), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            lang == 'en'
                ? 'Offer Terms & How to Cancel'
                : (lang == 'hi'
                      ? 'ऑफर के नियम व रद्द करने की विधि'
                      : 'ऑफरच्या अटी व रद्द करण्याची पद्धत'),
            style: GoogleFonts.mukta(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: const Color(0xFF7A0C08),
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            summary,
            style: GoogleFonts.mukta(
              fontSize: 11.5,
              color: const Color(0xFF3E2D1C),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubscribeButton(String lang, int selectedIndex, bool isPremium) {
    final plan = kSubscriptionPlans[selectedIndex];

    return SizedBox(
      width: double.infinity,
      height: 56,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF8B1D18), Color(0xFFE65100)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8B1D18).withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: _isPurchasing
              ? null
              : () => _purchase(plan, lang, source: 'button'),
          child: _isPurchasing
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.center,
                        child: Text(
                          _subscribeButtonText(lang, plan),
                          style: GoogleFonts.mukta(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  String _subscribeButtonText(String lang, SubscriptionPlan plan) {
    final info = _infoFor(plan);
    if (_hasTrial(plan)) {
      final d = _trialDaysFor(plan);
      final recurring = formatRecurringCycle(
        lang,
        _recurringPriceLabel(plan),
        _recurringMonths(plan),
      );
      switch (lang) {
        case 'hi':
          return '$d दिन मुफ्त ट्रायल शुरू करें (फिर $recurring)';
        case 'en':
          return 'Start $d-Day Free Trial (then $recurring)';
        case 'mr':
        default:
          return '${_mrDigits(d)} दिवस मोफत ट्रायल सुरू करा (नंतर $recurring)';
      }
    }
    if (info != null && info.hasIntroOffer) {
      final introPrice = info.introFormattedPrice ?? '₹${info.introPriceAmount}';
      final recurring = formatRecurringCycle(
        lang,
        info.recurringFormattedPrice,
        info.recurringDurationMonths,
      );
      switch (lang) {
        case 'hi':
          return 'दिवाली ऑफर पाएं • $introPrice (फिर $recurring)';
        case 'en':
          return 'Get Intro Offer • $introPrice (then $recurring)';
        case 'mr':
        default:
          return 'दिवाळी ऑफर मिळवा • $introPrice (नंतर $recurring)';
      }
    }
    final recurring = formatRecurringCycle(
      lang,
      _recurringPriceLabel(plan),
      _recurringMonths(plan),
    );
    switch (lang) {
      case 'hi':
        return 'सदस्यता लें • ${plan.labelHi()} ($recurring)';
      case 'en':
        return 'Subscribe • ${plan.labelEn()} ($recurring)';
      case 'mr':
      default:
        return 'सदस्यता घ्या • ${plan.labelMr()} ($recurring)';
    }
  }

  Widget _buildFooterActions(String lang, int selectedIndex, bool isPremium) {
    final isEn = lang == 'en';
    final isHi = lang == 'hi';
    final selectedPlan = kSubscriptionPlans[selectedIndex];
    final info = _infoFor(selectedPlan);
    final isTrial = _hasTrial(selectedPlan);
    final hasIntro = !isTrial && info != null && info.hasIntroOffer;
    final recurring = formatRecurringCycle(
      lang,
      _recurringPriceLabel(selectedPlan),
      _recurringMonths(selectedPlan),
    );
    final String legalNote;
    if (isTrial) {
      final d = _trialDaysFor(selectedPlan);
      legalNote = isEn
          ? '• Trial & Renewal: Free for $d days. After the $d-day trial ends, your Google Play account is charged $recurring and renews automatically unless cancelled at least 24 hours before the trial ends.\n• Cancel Anytime: Open Google Play Store → Payments & subscriptions → Subscriptions → BhaktiDhara → Cancel (or tap Manage / Cancel Subscription above).'
          : (isHi
                ? '• ट्रायल व नवीनीकरण: $d दिन मुफ्त। $d दिन का ट्रायल समाप्त होने पर $recurring का शुल्क लगेगा और रद्द न करने पर स्वतः नवीनीकरण होगा।\n• कभी भी रद्द करें: Google Play Store → भुगतान और सदस्यताएं → सदस्यता → BhaktiDhara → रद्द करें (या ऊपर सदस्यता प्रबंधित / रद्द करें बटन दबाएं)।'
                : '• ट्रायल व नूतनीकरण: ${_mrDigits(d)} दिवस मोफत. ${_mrDigits(d)} दिवसांचा ट्रायल संपल्यानंतर $recurring शुल्क आकारले जाईल आणि किमान २४ तास आधी रद्द न केल्यास सदस्यता आपोआप रिन्यू होईल.\n• कधीही रद्द करा: Google Play Store → पेमेंट्स आणि सदस्यता → BhaktiDhara → रद्द करा (किंवा वरील सदस्यता व्यवस्थापित / रद्द करा बटण वापरा).');
    } else if (hasIntro) {
      final introPrice = info.introFormattedPrice ?? '₹${info.introPriceAmount}';
      final introPeriod = formatIntroDuration(lang, info.introDurationMonths);
      final introEnd = formatIntroEndDuration(lang, info.introDurationMonths);
      legalNote = isEn
          ? '• Intro Offer & Renewal: Charged $introPrice today for $introPeriod. After $introEnd, your subscription automatically renews at $recurring unless cancelled at least 24 hours before the offer ends.\n• Cancel Anytime: Open Google Play Store → Payments & subscriptions → Subscriptions → BhaktiDhara → Cancel (or tap Manage / Cancel Subscription above).'
          : (isHi
                ? '• शुरुआती ऑफर व नवीनीकरण: $introPeriod के लिए आज $introPrice शुल्क लगेगा। $introEnd बाद, रद्द न करने पर $recurring की दर से स्वतः नवीनीकरण होगा।\n• कभी भी रद्द करें: Google Play Store → भुगतान और सदस्यताएं → सदस्यता → BhaktiDhara → रद्द करें (या ऊपर सदस्यता प्रबंधित / रद्द करें बटन दबाएं)।'
                : '• प्रारंभिक ऑफर व नूतनीकरण: $introPeriod साठी आज $introPrice शुल्क आकारले जाईल. $introEnd नंतर, किमान २४ तास आधी रद्द न केल्यास $recurring दराने आपोआप रिन्यू होईल.\n• कधीही रद्द करा: Google Play Store → पेमेंट्स आणि सदस्यता → BhaktiDhara → रद्द करा (किंवा वरील सदस्यता व्यवस्थापित / रद्द करा बटण वापरा).');
    } else {
      legalNote = isEn
          ? '• Auto-Renewal: Charged $recurring upon confirmation and renews automatically unless cancelled at least 24 hours before the end of the current period.\n• Cancel Anytime: Open Google Play Store → Payments & subscriptions → Subscriptions → BhaktiDhara → Cancel (or tap Manage / Cancel Subscription above).'
          : (isHi
                ? '• स्वतः नवीनीकरण: पुष्टि पर $recurring शुल्क लगेगा और वर्तमान अवधि समाप्त होने से 24 घंटे पहले रद्द न करने पर स्वतः नवीनीकरण होगा।\n• कभी भी रद्द करें: Google Play Store → भुगतान और सदस्यताएं → सदस्यता → BhaktiDhara → रद्द करें।'
                : '• स्वयं-नूतनीकरण: पुष्टीनंतर $recurring शुल्क आकारले जाईल आणि कालावधी संपण्याच्या २४ तास आधी रद्द न केल्यास आपोआप रिन्यू होईल.\n• कधीही रद्द करा: Google Play Store → पेमेंट्स आणि सदस्यता → BhaktiDhara → रद्द करा.');
    }

    return Column(
      children: [
        // 1. Manage / Cancel Subscription Button (Prominent & Compliant with FTC Click to Cancel & Google Play)
        OutlinedButton.icon(
          onPressed: () =>
              SubscriptionService.instance.openManageSubscription(),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF8B1D18),
            side: const BorderSide(color: Color(0xFFD4AF37), width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
          icon: const Icon(Icons.manage_accounts_rounded, size: 18),
          label: Text(
            isEn
                ? 'Manage / Cancel Subscription'
                : (isHi
                      ? 'सदस्यता प्रबंधित / रद्द करें'
                      : 'सदस्यता व्यवस्थापित / रद्द करा'),
            style: GoogleFonts.mukta(fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 10),

        // 2. Action links: Restore | Terms of Use | Privacy Policy
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            // Restore Purchases
            GestureDetector(
              onTap: () async {
                final restored = await ref
                    .read(subscriptionProvider.notifier)
                    .restorePurchase();
                if (mounted) {
                  if (restored) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isEn
                              ? '✅ Purchase restored successfully!'
                              : (isHi
                                    ? '✅ खरीदी सफलतापूर्वक पुनर्प्राप्त!'
                                    : '✅ खरेदी यशस्वीरीत्या पुनर्प्राप्त!'),
                        ),
                        backgroundColor: const Color(0xFF2E7D32),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          isEn
                              ? 'No previous purchase found'
                              : (isHi
                                    ? 'पिछली खरीदी नहीं मिली'
                                    : 'मागील खरेदी सापडली नाही'),
                        ),
                        backgroundColor: Colors.orange.shade800,
                      ),
                    );
                  }
                }
              },
              child: Text(
                isEn
                    ? 'Restore Purchase'
                    : (isHi
                          ? 'खरीदी पुनर्प्राप्त करें'
                          : 'खरेदी पुनर्प्राप्त करा'),
                style: GoogleFonts.mukta(
                  fontSize: 12,
                  color: MandirTheme.textMuted,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            Text(
              '•',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
            ),
            // Terms of Use
            GestureDetector(
              onTap: () => showSubscriptionTermsDialog(context, lang),
              child: Text(
                isEn ? 'Terms of Use' : (isHi ? 'नियम व शर्तें' : 'नियम व अटी'),
                style: GoogleFonts.mukta(
                  fontSize: 12,
                  color: MandirTheme.textMuted,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            Text(
              '•',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
            ),
            // Privacy Policy
            GestureDetector(
              onTap: () async {
                final uri = Uri.parse(
                  'https://adityakaldhone.github.io/BhaktiDhara/privacy.html',
                );
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } else if (mounted) {
                  showSubscriptionTermsDialog(context, lang);
                }
              },
              child: Text(
                isEn
                    ? 'Privacy Policy'
                    : (isHi ? 'गोपनीयता नीति' : 'गोपनीयता धोरण'),
                style: GoogleFonts.mukta(
                  fontSize: 12,
                  color: MandirTheme.textMuted,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. Clear Plan-Aware Legal Auto-Renewal, Offer & Cancellation Footnote
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFF9F3E8),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFEADBCE), width: 0.8),
          ),
          child: Text(
            legalNote,
            textAlign: TextAlign.center,
            style: GoogleFonts.mukta(
              fontSize: 11,
              color: MandirTheme.textMuted.withValues(alpha: 0.85),
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

/// In-app Subscription Terms & Cancellation Policy Dialog.
/// Guarantees transparent disclosure of recurring billing, free trial, and 1-tap cancellation.
void showSubscriptionTermsDialog(BuildContext context, String lang) {
  final isEn = lang == 'en';
  final isHi = lang == 'hi';

  showDialog(
    context: context,
    builder: (ctx) {
      return AlertDialog(
        backgroundColor: const Color(0xFFFFFBF2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.gavel_rounded, color: Color(0xFF8B1D18), size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEn
                    ? 'Subscription Terms & Policy'
                    : (isHi ? 'सदस्यता नियम व नीतियां' : 'सदस्यता नियम व अटी'),
                style: GoogleFonts.mukta(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF5D120B),
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildTermsSection(
                icon: Icons.autorenew_rounded,
                title: isEn
                    ? '1. Automatic Renewal'
                    : (isHi ? '1. स्वतः नवीनीकरण' : '1. स्वयं-नूतनीकरण'),
                description: isEn
                    ? 'All subscriptions auto-renew at the end of each billing cycle (monthly, 3-month, 6-month, or annual) unless cancelled at least 24 hours prior to the renewal date. Payments are billed securely via Google Play.'
                    : (isHi
                          ? 'सभी सदस्यताएं बिलिंग चक्र के अंत में स्वतः नवीनीकृत होती हैं। नवीनीकरण से कम से कम 24 घंटे पहले रद्द न करने पर Google Play से शुल्क लिया जाएगा।'
                          : 'सर्व सदस्यता कालावधी संपल्यावर आपोआप रिन्यू होतात. नूतनीकरणाच्या किमान २४ तास आधी रद्द न केल्यास Google Play द्वारे पेमेंट घेतले जाईल.'),
              ),
              const SizedBox(height: 12),
              _buildTermsSection(
                icon: Icons.card_giftcard_rounded,
                title: isEn
                    ? '2. Free Trials & Introductory Offers'
                    : (isHi
                          ? '2. मुफ्त ट्रायल व शुरुआती ऑफर'
                          : '2. मोफत ट्रायल व प्रारंभिक ऑफर'),
                description: isEn
                    ? 'Eligible new subscribers may receive a 7-day free trial or an introductory first-period discount (e.g., Diwali Offer). When the free trial or introductory period ends, your Google Play account automatically renews at the regular plan price shown in your cart (₹51/month, ₹129 every 3 months, ₹229 every 6 months, or ₹399/year) unless cancelled at least 24 hours before the offer ends.'
                    : (isHi
                          ? 'पात्र उपयोगकर्ताओं को 7 दिन का मुफ्त ट्रायल या शुरुआती अवधि की छूट (जैसे दिवाली ऑफर) मिल सकती है। ट्रायल या शुरुआती अवधि समाप्त होने पर, यदि आपने समाप्ति से कम से कम 24 घंटे पहले रद्द नहीं किया है, तो आपकी सदस्यता नियमित प्लान मूल्य (₹51/माह, हर 3 महीने ₹129, हर 6 महीने ₹229, या ₹399/साल) पर स्वतः नवीनीकृत हो जाएगी।'
                          : 'पात्र वापरकर्त्यांना ७ दिवसांचा मोफत ट्रायल किंवा पहिल्या कालावधीवर सवलत (उदा. दिवाळी ऑफर) मिळू शकते. ट्रायल किंवा प्रारंभिक कालावधी संपण्याच्या किमान २४ तास आधी रद्द न केल्यास, तुमची सदस्यता नियमित प्लान दराने (₹५१/महिना, दर ३ महिन्यांनी ₹१२९, दर ६ महिन्यांनी ₹२२९ किंवा ₹३९९/वर्ष) आपोआप रिन्यू होईल.'),
              ),
              const SizedBox(height: 12),
              _buildTermsSection(
                icon: Icons.cancel_outlined,
                title: isEn
                    ? '3. How to Cancel Anytime'
                    : (isHi
                          ? '3. सदस्यता कैसे रद्द करें'
                          : '3. सदस्यता कशी रद्द करावी'),
                description: isEn
                    ? 'You can cancel anytime in 1 tap without any fee. Open Google Play Store ➔ Tap Profile icon ➔ Payments & Subscriptions ➔ Subscriptions ➔ BhaktiDhara ➔ Cancel Subscription. VIP benefits remain active until the billing cycle expires.'
                    : (isHi
                          ? 'आप कभी भी बिना किसी शुल्क के सदस्यता रद्द कर सकते हैं। Google Play Store ➔ प्रोफाइल ➔ भुगतान और सदस्यताएं ➔ सदस्यता ➔ BhaktiDhara ➔ सदस्यता रद्द करें पर टैप करें।'
                          : 'आपण कोणत्याही शुल्काशिवाय कधीही रद्द करू शकता. Google Play Store ➔ प्रोफाईल ➔ पेमेंट्स आणि सदस्यता ➔ BhaktiDhara ➔ सदस्यता रद्द करा वर टॅप करा.'),
              ),
              const SizedBox(height: 12),
              _buildTermsSection(
                icon: Icons.shield_outlined,
                title: isEn
                    ? '4. Privacy & Payment Security'
                    : (isHi
                          ? '4. गोपनीयता व डेटा सुरक्षा'
                          : '4. गोपनीयता व डेटा सुरक्षा'),
                description: isEn
                    ? 'In accordance with DPDP and consumer protection guidelines, BhaktiDhara never stores or accesses your bank accounts, credit cards, or UPI PINs. All billing transactions are encrypted and processed by Google Play.'
                    : (isHi
                          ? 'DPDP और उपभोक्ता नियमों के तहत, BhaktiDhara आपके बैंक, कार्ड या UPI विवरण को संग्रहीत नहीं करता। सभी भुगतान Google Play द्वारा सुरक्षित हैं।'
                          : 'DPDP नियमांनुसार BhaktiDhara तुमचे बँक, कार्ड किंवा UPI तपशील कधीही साठवत नाही. सर्व व्यवहार Google Play द्वारे सुरक्षितपणे केले जातात.'),
              ),
              const SizedBox(height: 16),
              // Direct button to open Google Play Subscriptions
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    SubscriptionService.instance.openManageSubscription();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B1D18),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(
                    isEn
                        ? 'Open Google Play Subscriptions'
                        : (isHi
                              ? 'Google Play सदस्यताएं खोलें'
                              : 'Google Play सदस्यता उघडा'),
                    style: GoogleFonts.mukta(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              isEn ? 'Close' : (isHi ? 'बंद करें' : 'बंद करा'),
              style: GoogleFonts.mukta(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF8B1D18),
              ),
            ),
          ),
        ],
      );
    },
  );
}

Widget _buildTermsSection({
  required IconData icon,
  required String title,
  required String description,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: const Color(0xFF8B1D18)),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.mukta(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2C2416),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              description,
              style: GoogleFonts.mukta(
                fontSize: 12,
                color: const Color(0xFF6B5843),
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

// ═══════════════════════════════════════════════════════════════════════════════
// HELPER WIDGET
// ═══════════════════════════════════════════════════════════════════════════════

Widget _buildBenefitRow({
  required IconData icon,
  required String title,
  required String subtitle,
}) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3D6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF8B1D18)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.mukta(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: MandirTheme.textDark,
                height: 1.1,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.mukta(
                fontSize: 12,
                color: MandirTheme.textMuted,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
