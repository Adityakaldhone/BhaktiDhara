import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nitya_aarti/core/theme/app_fonts.dart';

import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/bhakti_deity.dart';
import '../../domain/entities/remote_devotional_catalog.dart';
import '../../domain/logic/deity_affinity_ranker.dart';
import '../../services/ad_units.dart';
import '../../services/backend_service.dart';
import '../providers/aarti_providers.dart';
import '../providers/bhakti_darshan_providers.dart';
import '../providers/deity_affinity_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/review_provider.dart';
import '../widgets/app_banner_ad.dart';
import '../widgets/bhakti/deity_cutout_image.dart';
import '../widgets/devotional_review_dialog.dart';
import '../widgets/request_deity_section.dart';
import 'deferred_screens.dart';
import 'request_deity_aarti_screen.dart';

/// Configuration metadata for deity header presentation.
class _DeityHeaderInfo {
  final String title;
  final String subtitle;
  final String shloka;
  final String imagePath;
  final String imageUrl;

  const _DeityHeaderInfo({
    required this.title,
    required this.subtitle,
    required this.shloka,
    required this.imagePath,
    this.imageUrl = '',
  });
}

/// Mediator Screen — Displays aarti collection for a selected deity
/// matching the sacred temple design from reference image.
class DeityAartiListScreen extends ConsumerStatefulWidget {
  final String deity;
  final AartiItem? initialItem;

  const DeityAartiListScreen({
    super.key,
    required this.deity,
    this.initialItem,
  });

  @override
  ConsumerState<DeityAartiListScreen> createState() =>
      _DeityAartiListScreenState();
}

class _DeityAartiListScreenState extends ConsumerState<DeityAartiListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Stopwatch _visit = Stopwatch()..start();
  late final DeityAffinityNotifier _affinity;

  @override
  void initState() {
    super.initState();
    _affinity = ref.read(deityAffinityProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref
            .read(recentDeitiesProvider.notifier)
            .recordDeityOpened(widget.deity);
      }
    });
  }

  @override
  void dispose() {
    if (_visit.elapsed >= DeityAffinityRanker.minCountedDwell) {
      _affinity.recordOpen(widget.deity);
    }
    _searchController.dispose();
    super.dispose();
  }

  _DeityHeaderInfo _getHeaderInfo(
    String deity,
    String localeCode,
    List<BhaktiDeity> deities,
  ) {
    switch (deity) {
      case 'Lord Shiva':
        return const _DeityHeaderInfo(
          title: 'भगवान शिव',
          subtitle: 'आरती संग्रह',
          shloka: '''कर्पूरगौरं करुणावतारं
संसारसारं भुजगेन्द्रहारम् ।
सदावसन्तं हृदयारविन्दे
भवं भवानीसहितं नमामि ॥''',
          imagePath: 'assets/bhakti/shiva.webp',
        );
      case 'Lord Hanuman':
        return const _DeityHeaderInfo(
          title: 'श्री हनुमान',
          subtitle: 'आरती संग्रह',
          shloka: '''मनोजवं मारुततुल्यवेगं
जितेन्द्रियं बुद्धिमतां वरिष्ठम् ।
वातात्मजं वानरयूथमुख्यं
श्रीरामदूतं शरणं प्रपद्ये ॥''',
          imagePath: 'assets/bhakti/hanuman.webp',
        );
      case 'Goddess Durga':
        return const _DeityHeaderInfo(
          title: 'माँ दुर्गा',
          subtitle: 'आरती संग्रह',
          shloka: '''सर्वमङ्गलमाङ्गल्ये
शिवे सर्वार्थसाधिके ।
शरण्ये त्र्यम्बके गौरि
नारायणि नमोऽस्तु ते ॥''',
          imagePath: 'assets/bhakti/durga.webp',
        );
      case 'Goddess Lakshmi':
        return const _DeityHeaderInfo(
          title: 'माँ लक्ष्मी',
          subtitle: 'आरती संग्रह',
          shloka: '''नमस्तेऽस्तु महामाये
श्रीपीठे सुरपूजिते ।
शङ्खचक्रगदाहस्ते
महालक्ष्मि नमोऽस्तु ते ॥''',
          imagePath: 'assets/bhakti/laxmi.webp',
        );
      case 'Goddess Santoshi Mata':
        return const _DeityHeaderInfo(
          title: 'संतोषी माता',
          subtitle: 'आरती संग्रह',
          shloka:
              'जय देवी श्री देवी संतोषी माते । वंदन भावें माझें तव पदकमलातें ॥',
          imagePath: 'assets/decorations/santoshi_mata.webp',
        );
      case 'Lord Vitthal':
        return const _DeityHeaderInfo(
          title: 'श्री विठ्ठल',
          subtitle: 'आरती संग्रह',
          shloka:
              'युगे अठ्ठावीस विटेवरी उभा । वामांगी रखुमाई दिसे दिव्य शोभा ॥',
          imagePath: 'assets/bhakti/vitthal.webp',
        );
      case 'Lord Krishna':
        return const _DeityHeaderInfo(
          title: 'श्री कृष्ण',
          subtitle: 'आरती संग्रह',
          shloka: '''वसुदेवसुतं देवं
कंसचाणूरमर्दनम् ।
देवकीपरमानन्दं
कृष्णं वन्दे जगद्गुरुम् ॥''',
          imagePath: 'assets/bhakti/krishna.webp',
        );
      case 'Lord Rama':
        return const _DeityHeaderInfo(
          title: 'श्री राम',
          subtitle: 'आरती संग्रह',
          shloka: 'श्रीरामचन्द्र कृपालु भजु मन हरण भवभय दारुणम् ।',
          imagePath: 'assets/bhakti/rama.webp',
        );
      case 'Lord Datta':
        return const _DeityHeaderInfo(
          title: 'श्री दत्त',
          subtitle: 'आरती संग्रह',
          shloka: 'दिगंबर दिगंबर श्रीपाद वल्लभ दिगंबर ॥',
          imagePath: 'assets/bhakti/dutt.webp',
        );
      case 'Sai Baba':
        return const _DeityHeaderInfo(
          title: 'साई बाबा',
          subtitle: 'आरती संग्रह',
          shloka: 'श्रद्धा सबुरी धरा मनमाहीं । साईनाथ चरणीं सुख पाहीं ॥',
          imagePath: 'assets/bhakti/saibaba.webp',
        );
      case 'Lord Satyanarayan':
        return const _DeityHeaderInfo(
          title: 'सत्यनारायण',
          subtitle: 'आरती संग्रह',
          shloka: 'जय जय दीनदयाळ सत्यनारायण देवा ।',
          imagePath: 'assets/bhakti/vishnu.webp',
        );
      case 'Gajanan Maharaj':
        return const _DeityHeaderInfo(
          title: 'गजानन महाराज',
          subtitle: 'आरती संग्रह',
          shloka: 'गण गण गणात बोते गजानन महाराज ॥',
          imagePath: 'assets/bhakti/gajanan_maharaj.webp',
        );
      case 'Lord Shani':
        return const _DeityHeaderInfo(
          title: 'शनि देव',
          subtitle: 'आरती संग्रह',
          shloka: 'नीलांजन समाभासं रविपुत्रं यमाग्रजम् ।',
          imagePath: 'assets/bhakti/shanidev.webp',
        );
      case 'Lord Vishnu':
        return const _DeityHeaderInfo(
          title: 'श्री विष्णु',
          subtitle: 'आरती संग्रह',
          shloka: 'शान्ताकारं भुजगशयनं पद्मनाभं सुरेशम् ।',
          imagePath: 'assets/bhakti/vishnu.webp',
        );
      case 'Lord Khandoba':
        return const _DeityHeaderInfo(
          title: 'श्री खंडोबा',
          subtitle: 'आरती संग्रह',
          shloka: 'येळकोट येळकोट जय मल्हारी । खंडेराया तव भंडारी ॥',
          imagePath: 'assets/bhakti/khandoba.webp',
        );
      case 'Lord Venkatesh':
        return const _DeityHeaderInfo(
          title: 'श्री व्यंकटेश',
          subtitle: 'आरती संग्रह',
          shloka: 'शेषाचल अवतार तारक तू देवा । व्यंकटेशा श्रीनिवासा ॥',
          imagePath: 'assets/bhakti/Venkateswara.webp',
        );
      case 'Goddess Tulsi':
        return const _DeityHeaderInfo(
          title: 'तुळस',
          subtitle: 'आरती संग्रह',
          shloka:
              'जय देवी जय देवी जय तुळसी । निजपत्राहुनि लघुतर त्रिभुवन हे तुळसी ॥',
          imagePath: 'assets/bhakti/tulasi.webp',
        );
      case 'Goddess Renuka Mata':
        return const _DeityHeaderInfo(
          title: 'श्री रेणुका माता',
          subtitle: 'आरती संग्रह',
          shloka:
              'जय देवी जय देवी जय जय रेणुके । तुझे तुळणे हरिहर ब्रह्मादिक ना तुके ॥',
          imagePath: 'assets/bhakti/renuka.webp',
        );
      case 'Goddess Tuljabhavani':
        final portrait = deities.firstWhere(
          (d) => d.key == deity,
          orElse: () => const BhaktiDeity(
            key: 'Goddess Tuljabhavani',
            nameEn: 'Tuljabhavani',
            nameHi: 'माँ तुलजा भवानी',
            nameMr: 'आई तुळजाभवानी',
            imageAsset: 'assets/bhakti/durga.webp',
          ),
        );
        return _DeityHeaderInfo(
          title: 'आई तुळजाभवानी',
          subtitle: 'आरती संग्रह',
          shloka:
              'दुर्गे दुर्घट भारी तुजविण संसारी । अनाथनाथे अंबे करुणा विस्तारी ॥',
          imagePath: 'assets/bhakti/durga.webp',
          imageUrl: portrait.imageUrl,
        );
      case 'Radha':
        return const _DeityHeaderInfo(
          title: 'श्री राधा रानी',
          subtitle: 'आरती संग्रह',
          shloka: '''तप्तकाञ्चनगौराङ्गि राधे वृन्दावनेश्वरि ।
वृषभानुसुते देवि प्रणमामि हरिप्रिये ॥''',
          imagePath: 'assets/bhakti/radha.webp',
        );
      case 'Banke Bihari':
        return const _DeityHeaderInfo(
          title: 'श्री बांके बिहारी',
          subtitle: 'आरती संग्रह',
          shloka: '''श्री बांके बिहारी तेरी आरती गाऊं ।
हे गिरिधर तेरी आरती गाऊं ॥''',
          imagePath: 'assets/bhakti/krishna.webp',
        );
      case 'Lord Jyotiba':
        return const _DeityHeaderInfo(
          title: 'श्री जोतिबा (केदारलिंग)',
          subtitle: 'आरती संग्रह',
          shloka:
              'चांगभलं चांगभलं जोतिबाच्या नावानं चांगभलं । रत्नागिरी शिखरीं सुंदर मंदिर शोभलं ॥',
          imagePath: 'assets/bhakti/siddhanth.webp',
        );
      case 'Lord Siddhanath':
        return const _DeityHeaderInfo(
          title: 'श्री सिद्धनाथ',
          subtitle: 'आरती संग्रह',
          shloka: 'जय देव जय देव जय भैरवनाथा । आरती ओवाळूं तुज कृपावंता ॥',
          imagePath: 'assets/bhakti/siddhanth.webp',
        );
      case 'Lord Bhairavnath':
        return const _DeityHeaderInfo(
          title: 'श्री भैरवनाथ',
          subtitle: 'आरती संग्रह',
          shloka:
              'जय देव जय देव जय भैरवनाथा । सुंदर पदयुग तूझें वंदिन निजमाथां ॥',
          imagePath: 'assets/bhakti/bhairavnath.webp',
        );
      case 'Chandra Dev':
        return const _DeityHeaderInfo(
          title: 'श्री चंद्र देव',
          subtitle: 'आरती संग्रह',
          shloka: '''दधिशङ्खतुषाराभं
क्षीरोदार्णवसम्भवम् ।
नमामि शशिनं सोमं
शम्भोर्मुकुटभूषणम् ॥''',
          imagePath: 'assets/bhakti/chandra.webp',
        );
      case 'Surya Dev':
        return const _DeityHeaderInfo(
          title: 'श्री सूर्य देव',
          subtitle: 'आरती संग्रह',
          shloka: '''जपाकुसुमसङ्काशं
काश्यपेयं महाद्युतिम् ।
तमोऽरिं सर्वपापघ्नं
प्रणतोऽस्मि दिवाकरम् ॥''',
          imagePath: 'assets/bhakti/surya.webp',
        );
      case 'Goddess Narmada':
        return const _DeityHeaderInfo(
          title: 'श्री नर्मदा माता',
          subtitle: 'आरती संग्रह',
          shloka: 'त्वदीय पादपङ्कजं नमामि देवि नर्मदे ॥ नर्मदे हर ॥',
          imagePath: 'assets/bhakti/narmada.webp',
        );
      case 'Goddess Ganga':
        return const _DeityHeaderInfo(
          title: 'श्री गंगा माता',
          subtitle: 'आरती संग्रह',
          shloka:
              'नमामि गङ्गे तव पादपङ्कजं सुरासुरैर्वन्दितदिव्यरूपम् ॥ हर हर गंगे ॥',
          imagePath: 'assets/bhakti/ganga.webp',
        );
      case 'Goddess Gayatri':
        return const _DeityHeaderInfo(
          title: 'श्री गायत्री माता',
          subtitle: 'मंत्र संग्रह',
          shloka:
              'ॐ भूर्भुवः स्वः तत्सवितुर्वरेण्यं भर्गो देवस्य धीमहि धियो यो नः प्रचोदयात् ॥',
          imagePath: 'assets/decorations/gayatri.webp',
        );
      case 'Sant Balumama':
        return const _DeityHeaderInfo(
          title: 'संत बाळूमामा',
          subtitle: 'आरती संग्रह',
          shloka: 'बाळूमामाच्या नावानं चांगभलं ॥',
          imagePath: 'assets/bhakti/balumama.webp',
        );
      case 'Gondavalekar Maharaj':
        return const _DeityHeaderInfo(
          title: 'श्री ब्रह्मचैतन्य गोंदवलेकर महाराज',
          subtitle: 'आरती संग्रह',
          shloka: 'श्रीराम जय राम जय जय राम ॥',
          imagePath: 'assets/bhakti/gondavalekar_maharaj.webp',
        );
      case 'Navnath':
        return const _DeityHeaderInfo(
          title: 'श्री नवनाथ',
          subtitle: 'आरती संग्रह',
          shloka: 'अलख निरंजन ॥ जयदेव जयदेव जय श्रीनवनाथा ॥',
          imagePath: 'assets/bhakti/navnath.webp',
        );
      case 'Swami Samarth':
        return const _DeityHeaderInfo(
          title: 'श्री स्वामी समर्थ महाराज',
          subtitle: 'आरती संग्रह',
          shloka: 'भिऊ नकोस, मी तुझ्या पाठीशी आहे ॥ श्री स्वामी समर्थ ॥',
          imagePath: 'assets/bhakti/swami_samartha.webp',
        );
      case 'Sant':
        return const _DeityHeaderInfo(
          title: 'संत परंपरा',
          subtitle: 'आरती संग्रह',
          shloka: 'ज्ञानदेव तुकाराम एकनाथ रामदास ॥',
          imagePath: 'assets/bhakti/dnyaneshwar.webp',
        );
      case 'Lord Ganesha':
        return const _DeityHeaderInfo(
          title: 'श्री गणेश',
          subtitle: 'आरती संग्रह',
          shloka:
              'वक्रतुण्ड महाकाय सूर्यकोटि समप्रभ । निर्विघ्नं कुरु मे देव सर्वकार्येषु सर्वदा ॥',
          imagePath: 'assets/bhakti/ganesh.webp',
        );
      case 'Mahakal':
        return const _DeityHeaderInfo(
          title: 'श्री महाकाल',
          subtitle: 'आरती संग्रह',
          shloka: '''अवन्तिकायां विहितावतारं
मुक्तिप्रदानाय च सज्जनानाम् ।
अकालमृत्योः परिरक्षणार्थं
वन्दे महाकालमहासुरेशम् ॥''',
          imagePath: 'assets/bhakti/shiva.webp',
        );
      case 'Khatu Shyam':
        return const _DeityHeaderInfo(
          title: 'श्री खाटू श्याम',
          subtitle: 'आरती संग्रह',
          shloka: '''हारे का सहारा, बाबा श्याम हमारा ।
तीन बाण धारी, कलयुग अवतारी ॥''',
          imagePath: 'assets/bhakti/khatu_shyam.webp',
        );
      default:
        final bhaktiDeity = deities.where((d) => d.matches(deity)).firstOrNull;
        final portrait = resolveDeityPortrait(deity, deities: deities);
        return _DeityHeaderInfo(
          title: bhaktiDeity?.localizedName(localeCode) ?? deity,
          subtitle: 'आरती संग्रह',
          shloka: 'ॐ',
          imagePath: portrait.asset,
          imageUrl: portrait.url,
        );
    }
  }

  void _openAltar(AartiItem item) {
    // Track aarti view for review eligibility
    ref.read(reviewServiceProvider).trackAartiCompleted();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DeferredScreens.altar(item)),
    );
  }

  Future<void> _handleBack(BuildContext context) async {
    final reviewService = ref.read(reviewServiceProvider);
    if (reviewService.isEligibleForAartiExitPrompt()) {
      reviewService.markPromptShownThisSession();
      final localeCode = ref.read(localeProvider).languageCode;
      await showDevotionalReviewDialog(
        context,
        reviewService: reviewService,
        localeCode: localeCode,
      );
    }
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(aartiCatalogProvider);
    final localeCode = ref.watch(localeProvider).languageCode;
    final deities = ref.watch(allBhaktiDeitiesProvider);
    final headerInfo = _getHeaderInfo(widget.deity, localeCode, deities);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBack(context);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF9F4E8),
        bottomNavigationBar: const AppBannerAd(
          adUnitId: AdUnits.contentBanner,
          adaptive: true,
        ),
        body: Stack(
          children: [
            // ── 1. Sacred Temple Background ────────────────────────────────
            Positioned.fill(
              child: Image.asset(
                'assets/aarti_screen/bg.webp',
                fit: BoxFit.cover,
                cacheWidth: 720,
              ),
            ),

            // ── 2. Scrollable Body Content ─────────────────────────────────
            SafeArea(
              bottom: false,
              child: catalogAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: Color(0xFF8B1D18)),
                ),
                error: (err, stack) => Center(
                  child: Text(
                    'त्रुटी आढळली',
                    style: AppFonts.mukta(
                      fontSize: 16,
                      color: const Color(0xFF8B1D18),
                    ),
                  ),
                ),
                data: (allAartis) {
                  final bhaktiDeity = deities
                      .where((d) => d.key == widget.deity)
                      .firstOrNull;
                  // Filter items for this deity (honouring canonical key + aliases),
                  // then apply admin sortOrder pins.
                  final deityAartis = applyAartiSortOrder(
                    allAartis
                        .where(
                          (item) =>
                              item.deity == widget.deity ||
                              (bhaktiDeity?.matches(item.deity) ?? false),
                        )
                        .toList(),
                    BackendService.remoteCatalog.aartiSort,
                  );

                  // Apply local search filtering
                  final filteredList = deityAartis.where((item) {
                    if (_searchQuery.trim().isEmpty) return true;
                    return matchAartiSearch(item, _searchQuery);
                  }).toList();

                  final hasVerifiedPreferredAarti = deityAartis.any(
                    (i) =>
                        i.isAarti &&
                        i.language.trim().toLowerCase() ==
                            localeCode.toLowerCase(),
                  );

                  return Column(
                    children: [
                      // Top Navigation Bar (Back Button + Om)
                      _buildTopBar(),

                      // Deity Header (Ganesha + Shree Ganesh + Shloka Card)
                      _buildDeityHeader(headerInfo),

                      const SizedBox(height: 10),

                      // Search Bar
                      _buildSearchBar(),
                      const SizedBox(height: 10),

                      if (bhaktiDeity != null &&
                          deityAartis.isNotEmpty &&
                          !hasVerifiedPreferredAarti)
                        _buildMissingPreferredLanguageNotice(
                          localeCode,
                          bhaktiDeity,
                        ),

                      // Aarti Cards Scrollable List + Footer Request Section
                      Expanded(
                        child: filteredList.isEmpty
                            ? _buildEmptyState(localeCode)
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  110,
                                ),
                                physics: const BouncingScrollPhysics(),
                                itemCount: filteredList.length + 1,
                                itemBuilder: (context, index) {
                                  if (index == filteredList.length) {
                                    return _buildMissingAartiFooterCard(
                                      localeCode,
                                    );
                                  }
                                  return _buildAartiCard(
                                    filteredList[index],
                                    localeCode,
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),

            // ── 3. Fixed Bottom Lotus & Gold Bar Overlay ──────────────────
            // The user specifically requested these two flowers and divider
            // to be displayed fixed above the bottom of the card list.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: SizedBox(
                  height: 85,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.bottomCenter,
                    children: [
                      // Center Decorative Horizontal Bar
                      Positioned(
                        bottom: 8,
                        left: 60,
                        right: 60,
                        child: Image.asset(
                          'assets/decorations/horizontal_bar_trimmed.webp',
                          height: 14,
                          cacheWidth: 512,
                          fit: BoxFit.contain,
                        ),
                      ),

                      // Left Pink Lotus Flower
                      Positioned(
                        left: -2,
                        bottom: -4,
                        child: Image.asset(
                          'assets/aarti_list/left_lotus.webp',
                          height: 82,
                          cacheHeight: 240,
                          fit: BoxFit.contain,
                        ),
                      ),

                      // Right Pink Lotus Flower
                      Positioned(
                        right: -2,
                        bottom: -4,
                        child: Image.asset(
                          'assets/aarti_list/right_lotus.webp',
                          height: 82,
                          cacheHeight: 240,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // TOP BAR (Enlarged Back Button + assets/aarti_screen/om.webp)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: SizedBox(
        height: 75,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Center Om Image (assets/aarti_screen/om.webp)
            Image.asset(
              'assets/aarti_screen/om.webp',
              width: 150,
              height: 60,
              cacheWidth: 360,
              fit: BoxFit.contain,
            ),

            // Left Back Button (enlarged for easy tapping)
            Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                onTap: () => _handleBack(context),
                child: Image.asset(
                  'assets/aarti_screen/back_button.webp',
                  width: 75,
                  height: 75,
                  cacheWidth: 200,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // DEITY HEADER (Sitting Ganesh + Title + Aarti Sangrah + Shloka Card)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildDeityHeader(_DeityHeaderInfo info) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left: Deity Portrait
          Expanded(
            flex: 5,
            child: Center(
              child: DeityPortraitImage(
                imageAsset: info.imagePath,
                imageUrl: info.imageUrl,
                height: 155,
                cacheHeight: 420,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Image.asset(
                  'assets/aarti_screen/om.webp',
                  height: 155,
                  cacheHeight: 320,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),

          const SizedBox(width: 10),

          // Right: Title, Subtitle, and Shloka Box
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Title (e.g. श्री गणेश)
                Text(
                  info.title,
                  style: AppFonts.mukta(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF7A0C08),
                    height: 1.1,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 2),

                // Subtitle (— आरती संग्रह —)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '— ',
                      style: TextStyle(
                        color: Color(0xFF9E7B5A),
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        info.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.mukta(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF8B2B1B),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const Text(
                      ' —',
                      style: TextStyle(
                        color: Color(0xFF9E7B5A),
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Ornate Shloka Box
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBF2).withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.55),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8A5A2B).withValues(alpha: 0.06),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    info.shloka,
                    textAlign: TextAlign.center,
                    style: AppFonts.mukta(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF5A2010),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SEARCH BAR (Uses search_bar_bg.png, shifted search icon, removed filter icon)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildSearchBar() {
    return Container(
      height: 52,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/aarti_list/search_bar_bg.webp'),
          fit: BoxFit.fill,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 54, right: 30),
        child: Row(
          children: [
            // Search Icon shifted to right so it doesn't overlap the left gold flourish
            const Icon(
              Icons.search_rounded,
              color: Color(0xFF8B1D18),
              size: 24,
            ),

            const SizedBox(width: 10),

            // Search Text Field
            Expanded(
              child: TextField(
                controller: _searchController,
                style: AppFonts.mukta(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF5A2010),
                ),
                decoration: InputDecoration(
                  hintText: 'आरती शोधा...',
                  hintStyle: AppFonts.mukta(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF9E7B5A),
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val;
                  });
                },
              ),
            ),

            // Clear Icon (only shown when search query is typed, filter icon removed)
            if (_searchQuery.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                child: const Icon(
                  Icons.clear_rounded,
                  color: Color(0xFF8B1D18),
                  size: 20,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // AARTI CARD (Shifted right and reduced mandala size to avoid corner overlap)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildAartiCard(AartiItem item, String localeCode) {
    final displayTitle = (localeCode == 'hi' && item.titleHi.isNotEmpty)
        ? item.titleHi
        : (localeCode == 'en' && item.title.isNotEmpty)
        ? item.title
        : (item.titleMr.isNotEmpty ? item.titleMr : item.title);

    final displayAbout = (localeCode == 'hi' && item.aboutHi.isNotEmpty)
        ? item.aboutHi
        : (item.aboutMr.isNotEmpty
              ? item.aboutMr
              : item.localizedAbout(localeCode));

    final typeLabel = item.primaryTypeLabel(localeCode);
    final langBadge = item.languageLabelOrUnspecified(localeCode);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/aarti_list/aarti_list_card_bg.webp'),
          fit: BoxFit.fill,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openAltar(item),
          child: Padding(
            // Shifted right to 26px to clear left gold corner flourish
            padding: const EdgeInsets.fromLTRB(26, 10, 16, 10),
            child: Row(
              children: [
                const SizedBox(width: 14),

                // Title, type/language metadata & Subtitle
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayTitle,
                        style: AppFonts.mukta(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF8B1D18),
                          height: 1.15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF8B1D18,
                              ).withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              typeLabel,
                              style: AppFonts.mukta(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF8B1D18),
                                height: 1.15,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF7A5835,
                              ).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              langBadge,
                              style: AppFonts.mukta(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF5A3D1C),
                                height: 1.15,
                              ),
                            ),
                          ),
                          if (!item.hasPlayableMedia)
                            Text(
                              switch (localeCode) {
                                'hi' => 'केवल पाठ',
                                'mr' => 'फक्त वाचन',
                                _ => 'Lyrics only',
                              },
                              style: AppFonts.mukta(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF7A5835),
                                height: 1.15,
                              ),
                            )
                          else if (item.lyrics.isEmpty)
                            Text(
                              switch (localeCode) {
                                'hi' => 'केवल सुनें',
                                'mr' => 'फक्त ऐका',
                                _ => 'Audio/Video',
                              },
                              style: AppFonts.mukta(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF7A5835),
                                height: 1.15,
                              ),
                            ),
                        ],
                      ),
                      if (displayAbout.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          displayAbout,
                          style: AppFonts.mukta(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF7A5835),
                            height: 1.25,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B1D18).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.hasPlayableMedia
                            ? Icons.play_arrow_rounded
                            : Icons.menu_book_rounded,
                        color: const Color(0xFF8B1D18),
                        size: 16,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        switch ((item.lyrics.isNotEmpty, item.hasPlayableMedia)) {
                          (true, false) => switch (localeCode) {
                            'hi' => 'पढ़ें',
                            'mr' => 'वाचा',
                            _ => 'Read',
                          },
                          (false, true) => switch (localeCode) {
                            'hi' => 'सुनें',
                            'mr' => 'ऐका',
                            _ => 'Listen',
                          },
                          _ => switch (localeCode) {
                            'hi' => 'पढ़ें · सुनें',
                            'mr' => 'वाचा · ऐका',
                            _ => 'Read · Listen',
                          },
                        },
                        style: AppFonts.mukta(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF8B1D18),
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMissingPreferredLanguageNotice(
    String localeCode,
    BhaktiDeity deity,
  ) {
    final name = deity.localizedName(localeCode);
    final prefLang = switch (localeCode) {
      'hi' => 'हिंदी',
      'mr' => 'मराठी',
      _ => 'English',
    };
    return Container(
      key: const Key('aarti-list-missing-lang-notice'),
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5DF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD4AF37)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.translate_rounded,
            size: 20,
            color: Color(0xFF7A0C08),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              switch (localeCode) {
                'hi' =>
                  '$name की सत्यापित $prefLang आरती अभी उपलब्ध नहीं है। नीचे उपलब्ध विकल्प भाषा के साथ दिए गए हैं।',
                'mr' =>
                  '$name ची प्रमाणित $prefLang आरती अजून उपलब्ध नाही. खाली उपलब्ध पर्याय भाषेसह दिले आहेत.',
                _ =>
                  'No verified $prefLang aarti for $name yet. Available choices are listed with their languages below.',
              },
              style: AppFonts.mukta(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF5D4037),
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const Key('aarti-list-missing-lang-request'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => RequestDeityAartiScreen(
                  initialText: '$name ($prefLang)',
                  initialKind: DeityRequestKind.aarti,
                  source: 'aarti_list_missing_language',
                ),
              ),
            ),
            child: Text(
              switch (localeCode) {
                'hi' => 'अनुरोध करें',
                'mr' => 'विनंती करा',
                _ => 'Request',
              },
              style: AppFonts.mukta(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF7A0C08),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMissingAartiFooterCard(String localeCode) {
    final query = _searchQuery.trim();
    final deityObj = ref
        .read(allBhaktiDeitiesProvider)
        .where((d) => d.key == widget.deity)
        .firstOrNull;
    final deityLabel = deityObj?.localizedName(localeCode) ?? widget.deity;
    final lowQuery = query.toLowerCase();
    final kind = (lowQuery.contains('bhajan') || query.contains('भजन'))
        ? DeityRequestKind.bhajan
        : DeityRequestKind.aarti;
    final typeWord = switch ((kind, localeCode)) {
      (DeityRequestKind.bhajan, 'hi') => 'हिंदी भजन',
      (DeityRequestKind.bhajan, 'mr') => 'मराठी भजन',
      (DeityRequestKind.bhajan, _) => 'Bhajan',
      (_, 'hi') => 'हिंदी आरती',
      (_, 'mr') => 'मराठी आरती',
      _ => 'Aarti',
    };
    final prefill = query.isEmpty
        ? '$deityLabel ($typeWord)'
        : (query.contains(deityLabel) ? query : '$deityLabel — $query');
    return Container(
      key: const Key('aarti-list-request-card'),
      margin: const EdgeInsets.only(top: 10, bottom: 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF5DF), Color(0xFFFFE5B8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RequestDeityAartiScreen(
                initialText: prefill,
                initialKind: kind,
                source: 'aarti_list_footer',
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF7A0C08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.playlist_add_rounded,
                    color: Color(0xFFFFE082),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        localeCode == 'hi'
                            ? 'मनपसंद आरती नहीं मिली?'
                            : (localeCode == 'mr'
                                  ? 'हवी असलेली आरती नाही मिळाली?'
                                  : 'Missing an Aarti here?'),
                        style: AppFonts.mukta(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF7A0C08),
                          height: 1.15,
                        ),
                      ),
                      Text(
                        localeCode == 'hi'
                            ? 'नाम लिखकर भेजें · २४ घंटे में जोड़ देंगे 🙏'
                            : (localeCode == 'mr'
                                  ? 'नाव लिहून पाठवा · २४ तासांत जोडून देऊ 🙏'
                                  : 'Write Aarti name — added in 24 hours 🙏'),
                        style: AppFonts.mukta(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF5D4037),
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Color(0xFF7A0C08),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EMPTY SEARCH / REQUEST AARTI STATE
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildEmptyState(String localeCode) {
    final query = _searchQuery.trim();
    final hasQuery = query.isNotEmpty;

    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE8C8).withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFD4AF37),
                    width: 1.5,
                  ),
                ),
                child: const Icon(
                  Icons.temple_hindu_rounded,
                  size: 44,
                  color: Color(0xFF7A0C08),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                hasQuery
                    ? (localeCode == 'hi'
                          ? 'क्या आप "$query" की प्रार्थना चाहते हैं?'
                          : (localeCode == 'mr'
                                ? 'तुम्हाला "$query" ची प्रार्थना हवी आहे का?'
                                : 'Looking for "$query"?'))
                    : (localeCode == 'hi'
                          ? 'इस देवता की प्रार्थना जल्द ही उपलब्ध होगी'
                          : (localeCode == 'mr'
                                ? 'या दैवताची प्रार्थना लवकरच उपलब्ध होत आहे'
                                : 'Prayer for this deity coming soon')),
                textAlign: TextAlign.center,
                style: AppFonts.mukta(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF7A0C08),
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                localeCode == 'hi'
                    ? 'अनुरोध भेजें, हम २४ घंटे में यह आरती ऐप में जोड़ देंगे! 🙏'
                    : (localeCode == 'mr'
                          ? 'विनंती करा, आम्ही २४ तासांत ही आरती ॲपमध्ये जोडू! 🙏'
                          : 'Submit a request, we will add this Aarti in 24 hours! 🙏'),
                textAlign: TextAlign.center,
                style: AppFonts.mukta(
                  fontSize: 14,
                  color: const Color(0xFF5D4037),
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () async {
                  HapticFeedback.mediumImpact();
                  final targetAarti = hasQuery ? query : widget.deity;
                  final catalog =
                      ref.read(aartiCatalogProvider).valueOrNull ?? const [];
                  final alreadyListed = collectionMatchesForRequest(
                    catalog,
                    targetAarti,
                    kind: DeityRequestKind.aarti,
                  );
                  if (alreadyListed.isNotEmpty && context.mounted) {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RequestDeityAartiScreen(
                          initialText: targetAarti,
                          initialKind: DeityRequestKind.aarti,
                          source: 'aarti_list_empty',
                        ),
                      ),
                    );
                    return;
                  }

                  await submitDeityOrAartiRequest(
                    name: targetAarti,
                    kind: DeityRequestKind.aarti,
                    lang: localeCode,
                    source: 'aarti_list_empty',
                  );

                  if (!mounted) return;
                  await showRequestSentConfirmationDialog(
                    context,
                    lang: localeCode,
                    itemName: targetAarti,
                    kind: DeityRequestKind.aarti,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7A0C08),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 2,
                ),
                icon: const Icon(Icons.volunteer_activism_rounded, size: 20),
                label: Text(
                  hasQuery
                      ? (localeCode == 'hi'
                            ? '"$query" आरती का अनुरोध करें 🙏'
                            : (localeCode == 'mr'
                                  ? '"$query" आरतीची विनंती करा 🙏'
                                  : 'Request "$query" Aarti 🙏'))
                      : (localeCode == 'hi'
                            ? 'आरती जोड़ने का अनुरोध करें 🙏'
                            : (localeCode == 'mr'
                                  ? 'आरती जोडण्याची विनंती करा 🙏'
                                  : 'Request Aarti Addition 🙏')),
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
