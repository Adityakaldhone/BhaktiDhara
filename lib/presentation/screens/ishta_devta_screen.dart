import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nitya_aarti/core/theme/app_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../core/theme/theme.dart';
import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/bhakti_deity.dart';
import '../../domain/logic/deity_picker_sections.dart';
import '../../domain/logic/indian_states.dart';
import '../../domain/logic/ishta_devta.dart';
import '../../features/mandir/screens/real_garbhagriha_screen.dart';
import '../../l10n/app_localizations.dart';
import '../../services/ad_units.dart';
import '../../services/app_open_ad_service.dart';
import '../../services/app_permission_service.dart';
import '../../services/backend_service.dart';
import '../providers/aarti_favorites_provider.dart';
import '../providers/aarti_providers.dart';
import '../providers/bhakti_darshan_providers.dart';
import '../providers/locale_provider.dart';
import '../providers/nitya_onboarding_providers.dart';
import '../providers/user_state_provider.dart';
import '../widgets/app_banner_ad.dart';
import '../widgets/bhakti/deity_cutout_image.dart';
import '../widgets/language_prayer_choice_sheet.dart';
import '../widgets/request_deity_sheet.dart';
import 'dashboard_screen.dart';

/// Makes [deity] the Ishta Devta and swaps the previous deity's pinned genuine
/// prayer in मेरी नित्य आरती for [aarti] (when [aarti] is published).
void changeIshtaDevta(
  WidgetRef ref,
  BhaktiDeity deity,
  AartiItem? aarti, {
  required String source,
}) {
  final previousKey = ref.read(ishtaDevtaProvider);
  final catalog = ref.read(aartiCatalogProvider).valueOrNull ?? const [];
  final lang = ref.read(localeProvider).languageCode;
  final favorites = ref.read(aartiFavoritesProvider);
  final previousAarti = ref
      .read(allBhaktiDeitiesProvider)
      .where((d) => d.key == previousKey && d.key != deity.key)
      .map(
        (d) => mainAartiFor(
          d,
          catalog,
          preferredLanguage: lang,
          savedPrayerIds: favorites,
        ),
      )
      .firstOrNull;
  ref.read(ishtaDevtaProvider.notifier).select(deity.key, source: source);
  ref
      .read(aartiFavoritesProvider.notifier)
      .replace(previousAarti?.id, aarti?.id);
}

/// State-first deity picker shown after language selection (or from More).
///
/// Browse mode shows:
/// 1. Popular in the user's preferred state (if known),
/// 2. Common deities across India,
/// 3. Deities from neighbouring states,
/// 4. Browse all states, saints (Sadgurus, Varkari, Nath) & local/family deities.
class IshtaDevtaScreen extends ConsumerStatefulWidget {
  const IshtaDevtaScreen({super.key, this.changing = false});

  final bool changing;

  @override
  ConsumerState<IshtaDevtaScreen> createState() => _IshtaDevtaScreenState();
}

class _IshtaDevtaScreenState extends ConsumerState<IshtaDevtaScreen> {
  final TextEditingController _searchController = TextEditingController();
  final stt.SpeechToText _speechToText = stt.SpeechToText();
  String _searchQuery = '';
  BhaktiDeityCategory? _activeCategory;
  String? _browseStateFilter;
  bool _speechEnabled = false;
  bool _isListening = false;

  static String _t(
    String lang, {
    required String en,
    required String hi,
    required String mr,
  }) => lang == 'en' ? en : (lang == 'mr' ? mr : hi);

  @override
  void dispose() {
    if (_isListening) {
      unawaited(_speechToText.stop());
    }
    _searchController.dispose();
    super.dispose();
  }

  void _openDashboard(NavigatorState nav, {bool enterMandir = true}) {
    if (!widget.changing) {
      if (enterMandir) {
        AppOpenAdService.instance.setOnboardingPending(true);
        nav.pushReplacement(
          PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (_, _, _) =>
                const MandirDashboardScreen(deferStartupPermissions: true),
          ),
        );
        nav.push(
          PageRouteBuilder<void>(
            transitionDuration: const Duration(milliseconds: 320),
            reverseTransitionDuration: const Duration(milliseconds: 260),
            pageBuilder: (_, _, _) =>
                const RealGarbhagrihaScreen(fromOnboarding: true),
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          ),
        ).then((_) async {
          // Home is now on screen: ask for notification and location here.
          // Wait for the Mandir's exit transition to finish first.
          await Future<void>.delayed(const Duration(milliseconds: 400));
          await AppPermissionService.requestOnboardingPermissions();
        });
        return;
      }
      AppOpenAdService.instance.setOnboardingPending(false);
    }
    nav.pushReplacement(
      MaterialPageRoute(builder: (_) => const MandirDashboardScreen()),
    );
  }

  void _skip(BuildContext context) {
    BackendService.trackEvent('ishta_skipped');
    _openDashboard(Navigator.of(context), enterMandir: false);
  }

  Future<void> _select(
    BuildContext context,
    DefaultPrayerResolution resolution,
  ) async {
    HapticFeedback.selectionClick();
    final deity = resolution.deity;
    final lang = ref.read(localeProvider).languageCode;
    AartiItem? prayer = resolution.resolvedPrayer;
    if (resolution.needsLanguageChoice) {
      final chosen = await showLanguagePrayerChoiceSheet(
        context,
        deity: deity,
        choices: resolution.availableChoices,
        lang: lang,
        source: widget.changing
            ? 'ishta_change_choice'
            : 'ishta_onboarding_choice',
      );
      if (!context.mounted || chosen == null) return;
      prayer = switch (chosen) {
        SelectedExistingPrayerChoice(:final prayer) => prayer,
        ContinueWithDeityOnlyChoice() => null,
      };
    }
    if (!context.mounted) return;
    final nav = Navigator.of(context);
    final name = deity.localizedName(lang);
    if (widget.changing) {
      changeIshtaDevta(ref, deity, prayer, source: 'more');
      final messenger = ScaffoldMessenger.of(context);
      nav.pop();
      final msg = prayer == null
          ? _t(
              lang,
              en: '$name is now your Ishta Devta',
              hi: '$name अब आपके इष्ट देव हैं',
              mr: '$name आता तुमचे इष्ट दैवत आहेत',
            )
          : prayer.isAarti
          ? _t(
              lang,
              en: '$name is now your Ishta Devta — aarti added to Daily',
              hi: '$name अब आपके इष्ट देव — आरती नित्य में जोड़ी',
              mr: '$name आता तुमचे इष्ट दैवत — आरती नित्य मध्ये जोडली',
            )
          : _t(
              lang,
              en: '$name selected — ${prayer.primaryTypeLabel(lang)} added to Daily',
              hi: '$name चुने गए — ${prayer.primaryTypeLabel(lang)} नित्य में जोड़ा गया',
              mr: '$name निवडले — ${prayer.primaryTypeLabel(lang)} नित्यमध्ये जोडले',
            );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
      return;
    }
    ref.read(ishtaDevtaProvider.notifier).select(deity.key);
    if (prayer != null && !isSyntheticFallbackPrayerId(prayer.id)) {
      ref.read(aartiFavoritesProvider.notifier).pin(prayer.id);
    }
    _openDashboard(nav);
  }

  void _showRequestDeitySheet(
    BuildContext context,
    String lang, {
    String initialText = '',
  }) {
    showRequestDeitySheet(
      context,
      lang: lang,
      initialText: initialText,
      source: 'ishta_devta_screen',
      onSubmitted: () {
        if (!widget.changing) {
          final catalog = ref.read(aartiCatalogProvider).valueOrNull;
          if (catalog != null) {
            final ganesh = ishtaOrDefault(null);
            final aarti = mainAartiFor(
              ganesh,
              catalog,
              preferredLanguage: lang,
              savedPrayerIds: ref.read(aartiFavoritesProvider),
            );
            ref.read(ishtaDevtaProvider.notifier).select(ganesh.key);
            if (aarti != null) {
              ref.read(aartiFavoritesProvider.notifier).pin(aarti.id);
            }
          }
          _openDashboard(Navigator.of(context));
        }
      },
    );
  }

  Future<void> _showStateSelectorSheet(
    BuildContext context,
    String lang, {
    required String? currentCode,
    required bool isBrowseFilter,
  }) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MandirTheme.backgroundCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final height = MediaQuery.sizeOf(sheetCtx).height * 0.7;
        return SizedBox(
          height: height,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: MandirTheme.cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _t(
                    lang,
                    en: 'Choose your state',
                    hi: 'अपना राज्य चुनें',
                    mr: 'तुमचे राज्य निवडा',
                  ),
                  style: AppFonts.mukta(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: MandirTheme.secondaryMaroon,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    children: [
                      if (currentCode != null)
                        ListTile(
                          key: const Key('ishta-state-clear'),
                          leading: const Icon(
                            Icons.public_rounded,
                            color: MandirTheme.secondaryMaroon,
                          ),
                          title: Text(
                            isBrowseFilter
                                ? _t(
                                    lang,
                                    en: 'All States',
                                    hi: 'सभी राज्य',
                                    mr: 'सर्व राज्ये',
                                  )
                                : _t(
                                    lang,
                                    en: 'Show all / Reset state filter',
                                    hi: 'सभी राज्य दिखाएं',
                                    mr: 'सर्व राज्ये दाखवा',
                                  ),
                            style: AppFonts.mukta(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onTap: () => Navigator.of(sheetCtx).pop('__clear__'),
                        ),
                      for (final st in kIndianStates)
                        ListTile(
                          key: Key('ishta-state-opt-${st.code}'),
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: st.code == currentCode
                                ? MandirTheme.primarySaffron
                                : MandirTheme.imageSurface,
                            child: Text(
                              st.code,
                              style: AppFonts.mukta(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: st.code == currentCode
                                    ? Colors.white
                                    : MandirTheme.secondaryMaroon,
                              ),
                            ),
                          ),
                          title: Text(
                            st.label(lang),
                            style: AppFonts.mukta(
                              fontSize: 17,
                              fontWeight: st.code == currentCode
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: MandirTheme.textDark,
                            ),
                          ),
                          trailing: st.code == currentCode
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: MandirTheme.primarySaffron,
                                )
                              : null,
                          onTap: () => Navigator.of(sheetCtx).pop(st.code),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen == null || !mounted) return;
    if (isBrowseFilter) {
      setState(() {
        _browseStateFilter = chosen == '__clear__' ? null : chosen;
      });
    } else {
      await ref
          .read(preferredStateOverrideProvider.notifier)
          .setStateCode(chosen == '__clear__' ? null : chosen);
    }
  }

  Future<void> _toggleVoiceSearch(String lang, AppLocalizations? l10n) async {
    if (_isListening) {
      await _speechToText.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    if (!_speechEnabled) {
      try {
        _speechEnabled = await _speechToText.initialize(
          onError: (_) {
            if (mounted) setState(() => _isListening = false);
          },
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              if (mounted) setState(() => _isListening = false);
            }
          },
        );
      } catch (_) {
        _speechEnabled = false;
      }
      if (!_speechEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  l10n?.speechNotAvailable ??
                      _t(
                        lang,
                        en: 'Voice search is not available on this device',
                        hi: 'इस डिवाइस पर आवाज़ से खोज उपलब्ध नहीं है',
                        mr: 'या डिव्हाइसवर व्हॉइस शोध उपलब्ध नाही',
                      ),
                ),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }
        return;
      }
    }

    var targetLocale = switch (lang) {
      'hi' => 'hi_IN',
      'mr' => 'mr_IN',
      _ => 'en_IN',
    };
    try {
      final locales = await _speechToText.locales();
      final prefixMatch = locales
          .where((l) => l.localeId.toLowerCase().startsWith(lang))
          .toList();
      if (prefixMatch.isNotEmpty) {
        targetLocale = prefixMatch.first.localeId;
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() => _isListening = true);
    await _speechToText.listen(
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.search,
        localeId: targetLocale,
      ),
      onResult: (result) {
        final spoken = result.recognizedWords.trim();
        if (!mounted) return;
        _searchController.value = TextEditingValue(
          text: spoken,
          selection: TextSelection.collapsed(offset: spoken.length),
        );
        setState(() {
          _searchQuery = spoken;
          if (result.finalResult) _isListening = false;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = ref.watch(localeProvider).languageCode;
    final catalog =
        ref.watch(aartiCatalogProvider).valueOrNull ?? const <AartiItem>[];
    final allDeities = ref.watch(allBhaktiDeitiesProvider);
    final savedIshta = ref.watch(ishtaDevtaProvider);
    final savedPrayerIds = ref.watch(aartiFavoritesProvider);
    final preferredState = ref.watch(effectiveUserStateProvider);
    final stateInfo = findIndianState(preferredState);

    final cleanQuery = _searchQuery.trim();
    final isSearching = cleanQuery.isNotEmpty;

    final searchResults = isSearching
        ? searchIshtaDeities(
            deities: allDeities,
            query: cleanQuery,
            catalog: catalog,
            preferredState: preferredState,
            savedIshtaKey: savedIshta,
          )
        : const <BhaktiDeity>[];

    final sections = isSearching
        ? null
        : buildIshtaBrowseSections(
            deities: allDeities,
            catalog: catalog,
            preferredState: preferredState,
            savedIshtaKey: savedIshta,
            prioritizeSavedIshta: savedIshta != null,
            activeCategory: _activeCategory,
            browseStateFilter: _browseStateFilter,
          );

    return Scaffold(
      backgroundColor: MandirTheme.backgroundCream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (widget.changing)
                    IconButton(
                      key: const Key('ishta-back'),
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: MandirTheme.textDark,
                      onPressed: () => Navigator.of(context).pop(),
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: _buildStatePill(
                      context,
                      lang,
                      l10n,
                      preferredState,
                      stateInfo,
                    ),
                  ),
                  if (!widget.changing)
                    TextButton(
                      key: const Key('ishta-skip'),
                      onPressed: () => _skip(context),
                      child: Text(
                        _t(lang, en: 'Skip', hi: 'छोड़ें', mr: 'वगळा'),
                        style: AppFonts.mukta(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: MandirTheme.textMuted,
                        ),
                      ),
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
              Text(
                widget.changing
                    ? _t(
                        lang,
                        en: 'Change your Ishta Devta',
                        hi: 'अपने इष्ट देव बदलें',
                        mr: 'तुमचे इष्ट दैवत बदला',
                      )
                    : _t(
                        lang,
                        en: 'Who is your Ishta Devta?',
                        hi: 'आपके इष्ट देव कौन हैं?',
                        mr: 'तुमचे इष्ट दैवत कोण?',
                      ),
                textAlign: TextAlign.center,
                style: AppFonts.mukta(
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: MandirTheme.secondaryMaroon,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.changing
                    ? _t(
                        lang,
                        en: 'Their prayer will be added to your Daily list',
                        hi: 'उनकी आरती मेरी नित्य आरती में जुड़ जाएगी',
                        mr: 'त्यांची आरती माझी नित्य आरतीमध्ये जोडली जाईल',
                      )
                    : _t(
                        lang,
                        en: 'Return to your prayer in one tap on Home',
                        hi: 'होम स्क्रीन से एक टैप में अपनी प्रार्थना खोलें',
                        mr: 'होम स्क्रीनवरून एका टॅपमध्ये प्रार्थना सुरू करा',
                      ),
                textAlign: TextAlign.center,
                style: AppFonts.mukta(
                  fontSize: 14,
                  color: MandirTheme.textMuted,
                ),
              ),
              const SizedBox(height: 10),

              // ── Search + Voice Bar ─────────────────────────────────────
              Container(
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: MandirTheme.cardBorder, width: 1.2),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0A000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search_rounded,
                      color: MandirTheme.secondaryMaroon,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('ishta-search-input'),
                        controller: _searchController,
                        style: AppFonts.mukta(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: MandirTheme.textDark,
                        ),
                        decoration: InputDecoration(
                          hintText: _t(
                            lang,
                            en: 'Search deity, village or shrine...',
                            hi: 'देवता, गाँव या मंदिर खोजें...',
                            mr: 'दैवत, गाव किंवा मंदिर शोधा...',
                          ),
                          hintStyle: AppFonts.mukta(
                            fontSize: 14.5,
                            color: MandirTheme.textMuted,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),
                    ),
                    if (_searchQuery.isNotEmpty)
                      IconButton(
                        key: const Key('ishta-search-clear'),
                        tooltip: l10n?.clearSearch ?? 'Clear',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        icon: const Icon(
                          Icons.clear_rounded,
                          color: MandirTheme.textMuted,
                          size: 20,
                        ),
                      ),
                    IconButton(
                      key: const Key('ishta-voice-search'),
                      tooltip:
                          l10n?.speakDeityHint ??
                          _t(
                            lang,
                            en: 'Speak deity, village or shrine name',
                            hi: 'देवता, गाँव या तीर्थ का नाम बोलें',
                            mr: 'दैवत, गाव किंवा तीर्थक्षेत्राचे नाव बोला',
                          ),
                      onPressed: () => _toggleVoiceSearch(lang, l10n),
                      icon: Icon(
                        _isListening
                            ? Icons.mic_rounded
                            : Icons.mic_none_rounded,
                        color: _isListening
                            ? MandirTheme.primarySaffron
                            : MandirTheme.secondaryMaroon,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Category & All-States Explorer Chips (Browse mode) ─────
              if (!isSearching) ...[
                const SizedBox(height: 10),
                _buildCategoryFilterBar(context, lang, l10n),
              ],
              const SizedBox(height: 8),

              // ── Main Content: Search Results or State-First Sections ───
              Expanded(
                child: allDeities.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: MandirTheme.primarySaffron,
                        ),
                      )
                    : isSearching
                    ? (searchResults.isEmpty
                          ? _buildSearchEmptyState(context, lang, cleanQuery)
                          : _buildGridForList(
                              searchResults,
                              catalog: catalog,
                              lang: lang,
                              savedPrayerIds: savedPrayerIds,
                              savedIshtaKey: widget.changing
                                  ? savedIshta
                                  : null,
                              showDisambiguation: true,
                            ))
                    : _buildBrowseSectionsView(
                        context,
                        lang: lang,
                        l10n: l10n,
                        sections: sections!,
                        catalog: catalog,
                        savedPrayerIds: savedPrayerIds,
                        stateInfo: stateInfo,
                        savedIshtaKey: widget.changing ? savedIshta : null,
                      ),
              ),

              // ── "Can't find your deity?" Banner ───────────────────────
              Container(
                margin: const EdgeInsets.only(bottom: 8, top: 4),
                child: InkWell(
                  onTap: () => _showRequestDeitySheet(
                    context,
                    lang,
                    initialText: cleanQuery,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: MandirTheme.primarySaffron.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: MandirTheme.primarySaffron.withValues(
                          alpha: 0.4,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.volunteer_activism_rounded,
                          size: 18,
                          color: MandirTheme.secondaryMaroon,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _t(
                              lang,
                              en: 'Can’t find your Deity? Tell us here 🙏',
                              hi: 'अपना देवता नहीं मिला? यहाँ बताएं 🙏',
                              mr: 'आपले दैवत सापडले नाही का? येथे सांगा 🙏',
                            ),
                            style: AppFonts.mukta(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: MandirTheme.secondaryMaroon,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const AppBannerAd(adUnitId: AdUnits.ishtaDevtaBanner),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatePill(
    BuildContext context,
    String lang,
    AppLocalizations? l10n,
    String? preferredState,
    IndianStateInfo? stateInfo,
  ) {
    final label = stateInfo != null
        ? '${stateInfo.label(lang)} · ${l10n?.changeStateAction ?? _t(lang, en: 'Change', hi: 'बदलें', mr: 'बदला')}'
        : (l10n?.chooseStateAction ??
              _t(
                lang,
                en: 'Choose your state',
                hi: 'अपना राज्य चुनें',
                mr: 'तुमचे राज्य निवडा',
              ));

    return Center(
      child: InkWell(
        key: const Key('ishta-state-picker'),
        onTap: () => _showStateSelectorSheet(
          context,
          lang,
          currentCode: preferredState,
          isBrowseFilter: false,
        ),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: stateInfo != null
                  ? MandirTheme.primarySaffron.withValues(alpha: 0.65)
                  : MandirTheme.cardBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 16,
                color: stateInfo != null
                    ? MandirTheme.primarySaffron
                    : MandirTheme.secondaryMaroon,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.mukta(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: MandirTheme.secondaryMaroon,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryFilterBar(
    BuildContext context,
    String lang,
    AppLocalizations? l10n,
  ) {
    final browseState = findIndianState(_browseStateFilter);
    final isAllActive = _activeCategory == null && _browseStateFilter == null;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: [
          _FilterChipPill(
            chipKey: const Key('ishta-cat-all'),
            label:
                l10n?.allCategoriesFilter ??
                _t(lang, en: 'All', hi: 'सभी', mr: 'सर्व'),
            selected: isAllActive,
            onTap: () => setState(() {
              _activeCategory = null;
              _browseStateFilter = null;
            }),
          ),
          const SizedBox(width: 8),
          _FilterChipPill(
            chipKey: const Key('ishta-browse-state-chip'),
            label: browseState != null
                ? browseState.label(lang)
                : (l10n?.allStatesFilter ??
                      _t(
                        lang,
                        en: 'All States',
                        hi: 'सभी राज्य',
                        mr: 'सर्व राज्ये',
                      )),
            selected: browseState != null,
            onTap: () => _showStateSelectorSheet(
              context,
              lang,
              currentCode: _browseStateFilter,
              isBrowseFilter: true,
            ),
          ),
          for (final cat in BhaktiDeityCategory.values) ...[
            const SizedBox(width: 8),
            _FilterChipPill(
              chipKey: Key('ishta-cat-${cat.wireKey}'),
              label: cat.label(lang),
              selected: _activeCategory == cat,
              onTap: () => setState(() {
                _activeCategory = _activeCategory == cat ? null : cat;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBrowseSectionsView(
    BuildContext context, {
    required String lang,
    required AppLocalizations? l10n,
    required IshtaBrowseSections sections,
    required List<AartiItem> catalog,
    required List<String> savedPrayerIds,
    required IndianStateInfo? stateInfo,
    required String? savedIshtaKey,
  }) {
    if (sections.isEmpty) {
      return Center(
        child: TextButton(
          onPressed: () => setState(() {
            _activeCategory = null;
            _browseStateFilter = null;
          }),
          child: Text(
            _t(
              lang,
              en: 'No deities in this filter — show all',
              hi: 'इस श्रेणी में कोई देवता नहीं — सभी देखें',
              mr: 'या विभागात दैवत आढळले नाही — सर्व पहा',
            ),
            style: AppFonts.mukta(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: MandirTheme.secondaryMaroon,
            ),
          ),
        ),
      );
    }

    const gridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: 175,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: 158,
    );

    Widget buildGridSliver(List<BhaktiDeity> list, {bool forceShrine = false}) {
      return SliverGrid(
        gridDelegate: gridDelegate,
        delegate: SliverChildBuilderDelegate((context, index) {
          final deity = list[index];
          final resolution = resolveDefaultPrayerFor(
            deity,
            catalog,
            preferredLanguage: lang,
            savedPrayerIds: savedPrayerIds,
          );
          return _DeityTile(
            deity: deity,
            lang: lang,
            resolution: resolution,
            showShrine: forceShrine || deity.shrineEn.isNotEmpty,
            selected: deity.key == savedIshtaKey,
            onTap: () => _select(context, resolution),
          );
        }, childCount: list.length),
      );
    }

    final popularHeading = stateInfo != null
        ? (l10n?.popularInStateHeading(stateInfo.label(lang)) ??
              _t(
                lang,
                en: 'Popular in ${stateInfo.label(lang)}',
                hi: '${stateInfo.label(lang)} में लोकप्रिय',
                mr: '${stateInfo.label(lang)} मधील लोकप्रिय',
              ))
        : '';

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        if (sections.savedIshta != null) ...[
          _SectionHeadingSliver(
            headingKey: const Key('ishta-section-saved'),
            title: _t(
              lang,
              en: 'Your Saved Ishta',
              hi: 'आपके चुने हुए इष्ट देव',
              mr: 'तुमचे निवडलेले इष्ट दैवत',
            ),
          ),
          buildGridSliver([sections.savedIshta!]),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
        ],
        if (sections.popularInState.isNotEmpty) ...[
          _SectionHeadingSliver(
            headingKey: const Key('ishta-section-state'),
            title: popularHeading,
          ),
          buildGridSliver(sections.popularInState),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
        ],
        if (sections.commonAcrossIndia.isNotEmpty) ...[
          _SectionHeadingSliver(
            headingKey: const Key('ishta-section-common'),
            title:
                l10n?.commonAcrossIndiaHeading ??
                _t(
                  lang,
                  en: 'Common across India',
                  hi: 'पूरे भारत में पूजनीय',
                  mr: 'संपूर्ण भारतात पूजनीय',
                ),
          ),
          buildGridSliver(sections.commonAcrossIndia),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
        ],
        if (sections.nearbyStates.isNotEmpty) ...[
          _SectionHeadingSliver(
            headingKey: const Key('ishta-section-nearby'),
            title:
                l10n?.nearbyStatesHeading ??
                _t(
                  lang,
                  en: 'From nearby states',
                  hi: 'आस-पास के राज्यों से',
                  mr: 'जवळच्या राज्यांमधील दैवते',
                ),
          ),
          buildGridSliver(sections.nearbyStates),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),
        ],
        if (sections.browseAll.isNotEmpty) ...[
          _SectionHeadingSliver(
            headingKey: const Key('ishta-section-all'),
            title:
                l10n?.browseAllDeitiesHeading ??
                _t(
                  lang,
                  en: 'All states, saints & local deities',
                  hi: 'सभी राज्य, संत और ग्राम देवता',
                  mr: 'सर्व राज्ये, संत व ग्रामदैवते',
                ),
          ),
          buildGridSliver(sections.browseAll),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }

  Widget _buildGridForList(
    List<BhaktiDeity> deities, {
    required List<AartiItem> catalog,
    required String lang,
    required List<String> savedPrayerIds,
    required String? savedIshtaKey,
    bool showDisambiguation = false,
  }) {
    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 175,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 158,
      ),
      itemCount: deities.length,
      itemBuilder: (context, i) {
        final deity = deities[i];
        final resolution = resolveDefaultPrayerFor(
          deity,
          catalog,
          preferredLanguage: lang,
          savedPrayerIds: savedPrayerIds,
        );
        return _DeityTile(
          deity: deity,
          lang: lang,
          resolution: resolution,
          showShrine: showDisambiguation || deity.shrineEn.isNotEmpty,
          selected: deity.key == savedIshtaKey,
          onTap: () => _select(context, resolution),
        );
      },
    );
  }

  Widget _buildSearchEmptyState(
    BuildContext context,
    String lang,
    String query,
  ) {
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: MandirTheme.primarySaffron.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.temple_hindu_rounded,
                  size: 42,
                  color: MandirTheme.secondaryMaroon,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _t(
                  lang,
                  en: 'No deity found for "$query"',
                  hi: '"$query" के लिए कोई देवता नहीं मिला',
                  mr: '"$query" साठी कोणतेही दैवत आढळले नाही',
                ),
                textAlign: TextAlign.center,
                style: AppFonts.mukta(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: MandirTheme.secondaryMaroon,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _t(
                  lang,
                  en: 'We will add this deity & aarti within 24 hours!',
                  hi: 'हम २४ घंटे में यह देवता और आरती ऐप में जोड़ देंगे!',
                  mr: 'आम्ही २४ तासांत हे दैवत आणि आरती ॲपमध्ये जोडू!',
                ),
                textAlign: TextAlign.center,
                style: AppFonts.mukta(
                  fontSize: 14,
                  color: MandirTheme.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () =>
                    _showRequestDeitySheet(context, lang, initialText: query),
                style: ElevatedButton.styleFrom(
                  backgroundColor: MandirTheme.secondaryMaroon,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 2,
                ),
                icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                label: Text(
                  _t(
                    lang,
                    en: 'Request "$query" 🙏',
                    hi: '"$query" जोड़ने का अनुरोध करें 🙏',
                    mr: '"$query" जोडण्याची विनंती करा 🙏',
                  ),
                  style: AppFonts.mukta(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeadingSliver extends StatelessWidget {
  const _SectionHeadingSliver({required this.title, this.headingKey});

  final String title;
  final Key? headingKey;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
        child: Text(
          title,
          key: headingKey,
          style: AppFonts.mukta(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: MandirTheme.secondaryMaroon,
          ),
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: chipKey,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: selected ? MandirTheme.secondaryMaroon : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? MandirTheme.secondaryMaroon
                : MandirTheme.cardBorder,
          ),
        ),
        child: Text(
          label,
          style: AppFonts.mukta(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : MandirTheme.textDark,
          ),
        ),
      ),
    );
  }
}

class _DeityTile extends StatelessWidget {
  const _DeityTile({
    required this.deity,
    required this.lang,
    required this.resolution,
    required this.onTap,
    this.showShrine = false,
    this.selected = false,
  });

  final BhaktiDeity deity;
  final String lang;
  final DefaultPrayerResolution resolution;
  final bool showShrine;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    final shrine = deity.localizedShrine(lang);
    final prayer = resolution.resolvedPrayer;
    final subLabel = (showShrine && shrine.isNotEmpty)
        ? shrine
        : (prayer == null
              ? (resolution.needsLanguageChoice
                    ? '${resolution.availableChoices.first.languageLabelOrUnspecified(lang)} • ${resolution.availableChoices.first.primaryTypeLabel(lang)}'
                    : (AppLocalizations.of(context)?.prayerComingSoonBadge ??
                          (lang == 'hi'
                              ? 'आरती शीघ्र उपलब्ध'
                              : (lang == 'mr'
                                    ? 'आरती लवकरच उपलब्ध'
                                    : 'Prayer coming soon'))))
              : null);

    return Material(
      key: Key('ishta-${deity.key}'),
      color: selected
          ? MandirTheme.primarySaffron.withValues(alpha: 0.12)
          : MandirTheme.cardBackground,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected
            ? const BorderSide(color: MandirTheme.primarySaffron, width: 2)
            : const BorderSide(color: MandirTheme.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: MandirTheme.imageSurface,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(4),
                  child: ClipOval(
                    child: DeityPortraitImage(
                      imageAsset: deity.imageAsset,
                      imageUrl: deity.imageUrl,
                      fit: BoxFit.cover,
                      cacheWidth: 220,
                      errorBuilder: (_, _, _) => const Center(
                        child: Text('🙏', style: TextStyle(fontSize: 34)),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                deity.localizedName(lang),
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.mukta(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: MandirTheme.cardTitle,
                  height: 1.15,
                ),
              ),
              if (subLabel != null) ...[
                const SizedBox(height: 2),
                Text(
                  subLabel,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.mukta(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: prayer == null && !(showShrine && shrine.isNotEmpty)
                        ? MandirTheme.textMuted
                        : MandirTheme.secondaryMaroon,
                    height: 1.1,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
