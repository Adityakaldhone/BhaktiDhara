import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/theme.dart';
import '../../data/datasources/puja_book/puja_book_catalog.dart';
import '../../domain/entities/app_remote_config.dart';
import '../../features/mandir/screens/real_garbhagriha_screen.dart';
import '../../services/backend_service.dart';
import '../../services/tithi_engine_names.dart';
import '../panchang/tithi_engine_widgets.dart' show engineDateLabel;
import '../providers/locale_provider.dart';
import '../providers/panchang_provider.dart';
import '../providers/remote_config_provider.dart';
import '../widgets/jaap/jaap_dashboard_card.dart';
import '../widgets/language_dropdown.dart';
import 'bhajan_screen.dart';
import 'calendar/calendar_screen.dart';
import 'grahan_screen.dart';
import 'granth_catalog_screen.dart';
import 'greetings_screen.dart';
import 'horoscope_screen.dart';
import 'kundali_screen.dart';
import 'milan_screen.dart';
import 'panchang_screen.dart';
import 'puja_book_screen.dart';

/// Premium 4th Tab — Bhakti Bhandar (Sacred Devotional & Vedic Treasury Hub).
///
/// Gives 1-tap access to Daily Panchang, Panchang Calendar, Janma Kundali,
/// Kundali Milan, prominent Puja Vidhi / Vrat / Aarti spotlight, Granth,
/// Grahan, Naam Jaap, Bhakti Sangrah, Horoscope, Greetings, and Live Mandir.
/// Intentionally shows no banner ad.
class BhandarScreen extends ConsumerWidget {
  const BhandarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final snapshot = ref.watch(tithiDaySnapshotProvider).valueOrNull;
    final city = ref.watch(selectedPanchangCityProvider);
    final selectedDate = ref.watch(selectedPanchangDateProvider);

    bool enabled(String flag) => ref.watch(featureEnabledProvider(flag));

    final showPanchang = enabled(AppRemoteConfig.panchang);
    final showHoroscope = enabled(AppRemoteConfig.horoscope);
    final showGranth = enabled(AppRemoteConfig.granth);
    final showJaap = enabled(AppRemoteConfig.jaap);
    final showBhajan = enabled(AppRemoteConfig.bhajan);
    final showGreetings = enabled(AppRemoteConfig.statusCards);

    final primaryCards = <_BhandarCardSpec>[
      if (showPanchang)
        _BhandarCardSpec(
          key: const Key('bhandar-card-panchang'),
          title: _t(lang, 'आजचे पंचांग', 'आज का पंचांग', "Today's Panchang"),
          subtitle: _t(
            lang,
            'तिथी, नक्षत्र, मुहूर्त व राहुकाळ',
            'तिथि, नक्षत्र, मुहूर्त व राहुकाल',
            'Tithi, Nakshatra & Muhurat',
          ),
          badge: _t(lang, 'दैनिक', 'दैनिक', 'Daily'),
          icon: Icons.wb_sunny_rounded,
          accent: const Color(0xFFD84315),
          surface: const Color(0xFFFFF3E6),
          onTap: () => _openScreen(
            context,
            'bhandar_panchang',
            const PanchangScreen(),
          ),
        ),
      if (showPanchang)
        _BhandarCardSpec(
          key: const Key('bhandar-card-panchang-calendar'),
          title: _t(
            lang,
            'पंचांग दिनदर्शिका',
            'पंचांग कैलेंडर',
            'Panchang Calendar',
          ),
          subtitle: _t(
            lang,
            'सण, एकादशी व मासिक तिथी',
            'त्योहार, एकादशी व मासिक तिथि',
            'Festivals, Ekadashi & month grid',
          ),
          badge: _t(lang, 'महिना', 'मासिक', 'Calendar'),
          icon: Icons.calendar_month_rounded,
          accent: const Color(0xFFB56910),
          surface: const Color(0xFFFFF7E3),
          onTap: () => _openScreen(
            context,
            'bhandar_calendar',
            const CalendarScreen(),
          ),
        ),
      _BhandarCardSpec(
        key: const Key('bhandar-card-kundali'),
        title: _t(lang, 'जन्म कुंडली', 'जन्म कुंडली', 'Janma Kundali'),
        subtitle: _t(
          lang,
          'लग्न, ग्रहस्थिती व चंद्र राशी',
          'लग्न, ग्रह स्थिति व जन्म राशि',
          'Lagna, Moon Rashi & birth chart',
        ),
        badge: _t(lang, 'ज्योतिष', 'ज्योतिष', 'Vedic'),
        icon: Icons.grid_view_rounded,
        accent: const Color(0xFF3949AB),
        surface: const Color(0xFFEEF1FF),
        onTap: () => _openScreen(
          context,
          'bhandar_kundali',
          const KundaliScreen(),
        ),
      ),
      _BhandarCardSpec(
        key: const Key('bhandar-card-milan'),
        title: _t(lang, 'कुंडली मिलन', 'कुंडली मिलान', 'Kundali Milan'),
        subtitle: _t(
          lang,
          '३६ गुण व अष्टकूट विवाह जुळवणी',
          '३६ गुण अष्टकूट व मांगलिक जांच',
          '36-Guna Ashtakoota match',
        ),
        badge: _t(lang, 'विवाह', 'विवाह', '36 Guna'),
        icon: Icons.favorite_rounded,
        accent: const Color(0xFFC2185B),
        surface: const Color(0xFFFFEDF4),
        onTap: () => _openScreen(
          context,
          'bhandar_milan',
          const MilanScreen(),
        ),
      ),
    ];

    final exploreCards = <_BhandarCardSpec>[
      if (showGranth)
        _BhandarCardSpec(
          key: const Key('bhandar-card-granth'),
          title: _t(lang, 'पवित्र ग्रंथ', 'पवित्र ग्रंथ', 'Sacred Granths'),
          subtitle: _t(
            lang,
            'भगवद्गीता व १८ महापुराणे',
            'श्रीमद्भगवद्गीता व १८ महापुराण',
            'Gita & 18 Mahapuranas',
          ),
          badge: _t(lang, 'शास्त्र', 'शास्त्र', 'Scripture'),
          icon: Icons.auto_stories_rounded,
          accent: const Color(0xFF2E6B47),
          surface: const Color(0xFFEDF7F0),
          onTap: () => _openScreen(
            context,
            'bhandar_granth',
            const GranthCatalogScreen(),
          ),
        ),
      _BhandarCardSpec(
        key: const Key('bhandar-card-grahan'),
        title: _t(lang, 'ग्रहण व सुतक', 'ग्रहण व सूतक', 'Grahan & Sutak'),
        subtitle: _t(
          lang,
          'सूर्य-चंद्र ग्रहण व वेध काळ',
          'सूर्य-चंद्र ग्रहण व सूतक समय',
          'Upcoming eclipses & timings',
        ),
        badge: _t(lang, 'खगोल', 'खगोल', 'Eclipse'),
        icon: Icons.dark_mode_rounded,
        accent: const Color(0xFF4527A0),
        surface: const Color(0xFFF3EEFF),
        onTap: () => _openScreen(
          context,
          'bhandar_grahan',
          const GrahanScreen(),
        ),
      ),
      if (showJaap)
        _BhandarCardSpec(
          key: const Key('bhandar-card-jaap'),
          title: _t(lang, 'नामजप माळ', 'नाम जप माला', 'Naam Jaap'),
          subtitle: _t(
            lang,
            '१०८ मण्यांची डिजिटल जपमाळ',
            '१०८ मनकों की डिजिटल जपमाला',
            '108-bead mantra counter',
          ),
          badge: _t(lang, 'साधना', 'साधना', 'Japa'),
          icon: Icons.grain_rounded,
          accent: const Color(0xFFE65100),
          surface: const Color(0xFFFFF2E5),
          onTap: () {
            HapticFeedback.selectionClick();
            BackendService.trackEvent('bhandar_jaap');
            JaapDashboardCard.open(context, ref);
          },
        ),
      if (showBhajan)
        _BhandarCardSpec(
          key: const Key('bhandar-card-bhakti-sangrah'),
          title: _t(lang, 'भक्ती संग्रह', 'भक्ति संग्रह', 'Bhakti Sangrah'),
          subtitle: _t(
            lang,
            'भजन, स्तोत्रे व दिव्य दर्शन',
            'भजन, स्तोत्र व देव दर्शन',
            'Bhajans, stotras & chants',
          ),
          badge: _t(lang, 'कीर्तन', 'भजन', 'Chants'),
          icon: Icons.music_note_rounded,
          accent: const Color(0xFF9E3B16),
          surface: const Color(0xFFFCF0EA),
          onTap: () => _openScreen(
            context,
            'bhandar_bhajan',
            const BhajanScreen(),
          ),
        ),
      if (showHoroscope)
        _BhandarCardSpec(
          key: const Key('bhandar-card-horoscope'),
          title: _t(lang, 'राशीभविष्य', 'राशिफल', 'Horoscope'),
          subtitle: _t(
            lang,
            '१२ राशींचे दैनंदिन मार्गदर्शन',
            '१२ राशियों का दैनिक मार्गदर्शन',
            'Daily Rashi insights & remedies',
          ),
          badge: _t(lang, 'राशी', 'राशि', 'Rashifal'),
          icon: Icons.auto_awesome_rounded,
          accent: const Color(0xFF795222),
          surface: const Color(0xFFFAF2E5),
          onTap: () => _openScreen(
            context,
            'bhandar_horoscope',
            const HoroscopeScreen(),
          ),
        ),
      if (showGreetings)
        _BhandarCardSpec(
          key: const Key('bhandar-card-greetings'),
          title: _t(lang, 'भक्ती शुभेच्छा', 'भक्ति शुभकामनाएँ', 'Greetings'),
          subtitle: _t(
            lang,
            'सुप्रभात व सणांचे सुंदर कार्ड्स',
            'सुप्रभात व पर्व शुभकामना कार्ड',
            'Devotional cards to share',
          ),
          badge: _t(lang, 'सण कार्ड', 'शुभ कार्ड', 'Share'),
          icon: Icons.collections_rounded,
          accent: const Color(0xFF00796B),
          surface: const Color(0xFFE8F6F4),
          onTap: () => _openScreen(
            context,
            'bhandar_greetings',
            const GreetingsScreen(),
          ),
        ),
      _BhandarCardSpec(
        key: const Key('bhandar-card-mandir'),
        title: _t(lang, 'गर्भगृह मंदिर', 'पावन मंदिर दर्शन', 'Live Mandir'),
        subtitle: _t(
          lang,
          'दिवा लावून इष्टदेवतेची आरती करा',
          'दीप जलाकर इष्टदेव की आरती करें',
          'Light diya & offer prayers',
        ),
        badge: _t(lang, 'आरती', 'आरती', 'Sanctum'),
        icon: Icons.temple_hindu_rounded,
        accent: const Color(0xFFAD5D0F),
        surface: const Color(0xFFFFF6E5),
        onTap: () => _openScreen(
          context,
          'bhandar_mandir',
          const RealGarbhagrihaScreen(),
        ),
      ),
    ];

    final tithiSummary = snapshot != null
        ? TithiEngineNames(
            lang,
          ).tithiLabel(snapshot.currentTithi ?? snapshot.sunriseTithi)
        : _t(
            lang,
            'वैदिक पंचांग व शुभ मुहूर्त',
            'वैदिक पंचांग व शुभ मुहूर्त',
            'Vedic Panchang & Shubh Muhurat',
          );
    final dateLabel = engineDateLabel(selectedDate, lang);

    return Scaffold(
      key: const Key('bhandar-screen'),
      backgroundColor: MandirTheme.backgroundCream,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
          physics: const BouncingScrollPhysics(),
          children: [
            // ── 1. Sacred Sanctuary Masthead ─────────────────────────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B1E1E), Color(0xFFD84315)],
                    ),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: const Color(0xFFE7C06D).withValues(alpha: 0.7),
                    ),
                  ),
                  child: Text(
                    'ॐ',
                    style: GoogleFonts.mukta(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFFFF7E8),
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t(lang, 'भक्ती भांडार', 'भक्ति भंडार', 'Bhakti Bhandar'),
                        style: GoogleFonts.mukta(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: MandirTheme.textDark,
                          height: 1.08,
                        ),
                      ),
                      Text(
                        _t(
                          lang,
                          'पूजा विधी, पंचांग, कुंडली व पावन ग्रंथ',
                          'पूजा विधि, पंचांग, कुंडली व पावन ग्रंथ',
                          'Puja guides, Panchang, Kundali & Granths',
                        ),
                        style: GoogleFonts.mukta(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: MandirTheme.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const LanguageDropdown(),
              ],
            ),
            const SizedBox(height: 14),

            // ── 2. Royal Temple Maroon Hero — Live Tithi & Panchang Jump ───
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('bhandar-hero-card'),
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openScreen(
                  context,
                  'bhandar_hero_panchang',
                  const PanchangScreen(),
                ),
                child: Ink(
                  padding: const EdgeInsets.all(17),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF42120E),
                        Color(0xFF6B1E17),
                        Color(0xFF8C2E14),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFE5BD66).withValues(alpha: 0.7),
                      width: 1.3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF4A1410).withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(
                                    0xFFF4D078,
                                  ).withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 14,
                                    color: Color(0xFFF6D587),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      '$dateLabel • ${city.localizedName(lang)}',
                                      style: GoogleFonts.mukta(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFFF9E6B8),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              tithiSummary,
                              style: GoogleFonts.mukta(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFFFFBF2),
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _t(
                                lang,
                                'संपूर्ण पंचांग, नक्षत्र व शुभ वेळा पहा →',
                                'पूरा पंचांग, नक्षत्र व शुभ मुहूर्त देखें →',
                                'Tap to open full Panchang & timings →',
                              ),
                              style: GoogleFonts.mukta(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFFF4D492),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFF6D587), Color(0xFFC58B25)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFFF6D587,
                              ).withValues(alpha: 0.3),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.wb_twilight_rounded,
                          size: 28,
                          color: Color(0xFF42120E),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // ── 3. Featured Spotlight Card: Puja Vidhi, Vrat & Aarti ──────
            _PujaVidhiSpotlightCard(
              key: const Key('bhandar-card-pooja-book'),
              lang: lang,
              guideCount: pujaBookCatalog.length,
              onTap: () => _openScreen(
                context,
                'bhandar_puja_book',
                const PujaBookScreen(),
              ),
            ),
            const SizedBox(height: 22),

            // ── 4. Section 1: Panchang & Jyotish Essentials Grid ──────────
            _SectionHeading(
              title: _t(
                lang,
                'पंचांग, दिनदर्शिका व कुंडली',
                'पंचांग, कैलेंडर एवं कुंडली',
                'Panchang, Calendar & Kundali',
              ),
              caption: _t(
                lang,
                'दैनंदिन तिथी, सण व वैदिक जन्मकुंडली',
                'दैनिक तिथि, त्योहार व वैदिक ज्योतिष',
                'Check daily timings, festivals & Vedic charts',
              ),
            ),
            const SizedBox(height: 12),
            _TwoColumnBentoGrid(cards: primaryCards),
            const SizedBox(height: 22),

            // ── 5. Section 2: Scriptures, Horoscope & Sadhana Grid ────────
            _SectionHeading(
              title: _t(
                lang,
                'ग्रंथ, राशीभविष्य व साधना',
                'ग्रंथ, राशिफल एवं भक्ति साधना',
                'Scriptures, Horoscope & Sadhana',
              ),
              caption: _t(
                lang,
                'पवित्र ग्रंथ, ग्रहण, नामजप आणि मंदिर दर्शन',
                'पवित्र ग्रंथ, ग्रहण, नामजप व मंदिर दर्शन',
                'Explore Granths, eclipses & daily devotions',
              ),
            ),
            const SizedBox(height: 12),
            _TwoColumnBentoGrid(cards: exploreCards),
          ],
        ),
      ),
    );
  }

  void _openScreen(BuildContext context, String event, Widget screen) {
    HapticFeedback.selectionClick();
    BackendService.trackEvent(event);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }
}

class _PujaVidhiSpotlightCard extends StatelessWidget {
  const _PujaVidhiSpotlightCard({
    super.key,
    required this.lang,
    required this.guideCount,
    required this.onTap,
  });

  final String lang;
  final int guideCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badge = switch (lang) {
      'mr' => '$guideCount+ विधी • साहित्य यादी',
      'hi' => '$guideCount+ विधि • सामग्री सूची',
      _ => '$guideCount+ Guides • Checklists & Steps',
    };
    final title = switch (lang) {
      'mr' => 'पूजा विधी, व्रत व आरती',
      'hi' => 'पूजा विधि, व्रत व आरती',
      _ => 'Puja Vidhi, Vrat & Aarti',
    };
    final desc = switch (lang) {
      'mr' =>
        'नित्य पूजा क्रम, व्रत कथा, सण साहित्य यादी आणि संपूर्ण आरत्या — वाचण्यास सुटसुटीत मोठ्या अक्षरांत.',
      'hi' =>
        'नित्य पूजा क्रम, व्रत कथा, त्योहार सामग्री सूची व संपूर्ण आरतियाँ — सुगम बड़े अक्षरों में।',
      _ =>
        'Step-by-step home puja steps, interactive Samagri checklist, vrats & classic aartis.',
    };
    final cta = switch (lang) {
      'mr' => 'विधी पहा →',
      'hi' => 'विधि खोलें →',
      _ => 'Open Guides →',
    };

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFFF5DF),
                Color(0xFFFFE6BE),
                Color(0xFFFCD8A1),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFD84315).withValues(alpha: 0.45),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD84315).withValues(alpha: 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFD84315), Color(0xFF7B1E1E)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFFFE09E),
                    width: 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFD84315).withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.auto_stories_rounded,
                  size: 31,
                  color: Color(0xFFFFF9EE),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7B1E1E),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badge,
                        style: GoogleFonts.mukta(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFFFFF1D6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: GoogleFonts.mukta(
                        fontSize: 19.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF3E1810),
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      desc,
                      style: GoogleFonts.mukta(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF5D2D1E),
                        height: 1.32,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: MandirTheme.primarySaffron,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        cta,
                        style: GoogleFonts.mukta(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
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

class _BhandarCardSpec {
  const _BhandarCardSpec({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.accent,
    required this.surface,
    required this.onTap,
  });

  final Key key;
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final Color accent;
  final Color surface;
  final VoidCallback onTap;
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.caption});

  final String title;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4.5,
          height: 32,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [MandirTheme.primarySaffron, MandirTheme.goldenAccent],
            ),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.mukta(
                  fontSize: 19.5,
                  fontWeight: FontWeight.w700,
                  color: MandirTheme.textDark,
                  height: 1.15,
                ),
              ),
              Text(
                caption,
                style: GoogleFonts.mukta(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: MandirTheme.textMuted,
                  height: 1.18,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TwoColumnBentoGrid extends StatelessWidget {
  const _TwoColumnBentoGrid({required this.cards});

  final List<_BhandarCardSpec> cards;

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();

    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += 2) {
      final first = cards[i];
      final second = i + 1 < cards.length ? cards[i + 1] : null;
      rows.add(
        Padding(
          padding: EdgeInsets.only(bottom: i + 2 < cards.length ? 12 : 0),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _BhandarGridTile(spec: first)),
                const SizedBox(width: 12),
                Expanded(
                  child: second != null
                      ? _BhandarGridTile(spec: second)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

class _BhandarGridTile extends StatelessWidget {
  const _BhandarGridTile({required this.spec});

  final _BhandarCardSpec spec;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: spec.key,
        onTap: spec.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: MandirTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: spec.accent.withValues(alpha: 0.24),
              width: 1.15,
            ),
            boxShadow: [
              BoxShadow(
                color: spec.accent.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: spec.surface,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: spec.accent.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Icon(spec.icon, size: 24, color: spec.accent),
                  ),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: spec.surface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        spec.badge,
                        style: GoogleFonts.mukta(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: spec.accent,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                spec.title,
                style: GoogleFonts.mukta(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w700,
                  color: MandirTheme.textDark,
                  height: 1.18,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                spec.subtitle,
                style: GoogleFonts.mukta(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: MandirTheme.textMuted,
                  height: 1.28,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    '→',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: spec.accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _t(String lang, String mr, String hi, String en) => switch (lang) {
  'mr' => mr,
  'hi' => hi,
  _ => en,
};
