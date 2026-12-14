import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/bhakti_tokens.dart';
import '../../../core/theme/app_fonts.dart';
import '../../../domain/entities/app_remote_config.dart';
import '../../../services/backend_service.dart';
import '../../providers/greeting_providers.dart';
import '../../providers/locale_provider.dart';
import '../../providers/remote_config_provider.dart';
import '../deferred_screens.dart';
import 'today_view.dart' show TodayDayCard;

String _t(String lang, String mr, String hi, String en) =>
    lang == 'en' ? en : (lang == 'hi' ? hi : mr);

/// A tab's big title, like the Today greeting.
class TabTitle extends StatelessWidget {
  const TabTitle({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (subtitle != null)
            Text(
              subtitle!,
              style: AppFonts.mukta(
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                color: BhaktiColors.inkMuted,
              ),
            ),
          Text(
            title,
            style: AppFonts.tiroDevanagariMarathi(
              fontSize: 30,
              height: 1.25,
              color: BhaktiColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _Entry {
  const _Entry({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.screen,
    required this.event,
    this.asset,
    this.icon,
  });

  final Key key;
  final String title;
  final String subtitle;
  final Widget Function() screen;
  final String event;
  final String? asset;
  final IconData? icon;
}

/// पंचांग tab: today's day card, then Panchang, Calendar, Horoscope,
/// Kundali, Milan and Grahan. Remote flags hide a row, never the tab.
class PanchangHubTab extends ConsumerWidget {
  const PanchangHubTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    bool on(String flag) => ref.watch(featureEnabledProvider(flag));
    final panchang = on(AppRemoteConfig.panchang);

    final entries = [
      if (panchang)
        _Entry(
          key: const Key('hub-panchang-today'),
          title: _t(lang, 'आजचे पंचांग', 'आज का पंचांग', "Today's Panchang"),
          subtitle: _t(
            lang,
            'तिथी, नक्षत्र, मुहूर्त व राहुकाळ',
            'तिथि, नक्षत्र, मुहूर्त व राहुकाल',
            'Tithi, Nakshatra & Muhurat',
          ),
          asset: 'assets/bhakti/surya.webp',
          screen: DeferredScreens.panchang,
          event: 'hub_panchang',
        ),
      if (panchang)
        _Entry(
          key: const Key('hub-panchang-calendar'),
          title: _t(lang, 'दिनदर्शिका', 'कैलेंडर', 'Calendar'),
          subtitle: _t(
            lang,
            'सण, एकादशी व मासिक तिथी',
            'त्योहार, एकादशी व मासिक तिथि',
            'Festivals, Ekadashi & month grid',
          ),
          icon: Icons.calendar_month_rounded,
          screen: DeferredScreens.calendar,
          event: 'hub_calendar',
        ),
      if (on(AppRemoteConfig.horoscope))
        _Entry(
          key: const Key('hub-panchang-horoscope'),
          title: _t(lang, 'राशीभविष्य', 'राशिफल', 'Horoscope'),
          subtitle: _t(
            lang,
            '१२ राशींचे दैनंदिन मार्गदर्शन',
            '१२ राशियों का दैनिक मार्गदर्शन',
            'Daily Rashi insights & remedies',
          ),
          icon: Icons.auto_awesome_rounded,
          screen: DeferredScreens.horoscope,
          event: 'hub_horoscope',
        ),
      _Entry(
        key: const Key('hub-panchang-kundali'),
        title: _t(lang, 'जन्म कुंडली', 'जन्म कुंडली', 'Janma Kundali'),
        subtitle: _t(
          lang,
          'लग्न, ग्रहस्थिती व चंद्र राशी',
          'लग्न, ग्रह स्थिति व जन्म राशि',
          'Lagna, Moon Rashi & birth chart',
        ),
        asset: 'assets/decorations/om.webp',
        screen: DeferredScreens.kundali,
        event: 'hub_kundali',
      ),
      _Entry(
        key: const Key('hub-panchang-milan'),
        title: _t(lang, 'कुंडली मिलन', 'कुंडली मिलान', 'Kundali Milan'),
        subtitle: _t(
          lang,
          '३६ गुण व अष्टकूट विवाह जुळवणी',
          '३६ गुण अष्टकूट व मांगलिक जांच',
          '36-Guna Ashtakoota match',
        ),
        icon: Icons.favorite_rounded,
        screen: DeferredScreens.milan,
        event: 'hub_milan',
      ),
      _Entry(
        key: const Key('hub-panchang-grahan'),
        title: _t(lang, 'ग्रहण व सुतक', 'ग्रहण व सूतक', 'Grahan & Sutak'),
        subtitle: _t(
          lang,
          'सूर्य-चंद्र ग्रहण व वेध काळ',
          'सूर्य-चंद्र ग्रहण व सूतक समय',
          'Upcoming eclipses & timings',
        ),
        asset: 'assets/bhakti/chandra.webp',
        screen: DeferredScreens.grahan,
        event: 'hub_grahan',
      ),
    ];

    return _HubScaffold(
      key: const Key('panchang-tab'),
      title: _t(lang, 'पंचांग', 'पंचांग', 'Panchang'),
      top: panchang
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TodayDayCard(lang: lang),
            )
          : null,
      entries: entries,
    );
  }
}

/// ग्रंथ tab: sacred granths, puja vidhi, greetings, bhajans and naam jaap.
class GranthHubTab extends ConsumerWidget {
  const GranthHubTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    bool on(String flag) => ref.watch(featureEnabledProvider(flag));

    final entries = [
      if (on(AppRemoteConfig.granth))
        _Entry(
          key: const Key('hub-granth-books'),
          title: _t(lang, 'पवित्र ग्रंथ', 'पवित्र ग्रंथ', 'Sacred Granths'),
          subtitle: _t(
            lang,
            'भगवद्गीता व १८ महापुराणे',
            'श्रीमद्भगवद्गीता व १८ महापुराण',
            'Gita & 18 Mahapuranas',
          ),
          asset: 'assets/aarti_screen/book.webp',
          screen: DeferredScreens.granthCatalog,
          event: 'hub_granth',
        ),
      _Entry(
        key: const Key('hub-granth-puja-vidhi'),
        title: _t(lang, 'पूजा विधी', 'पूजा विधि', 'Puja Vidhi'),
        subtitle: _t(
          lang,
          'साहित्य, पायऱ्या व मंत्र',
          'सामग्री, चरण व मंत्र',
          'Samagri, steps & mantras',
        ),
        asset: 'assets/aarti_screen/pushpa.webp',
        screen: DeferredScreens.pujaBook,
        event: 'hub_puja_book',
      ),
      if (ref.watch(greetingsEnabledProvider))
        _Entry(
          key: const Key('hub-granth-greetings'),
          title: _t(lang, 'शुभेच्छा', 'शुभकामनाएं', 'Greetings'),
          subtitle: _t(
            lang,
            'तुमच्या नावाने सणाच्या शुभेच्छा',
            'आपके नाम से त्योहार की शुभकामनाएं',
            'Festival cards with your name',
          ),
          icon: Icons.card_giftcard_rounded,
          screen: DeferredScreens.greetings,
          event: 'hub_greetings',
        ),
      if (on(AppRemoteConfig.bhajan))
        _Entry(
          key: const Key('hub-granth-bhajan'),
          title: _t(lang, 'भक्ती संग्रह', 'भक्ति संग्रह', 'Bhakti Sangrah'),
          subtitle: _t(
            lang,
            'भजन, स्तोत्रे व दिव्य दर्शन',
            'भजन, स्तोत्र व देव दर्शन',
            'Bhajans, stotras & chants',
          ),
          asset: 'assets/aarti_screen/ghanti.webp',
          screen: DeferredScreens.bhajan,
          event: 'hub_bhajan',
        ),
      if (on(AppRemoteConfig.jaap))
        _Entry(
          key: const Key('hub-granth-jaap'),
          title: _t(lang, 'नामजप माळ', 'नाम जप माला', 'Naam Jaap'),
          subtitle: _t(
            lang,
            '१०८ मण्यांची जपमाळ',
            '१०८ मनकों की जपमाला',
            '108-bead mantra counter',
          ),
          asset: 'assets/aarti_screen/deepak.webp',
          screen: DeferredScreens.jaapCounter,
          event: 'hub_jaap',
        ),
    ];

    return _HubScaffold(
      key: const Key('granth-tab'),
      title: _t(lang, 'ग्रंथ व पूजा', 'ग्रंथ व पूजा', 'Granth & Puja'),
      entries: entries,
    );
  }
}

class _HubScaffold extends StatelessWidget {
  const _HubScaffold({
    super.key,
    required this.title,
    required this.entries,
    this.top,
  });

  final String title;
  final List<_Entry> entries;
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    // The floating tab bar adds its height to the bottom padding.
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: BhaktiColors.ground,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.only(bottom: bottom + 24),
          children: [
            TabTitle(title: title),
            ?top,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: BhaktiColors.surface,
                  borderRadius: BorderRadius.circular(BhaktiRadii.card),
                  border: Border.all(color: BhaktiColors.hairline),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0)
                        const Divider(
                          height: 1,
                          thickness: 1,
                          indent: 84,
                          color: BhaktiColors.divider,
                        ),
                      _HubRow(entry: entries[i]),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubRow extends StatelessWidget {
  const _HubRow({required this.entry});

  final _Entry entry;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: entry.key,
      onTap: () {
        HapticFeedback.selectionClick();
        BackendService.trackEvent(entry.event);
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => entry.screen()));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [BhaktiColors.sunriseTop, BhaktiColors.sunriseMid],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.all(8),
              child: entry.asset != null
                  ? Image.asset(entry.asset!, fit: BoxFit.contain)
                  : Icon(entry.icon, color: BhaktiColors.ember, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: AppFonts.mukta(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: BhaktiColors.ink,
                    ),
                  ),
                  Text(
                    entry.subtitle,
                    style: AppFonts.mukta(
                      fontSize: 15,
                      color: BhaktiColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF8A7F74)),
          ],
        ),
      ),
    );
  }
}
