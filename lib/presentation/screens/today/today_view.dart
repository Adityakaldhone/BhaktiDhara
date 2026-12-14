import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tithi_engine/tithi_engine.dart';

import '../../../core/design/bhakti_tokens.dart';
import '../../../core/theme/app_fonts.dart';
import '../../../core/theme/theme.dart';
import '../../../data/datasources/jaap_mantra_catalog.dart';
import '../../../domain/entities/aarti_item.dart';
import '../../../domain/entities/app_remote_config.dart';
import '../../../domain/logic/nitya_puja.dart';
import '../../../domain/logic/sacred_collection_order.dart';
import '../../../domain/logic/today_summary.dart';
import '../../../services/tithi_engine_names.dart';
import '../../providers/aarti_providers.dart';
import '../../providers/akhand_diya_provider.dart';
import '../../providers/greeting_providers.dart';
import '../../providers/jaap_providers.dart';
import '../../providers/locale_provider.dart';
import '../../providers/nitya_onboarding_providers.dart';
import '../../providers/remote_config_provider.dart';
import '../../providers/today_providers.dart';
import '../../widgets/akhand_jyot_bar.dart' show openGarbhagriha;
import '../deferred_screens.dart';

String _t(String lang, String mr, String hi, String en) =>
    lang == 'en' ? en : (lang == 'hi' ? hi : mr);

/// Headings use the bundled Devanagari serif; body text stays Mukta.
TextStyle _heading(double size) => AppFonts.tiroDevanagariMarathi(
  fontSize: size,
  color: BhaktiColors.ink,
  height: 1.3,
);

TextStyle _body(
  double size, {
  FontWeight weight = FontWeight.w500,
  Color color = BhaktiColors.ink,
  double height = 1.3,
}) => AppFonts.mukta(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

void _push(BuildContext context, Widget Function() screen) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen()));
}

/// "शुभ सकाळ" / "Good evening" for the hour of [now].
@visibleForTesting
String timeOfDayGreeting(DateTime now, String lang) {
  final h = now.hour;
  if (h >= 4 && h < 12) return _t(lang, 'शुभ सकाळ', 'सुप्रभात', 'Good morning');
  if (h >= 12 && h < 17) {
    return _t(lang, 'शुभ दुपार', 'शुभ दोपहर', 'Good afternoon');
  }
  if (h >= 17 && h < 21) {
    return _t(lang, 'शुभ संध्या', 'शुभ संध्या', 'Good evening');
  }
  return _t(lang, 'शुभ रात्री', 'शुभ रात्रि', 'Good night');
}

const _monthsMr = [
  'जानेवारी',
  'फेब्रुवारी',
  'मार्च',
  'एप्रिल',
  'मे',
  'जून',
  'जुलै',
  'ऑगस्ट',
  'सप्टेंबर',
  'ऑक्टोबर',
  'नोव्हेंबर',
  'डिसेंबर',
];
const _monthsHi = [
  'जनवरी',
  'फ़रवरी',
  'मार्च',
  'अप्रैल',
  'मई',
  'जून',
  'जुलाई',
  'अगस्त',
  'सितंबर',
  'अक्टूबर',
  'नवंबर',
  'दिसंबर',
];
const _monthsEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "सोमवार · 14 डिसेंबर".
@visibleForTesting
String todayDateLine(DateTime d, String lang) {
  final months = switch (lang) {
    'en' => _monthsEn,
    'hi' => _monthsHi,
    _ => _monthsMr,
  };
  return '${weekdayName(d.weekday, lang)} · ${d.day} ${months[d.month - 1]}';
}

/// Localised deity name from the aarti catalog, falling back to the key.
String _deityName(List<AartiItem> catalog, String key, String lang) {
  for (final item in catalog) {
    if (item.deity == key) {
      final name = switch (lang) {
        'en' => item.deity,
        'hi' => item.deityHi,
        _ => item.deityMr,
      };
      if (name.trim().isNotEmpty) return name;
    }
  }
  return key;
}

String _aartiTitle(AartiItem item, String lang) => switch (lang) {
  'en' => item.title,
  'hi' => item.titleHi.isNotEmpty ? item.titleHi : item.title,
  _ => item.titleMr.isNotEmpty ? item.titleMr : item.title,
};

// ─────────────────────────────────────────────────────────────────────────────
// Header

/// Date, time-of-day greeting and the header buttons passed in [actions].
class TodayHeader extends ConsumerWidget {
  const TodayHeader({super.key, required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final now = DateTime.now();
    // The buttons share the date line and the greeting gets its own line,
    // so a long language label ("Language: English") never squeezes it.
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  todayDateLine(now, lang),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _body(
                    15.5,
                    weight: FontWeight.w600,
                    color: BhaktiColors.inkMuted,
                  ),
                ),
              ),
              // Capped: the language button grows to fill any height it's given.
              SizedBox(
                height: 52,
                child: Row(mainAxisSize: MainAxisSize.min, children: actions),
              ),
            ],
          ),
          Text(
            timeOfDayGreeting(now, lang),
            key: const Key('today-greeting'),
            style: _heading(30),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Body

/// The Today sections in B1 order: sadhana, greeting, today's aarti, the day,
/// festivals and ishta devata. [onShowAllDeities] scrolls to the deity list.
class TodayContent extends ConsumerWidget {
  const TodayContent({super.key, required this.onShowAllDeities});

  final VoidCallback onShowAllDeities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final greetings = ref.watch(greetingsEnabledProvider);
    final showPanchang = ref.watch(
      featureEnabledProvider(AppRemoteConfig.panchang),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SadhanaCard(lang: lang),
          if (greetings) ...[
            const SizedBox(height: 20),
            _GreetingCard(lang: lang),
          ],
          _TodayAartiCard(lang: lang),
          if (showPanchang) TodayDayCard(lang: lang),
          _FestivalsRow(lang: lang),
          const SizedBox(height: 24),
          _IshtaRow(lang: lang, onShowAll: onShowAllDeities),
        ],
      ),
    );
  }
}

// ── Sadhana ──────────────────────────────────────────────────────────────────

class _SadhanaCard extends ConsumerWidget {
  const _SadhanaCard({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sevas = ref.watch(nityaPujaProvider) ?? const <String>{};
    final done = nityaPujaCount(sevas);
    final next = nextNityaStep(sevas);
    final showJaap = ref.watch(featureEnabledProvider(AppRemoteConfig.jaap));
    final jaap = ref.watch(jaapProvider);
    final streak = ref.watch(akhandDiyaProvider)?.streakDays ?? 0;

    void openMandir() => openGarbhagriha(context, ref, source: 'today_sadhana');

    final pujaTile = _RingTile(
      key: const Key('today-nitya-puja'),
      progress: done / nityaPujaSteps,
      color: BhaktiColors.ringPuja,
      center: '$done/$nityaPujaSteps',
      title: _t(lang, 'नित्य पूजा', 'नित्य पूजा', 'Daily puja'),
      subtitle: next == null
          ? _t(lang, 'आजची पूजा पूर्ण', 'आज की पूजा पूर्ण', 'Done for today')
          : '${_t(lang, 'पुढे', 'अगला', 'Next')}: ${nityaStepLabel(next, lang)}',
      onTap: openMandir,
    );

    Widget? jaapTile;
    if (showJaap) {
      final progress = jaap.progress;
      final goal = progress.dailyGoalMalas * 108;
      final count = jaap.todayCount;
      final mantra = JaapMantraCatalog.all
          .where((m) => m.id == progress.mantraId)
          .firstOrNull;
      jaapTile = _RingTile(
        key: const Key('today-naamjap'),
        progress: goal > 0 ? count / goal : 0,
        color: BhaktiColors.deepSaffron,
        center: '$count',
        centerSub: goal > 0 ? '/$goal' : null,
        title: _t(lang, 'नामजप', 'नामजप', 'Naam jaap'),
        subtitle: mantra != null
            ? (mantra.name[lang] ?? mantra.name['mr'] ?? mantra.devanagari)
            : _t(lang, 'मंत्र निवडा', 'मंत्र चुनें', 'Choose a mantra'),
        onTap: () => _push(context, DeferredScreens.jaapCounter),
      );
    }

    return _Surface(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  _t(lang, 'आजची साधना', 'आज की साधना', "Today's sadhana"),
                  style: _heading(23),
                ),
              ),
              if (streak > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      size: 18,
                      color: BhaktiColors.deepSaffron,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      _t(
                        lang,
                        'सलग $streak दिवस',
                        'लगातार $streak दिन',
                        '$streak-day streak',
                      ),
                      style: _body(
                        14.5,
                        weight: FontWeight.w700,
                        color: BhaktiColors.deepSaffron,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: pujaTile),
              if (jaapTile != null) ...[
                const SizedBox(width: 12),
                Expanded(child: jaapTile),
              ],
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              key: const Key('today-continue-puja'),
              onPressed: openMandir,
              style: FilledButton.styleFrom(
                backgroundColor: BhaktiColors.ink,
                foregroundColor: BhaktiColors.surface,
                shape: const StadiumBorder(),
                textStyle: _body(
                  18,
                  weight: FontWeight.w700,
                  color: BhaktiColors.surface,
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 24),
              label: Text(
                next == null
                    ? _t(
                        lang,
                        'मंदिरात जा',
                        'मंदिर में जाएँ',
                        'Go to the Mandir',
                      )
                    : done == 0
                    ? _t(
                        lang,
                        'आजची पूजा सुरू करा',
                        'आज की पूजा शुरू करें',
                        "Start today's puja",
                      )
                    : _t(
                        lang,
                        'पूजा पुढे सुरू करा',
                        'पूजा जारी रखें',
                        'Continue the puja',
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingTile extends StatelessWidget {
  const _RingTile({
    super.key,
    required this.progress,
    required this.color,
    required this.center,
    this.centerSub,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final double progress;
  final Color color;
  final String center;
  final String? centerSub;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BhaktiColors.surfaceWarm,
      borderRadius: BorderRadius.circular(BhaktiRadii.tile),
      child: InkWell(
        borderRadius: BorderRadius.circular(BhaktiRadii.tile),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 14),
          child: Column(
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: CustomPaint(
                  painter: _RingPainter(progress: progress, color: color),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          center,
                          style: _body(
                            22,
                            weight: FontWeight.w800,
                            height: 1.1,
                          ),
                        ),
                        if (centerSub != null)
                          Text(
                            centerSub!,
                            style: _body(
                              12.5,
                              color: BhaktiColors.inkMuted,
                              height: 1.1,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: _body(18, weight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _body(14.5, color: BhaktiColors.inkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    canvas.drawArc(
      arc,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = BhaktiColors.ringTrack,
    );
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0) return;
    // A started ring always shows at least a dot of colour.
    final sweep = math.max(p * math.pi * 2, 0.08);
    canvas.drawArc(
      arc,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}

// ── Greeting ─────────────────────────────────────────────────────────────────

class _GreetingCard extends ConsumerWidget {
  const _GreetingCard({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final festivals =
        ref.watch(todayUpcomingFestivalsProvider).valueOrNull ??
        const <FestivalDate>[];
    final todays = festivals.where((f) => daysUntil(f) == 0).firstOrNull;
    final now = DateTime.now();
    final occasion = todays != null
        ? TithiEngineNames(lang).observance(todays.id, todays.name)
        : '${_t(lang, 'शुभ', 'शुभ', 'Happy')} ${weekdayName(now.weekday, lang)}';
    final deityKey = weekdayWorshippedDeityKeys(now.weekday).first;

    return Material(
      key: const Key('today-greeting-card'),
      borderRadius: BorderRadius.circular(BhaktiRadii.card),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF0DA), Color(0xFFFFD3A6)],
          ),
        ),
        child: InkWell(
          onTap: () => _push(context, DeferredScreens.greetings),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_t(lang, 'शुभेच्छा', 'शुभकामनाएँ', 'Greetings')} · $occasion',
                        style: _body(
                          14,
                          weight: FontWeight.w700,
                          color: BhaktiColors.ember,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _t(
                          lang,
                          'तुमच्या नावाने शुभेच्छा पाठवा',
                          'अपने नाम से शुभकामनाएँ भेजें',
                          'Send greetings with your name',
                        ),
                        style: _heading(20),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: const ShapeDecoration(
                          color: BhaktiColors.send,
                          shape: StadiumBorder(),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.send_rounded,
                              size: 19,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _t(lang, 'पाठवा', 'भेजें', 'Send'),
                              style: _body(
                                17,
                                weight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Transform.rotate(
                  angle: 0.07,
                  child: _GreetingPreview(
                    deityKey: deityKey,
                    caption: occasion,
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

class _GreetingPreview extends StatelessWidget {
  const _GreetingPreview({required this.deityKey, required this.caption});

  final String deityKey;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      height: 142,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [BhaktiColors.festiveMaroon, BhaktiColors.festiveMaroonDeep],
        ),
        border: Border.all(color: BhaktiColors.surface, width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x664A0D0D),
            blurRadius: 18,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            left: 6,
            right: 6,
            top: 6,
            bottom: 22,
            child: Image.asset(
              MandirTheme.getDeityImageAsset(deityKey),
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x004A0D0D), BhaktiColors.festiveMaroonDeep],
                ),
              ),
              child: Text(
                caption,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _body(
                  11.5,
                  weight: FontWeight.w700,
                  color: BhaktiColors.festiveGold,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Today's aarti ────────────────────────────────────────────────────────────

class _TodayAartiCard extends ConsumerWidget {
  const _TodayAartiCard({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(aartiCatalogProvider).valueOrNull;
    if (catalog == null) return const SizedBox.shrink();
    final weekday = DateTime.now().weekday;
    AartiItem? aarti;
    String? deityKey;
    for (final key in weekdayWorshippedDeityKeys(weekday)) {
      final items = catalog.where((a) => a.deity == key).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      if (items.isNotEmpty) {
        aarti = items.first;
        deityKey = key;
        break;
      }
    }
    if (aarti == null || deityKey == null) return const SizedBox.shrink();
    final item = aarti;
    final deityName = _deityName(catalog, deityKey, lang);

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Material(
        key: const Key('today-aarti-card'),
        borderRadius: BorderRadius.circular(BhaktiRadii.hero),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        child: Ink(
          height: 236,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-0.3, -1),
              end: Alignment(0.3, 1),
              colors: [
                BhaktiColors.sunriseTop,
                BhaktiColors.sunriseMid,
                BhaktiColors.sunriseLow,
              ],
              stops: [0, 0.52, 1],
            ),
          ),
          // The card (and the deity) opens this deity's aarti list; only the
          // "आरती करा" button plays the aarti straight away.
          child: InkWell(
            onTap: () => _push(
              context,
              () => DeferredScreens.deityAartiList(deity: item.deity),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: 18,
                  top: 16,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          Color(0xFFFFF6DF),
                          Color(0xB3FFECBE),
                          Color(0x00FFECBE),
                        ],
                        stops: [0, 0.4, 1],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -8,
                  bottom: 0,
                  top: 18,
                  width: 138,
                  child: Image.asset(
                    MandirTheme.getDeityImageAsset(deityKey),
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                Positioned(
                  left: 20,
                  top: 20,
                  bottom: 20,
                  right: 124,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          weekdayDeityHeading(weekday, deityName, lang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _body(
                            13,
                            weight: FontWeight.w700,
                            color: BhaktiColors.ember,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _aartiTitle(item, lang),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _heading(22),
                      ),
                      const Spacer(),
                      Material(
                        key: const Key('today-aarti-play'),
                        color: BhaktiColors.ink,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () =>
                              _push(context, () => DeferredScreens.altar(item)),
                          child: Container(
                            height: 50,
                            padding: const EdgeInsets.fromLTRB(14, 0, 20, 0),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.play_arrow_rounded,
                                  color: BhaktiColors.surface,
                                  size: 24,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    _t(
                                      lang,
                                      'आरती करा',
                                      'आरती करें',
                                      'Play aarti',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _body(
                                      17,
                                      weight: FontWeight.w700,
                                      color: BhaktiColors.surface,
                                    ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── The day ──────────────────────────────────────────────────────────────────

@visibleForTesting
/// Where [now] falls between sunrise (0) and sunset (1). Before sunrise it
/// is 0 and after sunset 1, so the "now" dot rests at the matching end.
double? dayFraction(TodaySummary s, DateTime now) {
  final span = s.sunset.difference(s.sunrise).inSeconds;
  if (span <= 0) return null;
  return (now.difference(s.sunrise).inSeconds / span).clamp(0.0, 1.0);
}

class TodayDayCard extends ConsumerWidget {
  const TodayDayCard({super.key, required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(todaySummaryProvider).valueOrNull;
    if (summary == null) return const SizedBox.shrink();
    final snapshot = ref.watch(todaySnapshotProvider).valueOrNull;
    final tithi = snapshot == null
        ? null
        : TithiEngineNames(
            lang,
          ).tithiLabel(snapshot.currentTithi ?? snapshot.sunriseTithi);
    final hm = DateFormat('HH:mm');
    final span = summary.sunset
        .difference(summary.sunrise)
        .inSeconds
        .toDouble();
    double frac(DateTime t) =>
        (t.difference(summary.sunrise).inSeconds / span).clamp(0.0, 1.0);
    final rahuStart = frac(summary.rahuKaal.$1);
    final rahuEnd = frac(summary.rahuKaal.$2);
    final now = dayFraction(summary, DateTime.now());

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: _Surface(
        key: const Key('today-day-card'),
        onTap: () => _push(context, DeferredScreens.panchang),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _t(lang, 'आजचा दिवस', 'आज का दिन', 'Today'),
                        style: _body(
                          14.5,
                          weight: FontWeight.w600,
                          color: BhaktiColors.inkMuted,
                        ),
                      ),
                      if (tithi != null) Text(tithi, style: _heading(21)),
                    ],
                  ),
                ),
                Text(
                  _t(lang, 'पंचांग', 'पंचांग', 'Panchang'),
                  style: _body(
                    15.5,
                    weight: FontWeight.w700,
                    color: BhaktiColors.saffronText,
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: BhaktiColors.saffronText,
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                return SizedBox(
                  height: 74,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: math.min(rahuStart * w, w - 190),
                        top: 0,
                        child: Text(
                          '${_t(lang, 'राहू काळ', 'राहु काल', 'Rahu Kaal')} '
                          '${hm.format(summary.rahuKaal.$1)}–${hm.format(summary.rahuKaal.$2)}',
                          style: _body(
                            15,
                            weight: FontWeight.w800,
                            color: BhaktiColors.rahu,
                          ),
                        ),
                      ),
                      // Sunrise to sunset, pale gold to deep saffron.
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 30,
                        height: 11,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(Radius.circular(6)),
                            gradient: LinearGradient(
                              colors: [
                                Color(0xFFFFD98A),
                                Color(0xFFF7B565),
                                Color(0xFFE07A45),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Rahu Kaal: a raised, hatched block.
                      Positioned(
                        left: rahuStart * w,
                        width: math.max((rahuEnd - rahuStart) * w, 10),
                        top: 26,
                        height: 19,
                        child: const _RahuBlock(),
                      ),
                      if (now != null) ...[
                        Positioned(
                          left: (now * w - 12).clamp(-4.0, w - 20),
                          top: 23.5,
                          child: const _NowDot(),
                        ),
                        Positioned(
                          left: (now * w - 20).clamp(0.0, w - 40),
                          width: 40,
                          top: 50,
                          child: Text(
                            _t(lang, 'आता', 'अभी', 'Now'),
                            key: const Key('today-now-label'),
                            textAlign: TextAlign.center,
                            style: _body(15, weight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
            Row(
              children: [
                _TimeLabel(
                  label: _t(lang, 'सूर्योदय', 'सूर्योदय', 'Sunrise'),
                  time: hm.format(summary.sunrise),
                ),
                const Spacer(),
                _TimeLabel(
                  label: _t(lang, 'सूर्यास्त', 'सूर्यास्त', 'Sunset'),
                  time: hm.format(summary.sunset),
                  end: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RahuBlock extends StatelessWidget {
  const _RahuBlock();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40A3271B),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: const CustomPaint(painter: _HatchPainter()),
      ),
    );
  }
}

/// Diagonal hatching, the usual mark for an inauspicious span.
class _HatchPainter extends CustomPainter {
  const _HatchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = BhaktiColors.rahu);
    final stripe = Paint()
      ..color = const Color(0xFFC24A3B)
      ..strokeWidth = 4.5;
    const gap = 10.0;
    for (var x = -size.height; x < size.width + size.height; x += gap) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripe,
      );
    }
  }

  @override
  bool shouldRepaint(_HatchPainter old) => false;
}

class _NowDot extends StatelessWidget {
  const _NowDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: BhaktiColors.ink, width: 4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x332B1A12),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
    );
  }
}

class _TimeLabel extends StatelessWidget {
  const _TimeLabel({required this.label, required this.time, this.end = false});

  final String label;
  final String time;
  final bool end;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(label, style: _body(15, color: BhaktiColors.inkMuted)),
        Text(
          time,
          style: _body(
            19,
            weight: FontWeight.w700,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
  }
}

// ── Festivals ────────────────────────────────────────────────────────────────

class _FestivalsRow extends ConsumerWidget {
  const _FestivalsRow({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final festivals =
        ref.watch(todayUpcomingFestivalsProvider).valueOrNull ??
        const <FestivalDate>[];
    if (festivals.isEmpty) return const SizedBox.shrink();
    final names = TithiEngineNames(lang);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _t(lang, 'येणारे सण', 'आने वाले त्योहार', 'Coming up'),
                  style: _heading(22),
                ),
              ),
              TextButton(
                onPressed: () => _push(context, DeferredScreens.calendar),
                style: TextButton.styleFrom(
                  foregroundColor: BhaktiColors.saffronText,
                  minimumSize: const Size(56, 48),
                ),
                child: Text(
                  _t(lang, 'सर्व', 'सभी', 'All'),
                  style: _body(
                    15.5,
                    weight: FontWeight.w700,
                    color: BhaktiColors.saffronText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < festivals.length && i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _FestivalTile(
                      day: festivals[i].date.day,
                      when: daysLeftLabel(daysUntil(festivals[i]), lang),
                      name: names.observance(
                        festivals[i].id,
                        festivals[i].name,
                      ),
                      highlight: daysUntil(festivals[i]) == 0,
                      onTap: () => _push(context, DeferredScreens.calendar),
                    ),
                  ),
                ],
                for (var i = festivals.length; i < 3; i++) ...[
                  const SizedBox(width: 10),
                  const Expanded(child: SizedBox.shrink()),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FestivalTile extends StatelessWidget {
  const _FestivalTile({
    required this.day,
    required this.when,
    required this.name,
    required this.highlight,
    required this.onTap,
  });

  final int day;
  final String when;
  final String name;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = highlight ? Colors.white : BhaktiColors.ink;
    final muted = highlight ? const Color(0xFFFFE1C7) : BhaktiColors.inkMuted;
    return Material(
      color: highlight ? BhaktiColors.saffronFill : BhaktiColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BhaktiRadii.tile),
        side: highlight
            ? BorderSide.none
            : const BorderSide(color: BhaktiColors.hairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(BhaktiRadii.tile),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$day',
                style: _heading(32).copyWith(color: fg, height: 1.2),
              ),
              Text(
                when,
                style: _body(13.5, weight: FontWeight.w700, color: muted),
              ),
              const SizedBox(height: 2),
              Text(
                name,
                style: _body(
                  15.5,
                  weight: FontWeight.w600,
                  color: fg,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Ishta devata ─────────────────────────────────────────────────────────────

class _IshtaRow extends ConsumerWidget {
  const _IshtaRow({required this.lang, required this.onShowAll});

  final String lang;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog =
        ref.watch(aartiCatalogProvider).valueOrNull ?? const <AartiItem>[];
    final ishta = ref.watch(ishtaDevtaProvider);
    final keys = <String>{
      if (ishta != null && ishta.isNotEmpty) ishta,
      weekdayWorshippedDeityKeys(DateTime.now().weekday).first,
    }.take(2).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _t(lang, 'माझे देव', 'मेरे देव', 'My deities'),
          style: _heading(22),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final key in keys) ...[
              Expanded(
                child: _DeityTile(
                  label: _deityName(catalog, key, lang),
                  image: MandirTheme.getDeityImageAsset(key),
                  onTap: () => _push(
                    context,
                    () => DeferredScreens.deityAartiList(deity: key),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: _DeityTile(
                key: const Key('today-all-deities'),
                label: _t(lang, 'सर्व देव', 'सभी देव', 'All deities'),
                onTap: onShowAll,
              ),
            ),
            for (var i = keys.length; i < 2; i++) ...[
              const SizedBox(width: 10),
              const Expanded(child: SizedBox.shrink()),
            ],
          ],
        ),
      ],
    );
  }
}

class _DeityTile extends StatelessWidget {
  const _DeityTile({
    super.key,
    required this.label,
    this.image,
    required this.onTap,
  });

  final String label;
  final String? image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(BhaktiRadii.tile),
      onTap: onTap,
      child: Column(
        children: [
          Container(
            height: 124,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BhaktiRadii.tile),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFE8CC), Color(0xFFF7C389)],
              ),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.bottomCenter,
            child: image != null
                ? Transform.translate(
                    offset: const Offset(0, 22),
                    child: Image.asset(
                      image!,
                      width: 100,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  )
                : const Center(
                    child: Icon(
                      Icons.grid_view_rounded,
                      size: 34,
                      color: BhaktiColors.ember,
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _body(16, weight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// ── Shared surface ───────────────────────────────────────────────────────────

class _Surface extends StatelessWidget {
  const _Surface({
    super.key,
    required this.child,
    required this.padding,
    this.onTap,
    this.shadow = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(BhaktiRadii.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: shadow
            ? const [
                BoxShadow(
                  color: Color(0x33964614),
                  blurRadius: 40,
                  spreadRadius: -24,
                  offset: Offset(0, 20),
                ),
              ]
            : null,
      ),
      child: Material(
        color: BhaktiColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: BhaktiColors.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
