import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nitya_aarti/core/theme/app_fonts.dart';

import '../../data/datasources/puja_book/puja_book_catalog.dart';
import '../../domain/entities/app_remote_config.dart';
import '../../services/backend_service.dart';
import '../../services/tithi_engine_names.dart';
import '../panchang/tithi_engine_widgets.dart' show engineDateLabel;
import '../providers/locale_provider.dart';
import '../providers/panchang_provider.dart';
import '../providers/remote_config_provider.dart';
import '../widgets/jaap/jaap_dashboard_card.dart';
import '../widgets/language_dropdown.dart';
import 'calendar/calendar_screen.dart';
import 'deferred_screens.dart';
import 'kundali_screen.dart';
import 'panchang_screen.dart';
import 'puja_book_screen.dart';

/// Bhandar — a printed contents page for the devotional treasury.
///
/// Same destinations as before: today's Panchang (header and list), Puja Vidhi,
/// the calendar, Janma Kundali, Kundali Milan, and the scripture / sadhana
/// list. Rows that depend on a remote flag stay hidden when that flag is off.
/// The screen does not mount a banner ad.
class BhandarScreen extends ConsumerWidget {
  const BhandarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final tithiAsync = ref.watch(tithiDaySnapshotProvider);
    final snapshot = tithiAsync.valueOrNull;
    final city = ref.watch(selectedPanchangCityProvider);
    final selectedDate = ref.watch(selectedPanchangDateProvider);

    bool enabled(String flag) => ref.watch(featureEnabledProvider(flag));

    final showPanchang = enabled(AppRemoteConfig.panchang);
    final showHoroscope = enabled(AppRemoteConfig.horoscope);
    final showGranth = enabled(AppRemoteConfig.granth);
    final showJaap = enabled(AppRemoteConfig.jaap);
    final showBhajan = enabled(AppRemoteConfig.bhajan);
    final showGreetings = enabled(AppRemoteConfig.statusCards);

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

    final almanac = <_Entry>[
      if (showPanchang)
        _Entry(
          key: const Key('bhandar-card-panchang'),
          title: _t(lang, 'आजचे पंचांग', 'आज का पंचांग', "Today's Panchang"),
          subtitle: _t(
            lang,
            'तिथी, नक्षत्र, मुहूर्त व राहुकाळ',
            'तिथि, नक्षत्र, मुहूर्त व राहुकाल',
            'Tithi, Nakshatra & Muhurat',
          ),
          asset: 'assets/bhakti/surya.webp',
          onTap: () => _openScreen(
            context,
            'bhandar_panchang',
            () => const PanchangScreen(),
          ),
        ),
      if (showPanchang)
        _Entry(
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
          icon: Icons.calendar_month_outlined,
          onTap: () => _openScreen(
            context,
            'bhandar_calendar',
            () => const CalendarScreen(),
          ),
        ),
      _Entry(
        key: const Key('bhandar-card-kundali'),
        title: _t(lang, 'जन्म कुंडली', 'जन्म कुंडली', 'Janma Kundali'),
        subtitle: _t(
          lang,
          'लग्न, ग्रहस्थिती व चंद्र राशी',
          'लग्न, ग्रह स्थिति व जन्म राशि',
          'Lagna, Moon Rashi & birth chart',
        ),
        asset: 'assets/decorations/om.webp',
        onTap: () => _openScreen(
          context,
          'bhandar_kundali',
          () => const KundaliScreen(),
        ),
      ),
      _Entry(
        key: const Key('bhandar-card-milan'),
        title: _t(lang, 'कुंडली मिलन', 'कुंडली मिलान', 'Kundali Milan'),
        subtitle: _t(
          lang,
          '३६ गुण व अष्टकूट विवाह जुळवणी',
          '३६ गुण अष्टकूट व मांगलिक जांच',
          '36-Guna Ashtakoota match',
        ),
        icon: Icons.favorite_border_rounded,
        onTap: () =>
            _openScreen(context, 'bhandar_milan', DeferredScreens.milan),
      ),
    ];

    final sadhana = <_Entry>[
      if (showGranth)
        _Entry(
          key: const Key('bhandar-card-granth'),
          title: _t(lang, 'पवित्र ग्रंथ', 'पवित्र ग्रंथ', 'Sacred Granths'),
          subtitle: _t(
            lang,
            'भगवद्गीता व १८ महापुराणे',
            'श्रीमद्भगवद्गीता व १८ महापुराण',
            'Gita & 18 Mahapuranas',
          ),
          asset: 'assets/aarti_screen/book.webp',
          onTap: () => _openScreen(
            context,
            'bhandar_granth',
            DeferredScreens.granthCatalog,
          ),
        ),
      _Entry(
        key: const Key('bhandar-card-grahan'),
        title: _t(lang, 'ग्रहण व सुतक', 'ग्रहण व सूतक', 'Grahan & Sutak'),
        subtitle: _t(
          lang,
          'सूर्य-चंद्र ग्रहण व वेध काळ',
          'सूर्य-चंद्र ग्रहण व सूतक समय',
          'Upcoming eclipses & timings',
        ),
        asset: 'assets/bhakti/chandra.webp',
        onTap: () =>
            _openScreen(context, 'bhandar_grahan', DeferredScreens.grahan),
      ),
      if (showJaap)
        _Entry(
          key: const Key('bhandar-card-jaap'),
          title: _t(lang, 'नामजप माळ', 'नाम जप माला', 'Naam Jaap'),
          subtitle: _t(
            lang,
            '१०८ मण्यांची डिजिटल जपमाळ',
            '१०८ मनकों की डिजिटल जपमाला',
            '108-bead mantra counter',
          ),
          asset: 'assets/aarti_screen/deepak.webp',
          onTap: () {
            HapticFeedback.selectionClick();
            BackendService.trackEvent('bhandar_jaap');
            JaapDashboardCard.open(context, ref);
          },
        ),
      if (showBhajan)
        _Entry(
          key: const Key('bhandar-card-bhakti-sangrah'),
          title: _t(lang, 'भक्ती संग्रह', 'भक्ति संग्रह', 'Bhakti Sangrah'),
          subtitle: _t(
            lang,
            'भजन, स्तोत्रे व दिव्य दर्शन',
            'भजन, स्तोत्र व देव दर्शन',
            'Bhajans, stotras & chants',
          ),
          asset: 'assets/aarti_screen/ghanti.webp',
          onTap: () =>
              _openScreen(context, 'bhandar_bhajan', DeferredScreens.bhajan),
        ),
      if (showHoroscope)
        _Entry(
          key: const Key('bhandar-card-horoscope'),
          title: _t(lang, 'राशीभविष्य', 'राशिफल', 'Horoscope'),
          subtitle: _t(
            lang,
            '१२ राशींचे दैनंदिन मार्गदर्शन',
            '१२ राशियों का दैनिक मार्गदर्शन',
            'Daily Rashi insights & remedies',
          ),
          icon: Icons.star_outline_rounded,
          onTap: () => _openScreen(
            context,
            'bhandar_horoscope',
            DeferredScreens.horoscope,
          ),
        ),
      if (showGreetings)
        _Entry(
          key: const Key('bhandar-card-greetings'),
          title: _t(lang, 'भक्ती शुभेच्छा', 'भक्ति शुभकामनाएँ', 'Greetings'),
          subtitle: _t(
            lang,
            'सुप्रभात व सणांचे सुंदर कार्ड्स',
            'सुप्रभात व पर्व शुभकामना कार्ड',
            'Devotional cards to share',
          ),
          asset: 'assets/aarti_screen/pushpa.webp',
          onTap: () => _openScreen(
            context,
            'bhandar_greetings',
            DeferredScreens.greetings,
          ),
        ),
      _Entry(
        key: const Key('bhandar-card-mandir'),
        title: _t(lang, 'गर्भगृह मंदिर', 'पावन मंदिर दर्शन', 'Live Mandir'),
        subtitle: _t(
          lang,
          'दिवा लावून इष्टदेवतेची आरती करा',
          'दीप जलाकर इष्टदेव की आरती करें',
          'Light diya & offer prayers',
        ),
        asset: 'assets/mandir/garbhagriha_sanctum.webp',
        cover: true,
        onTap: () =>
            _openScreen(context, 'bhandar_mandir', DeferredScreens.garbhagriha),
      ),
    ];

    return Scaffold(
      key: const Key('bhandar-screen'),
      backgroundColor: _Book.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          cacheExtent: 4000,
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 32),
          physics: const BouncingScrollPhysics(),
          children: [
            _Masthead(lang: lang),
            const SizedBox(height: 10),
            const _BrassRule(),
            const SizedBox(height: 6),
            _TodayReading(
              lang: lang,
              dateLabel: engineDateLabel(selectedDate, lang),
              cityName: city.localizedName(lang),
              tithi: tithiSummary,
              onTap: () => _openScreen(
                context,
                'bhandar_hero_panchang',
                () => const PanchangScreen(),
              ),
            ),
            const _Hairline(),
            _PujaOpening(
              lang: lang,
              guideCount: pujaBookCatalog.length,
              onTap: () => _openScreen(
                context,
                'bhandar_puja_book',
                () => const PujaBookScreen(),
              ),
            ),
            const _Hairline(),
            if (almanac.isNotEmpty) ...[
              _ChapterHeading(
                title: showPanchang
                    ? _t(
                        lang,
                        'पंचांग, दिनदर्शिका व कुंडली',
                        'पंचांग, कैलेंडर एवं कुंडली',
                        'Panchang, Calendar & Kundali',
                      )
                    : _t(lang, 'कुंडली', 'कुंडली', 'Kundali'),
              ),
              for (var i = 0; i < almanac.length; i++) ...[
                _ContentsRow(entry: almanac[i]),
                if (i != almanac.length - 1) const _Hairline(indent: 62),
              ],
            ],
            if (sadhana.isNotEmpty) ...[
              _ChapterHeading(
                title:
                    showGranth ||
                        showHoroscope ||
                        showJaap ||
                        showBhajan ||
                        showGreetings
                    ? _t(
                        lang,
                        'ग्रंथ, राशीभविष्य व साधना',
                        'ग्रंथ, राशिफल एवं भक्ति साधना',
                        'Scriptures, Horoscope & Sadhana',
                      )
                    : _t(
                        lang,
                        'ग्रहण व मंदिर',
                        'ग्रहण व मंदिर',
                        'Grahan & Mandir',
                      ),
              ),
              for (var i = 0; i < sadhana.length; i++) ...[
                _ContentsRow(entry: sadhana[i]),
                if (i != sadhana.length - 1) const _Hairline(indent: 62),
              ],
            ],
          ],
        ),
      ),
    );
  }

  void _openScreen(
    BuildContext context,
    String event,
    Widget Function() builder,
  ) {
    HapticFeedback.selectionClick();
    BackendService.trackEvent(event);
    Navigator.push(context, MaterialPageRoute(builder: (_) => builder()));
  }
}

class _Masthead extends StatelessWidget {
  const _Masthead({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    final title = _t(lang, 'भक्ती भांडार', 'भक्ति भंडार', 'Bhakti Bhandar');
    final subtitle = _t(
      lang,
      'पूजा विधी, पंचांग, कुंडली व पावन ग्रंथ',
      'पूजा विधि, पंचांग, कुंडली व पावन ग्रंथ',
      'Puja guides, Panchang, Kundali & Granths',
    );
    final titleStyle = AppFonts.tiroDevanagariMarathi(
      fontSize: 26,
      color: _Book.maroon,
      height: 1.45,
    );
    final subtitleStyle = AppFonts.mukta(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      color: _Book.inkSoft,
      height: 1.5,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final beside = _longestWordFits(
          title,
          titleStyle,
          constraints.maxWidth,
          MediaQuery.textScalerOf(context),
        );
        final titleText = Text(title, style: titleStyle);
        final subtitleText = Text(subtitle, style: subtitleStyle);
        if (!beside) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerRight,
                child: LanguageDropdown(),
              ),
              const SizedBox(height: 4),
              titleText,
              const SizedBox(height: 2),
              subtitleText,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [titleText, const SizedBox(height: 2), subtitleText],
              ),
            ),
            const SizedBox(width: 8),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: LanguageDropdown(),
            ),
          ],
        );
      },
    );
  }
}

bool _longestWordFits(
  String text,
  TextStyle style,
  double maxWidth,
  TextScaler scaler,
) {
  final reservedForLanguage = scaler.scale(148);
  var longest = 0.0;
  for (final word in text.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final painter = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    if (painter.width > longest) longest = painter.width;
    painter.dispose();
  }
  return longest + reservedForLanguage + 8 <= maxWidth;
}

class _TodayReading extends StatelessWidget {
  const _TodayReading({
    required this.lang,
    required this.dateLabel,
    required this.cityName,
    required this.tithi,
    required this.onTap,
  });

  final String lang;
  final String dateLabel;
  final String cityName;
  final String tithi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hint = _t(
      lang,
      'संपूर्ण पंचांग, नक्षत्र व शुभ वेळा पहा',
      'पूरा पंचांग, नक्षत्र व शुभ मुहूर्त देखें',
      'Open the full Panchang and timings',
    );

    return _Pressable(
      key: const Key('bhandar-hero-card'),
      onTap: onTap,
      minHeight: 64,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ColoredBox(color: _Book.maroon, child: SizedBox(width: 2)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$dateLabel · $cityName',
                    style: AppFonts.mukta(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: _Book.maroon,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tithi,
                    style: AppFonts.mukta(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _Book.ink,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hint,
                    style: AppFonts.mukta(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w400,
                      color: _Book.inkSoft,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const _Chevron(),
          ],
        ),
      ),
    );
  }
}

class _PujaOpening extends StatelessWidget {
  const _PujaOpening({
    required this.lang,
    required this.guideCount,
    required this.onTap,
  });

  final String lang;
  final int guideCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = switch (lang) {
      'mr' => 'पूजा विधी, व्रत व आरती',
      'hi' => 'पूजा विधि, व्रत व आरती',
      _ => 'Puja Vidhi, Vrat & Aarti',
    };
    final count = switch (lang) {
      'mr' => '$guideCount+ विधी • साहित्य यादी',
      'hi' => '$guideCount+ विधि • सामग्री सूची',
      _ => '$guideCount+ guides, with checklists and steps',
    };
    final desc = switch (lang) {
      'mr' =>
        'नित्य पूजा क्रम, व्रत कथा, सण साहित्य यादी आणि संपूर्ण आरत्या — वाचण्यास सुटसुटीत मोठ्या अक्षरांत.',
      'hi' =>
        'नित्य पूजा क्रम, व्रत कथा, त्योहार सामग्री सूची व संपूर्ण आरतियाँ — सुगम बड़े अक्षरों में।',
      _ =>
        'Step-by-step home puja, a samagri checklist, vrats, and classic aartis.',
    };

    return _Pressable(
      key: const Key('bhandar-card-pooja-book'),
      onTap: onTap,
      minHeight: 88,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Plate(
            asset: 'assets/aarti_screen/book.webp',
            icon: Icons.menu_book_outlined,
            size: 76,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppFonts.tiroDevanagariMarathi(
                    fontSize: 22,
                    color: _Book.maroon,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  count,
                  style: AppFonts.mukta(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _Book.ink,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: AppFonts.mukta(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: _Book.inkSoft,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const Padding(padding: EdgeInsets.only(top: 8), child: _Chevron()),
        ],
      ),
    );
  }
}

class _ChapterHeading extends StatelessWidget {
  const _ChapterHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 4),
      child: Text(
        title,
        style: AppFonts.tiroDevanagariMarathi(
          fontSize: 20,
          color: _Book.maroon,
          height: 1.45,
        ),
      ),
    );
  }
}

class _ContentsRow extends StatelessWidget {
  const _ContentsRow({required this.entry});

  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      key: entry.key,
      onTap: entry.onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _Plate(asset: entry.asset, icon: entry.icon, cover: entry.cover),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  style: AppFonts.mukta(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _Book.ink,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.subtitle,
                  style: AppFonts.mukta(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w400,
                    color: _Book.inkSoft,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const _Chevron(),
        ],
      ),
    );
  }
}

class _Pressable extends StatelessWidget {
  const _Pressable({
    super.key,
    required this.onTap,
    required this.child,
    this.minHeight = 56,
    this.padding = const EdgeInsets.symmetric(vertical: 12),
  });

  final VoidCallback onTap;
  final Widget child;
  final double minHeight;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: _Book.maroon.withValues(alpha: 0.12),
        highlightColor: _Book.maroon.withValues(alpha: 0.08),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.only(left: 6),
        child: Icon(Icons.chevron_right_rounded, color: _Book.maroon, size: 26),
      ),
    );
  }
}

class _Plate extends StatelessWidget {
  const _Plate({this.asset, this.icon, this.cover = false, this.size = 48});

  final String? asset;
  final IconData? icon;
  final bool cover;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      icon ?? Icons.menu_book_outlined,
      color: _Book.maroon,
      size: size * 0.5,
    );
    final image = asset == null
        ? fallback
        : Image.asset(
            asset!,
            fit: cover ? BoxFit.cover : BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => fallback,
          );

    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _Book.well,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: _Book.brassLine),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Padding(
              padding: EdgeInsets.all(cover ? 0 : 5),
              child: image,
            ),
          ),
        ),
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline({this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: const ColoredBox(
        color: _Book.brassLine,
        child: SizedBox(height: 1, width: double.infinity),
      ),
    );
  }
}

class _BrassRule extends StatelessWidget {
  const _BrassRule();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 12,
      width: double.infinity,
      child: CustomPaint(painter: _BrassRulePainter()),
    );
  }
}

class _BrassRulePainter extends CustomPainter {
  const _BrassRulePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final line = Paint()
      ..color = _Book.brass
      ..strokeWidth = 1;
    final cx = size.width / 2;
    canvas.drawLine(Offset(0, y), Offset(cx - 12, y), line);
    canvas.drawLine(Offset(cx + 12, y), Offset(size.width, y), line);
    final diamond = Path()
      ..moveTo(cx, y - 4)
      ..lineTo(cx + 4, y)
      ..lineTo(cx, y + 4)
      ..lineTo(cx - 4, y)
      ..close();
    canvas.drawPath(diamond, Paint()..color = _Book.brass);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Entry {
  const _Entry({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.asset,
    this.icon,
    this.cover = false,
  });

  final Key key;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? asset;
  final IconData? icon;
  final bool cover;
}

/// Matte ivory page, dark ink, deep maroon, antique brass.
abstract final class _Book {
  static const paper = Color(0xFFF4EFE4);
  static const well = Color(0xFFEBE3D4);
  static const ink = Color(0xFF2A211C);
  static const inkSoft = Color(0xFF4A4038);
  static const maroon = Color(0xFF6B1C1C);
  static const brass = Color(0xFF8A7040);
  static const brassLine = Color(0xFFCDB892);
}

String _t(String lang, String mr, String hi, String en) => switch (lang) {
  'mr' => mr,
  'hi' => hi,
  _ => en,
};
