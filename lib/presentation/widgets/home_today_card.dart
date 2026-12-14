import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_fonts.dart';
import '../../core/theme/theme.dart';
import '../../domain/entities/bhakti_deity.dart';
import '../../domain/logic/today_summary.dart';
import '../../services/backend_service.dart';
import '../../services/tithi_engine_names.dart';
import '../providers/bhakti_darshan_providers.dart';
import '../providers/locale_provider.dart';
import '../providers/today_providers.dart';
import '../screens/deferred_screens.dart';
import 'bhakti/deity_cutout_image.dart';

String _t(String lang, {required String en, required String hi, required String mr}) =>
    switch (lang) {
      'en' => en,
      'mr' => mr,
      _ => hi,
    };

String _clock(DateTime t, String lang) =>
    DateFormat(lang == 'en' ? 'h:mm a' : 'h:mm').format(t);

String _range((DateTime, DateTime) r, String lang) =>
    '${_clock(r.$1, lang)}–${_clock(r.$2, lang)}';

void _open(BuildContext context, String event, Widget Function() builder) {
  HapticFeedback.selectionClick();
  BackendService.trackEvent(event);
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => builder()));
}

/// Home "Today" card: the weekday's deity, sunrise and sunset, the day's
/// auspicious window and Rahu Kaal, then a countdown to the next festivals.
/// Everything is computed offline, so it shows instantly.
class HomeTodayCard extends ConsumerWidget {
  const HomeTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final summary = ref.watch(todaySummaryProvider).valueOrNull;
    if (summary == null) return const SizedBox.shrink();

    final deity = ref
        .watch(allBhaktiDeitiesProvider)
        .where((d) => d.matches(summary.deityKey))
        .firstOrNull;
    final deityName = deity?.localizedName(lang) ?? summary.deityKey;

    return Padding(
      key: const Key('home-today-card'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFE3CC), Color(0xFFFFF6EA)],
          ),
          border: Border.all(color: MandirTheme.cardBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DayHeader(summary: summary, deity: deity, deityName: deityName, lang: lang),
            _Timings(summary: summary, lang: lang),
            _FullPanchangLink(lang: lang),
            const Divider(height: 1, thickness: 1, color: Color(0xFFF3E2CC)),
            _FestivalCountdown(lang: lang),
          ],
        ),
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.summary,
    required this.deity,
    required this.deityName,
    required this.lang,
  });

  final TodaySummary summary;
  final BhaktiDeity? deity;
  final String deityName;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final d = deity;
    return InkWell(
      key: const Key('home-today-deity'),
      onTap: d == null
          ? null
          : () => _open(
              context,
              'home_today_deity',
              () => DeferredScreens.deityAartiList(deity: d.key),
            ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    weekdayDeityHeading(summary.date.weekday, deityName, lang),
                    style: AppFonts.mukta(
                      fontSize: 19,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: MandirTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        _t(lang, en: 'Today’s aarti', hi: 'आज की आरती', mr: 'आजची आरती'),
                        style: AppFonts.mukta(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: MandirTheme.primarySaffron,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: MandirTheme.primarySaffron,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_t(lang, en: 'Sunrise', hi: 'सूर्योदय', mr: 'सूर्योदय')} '
                    '${_clock(summary.sunrise, lang)} · '
                    '${_t(lang, en: 'Sunset', hi: 'सूर्यास्त', mr: 'सूर्यास्त')} '
                    '${_clock(summary.sunset, lang)}',
                    style: AppFonts.mukta(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: MandirTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (d != null)
              SizedBox(
                width: 64,
                height: 72,
                child: DeityPortraitImage(
                  imageAsset: d.imageAsset,
                  imageUrl: d.imageUrl,
                  height: 72,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Timings extends StatelessWidget {
  const _Timings({required this.summary, required this.lang});

  final TodaySummary summary;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final rahu = summary.rahuStateAt(DateTime.now());
    final rahuLabel = switch (rahu) {
      RahuState.now => _t(lang, en: 'Rahu Kaal now', hi: 'अभी राहु काल', mr: 'आता राहुकाळ'),
      _ => _t(lang, en: 'Avoid: Rahu Kaal', hi: 'बचें: राहु काल', mr: 'टाळा: राहुकाळ'),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: _Window(
              key: const Key('home-today-shubh'),
              dot: const Color(0xFF2E7D32),
              label: _t(lang, en: 'Shubh muhurat', hi: 'शुभ समय', mr: 'शुभ वेळ'),
              value: _range(summary.shubh, lang),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Window(
              key: const Key('home-today-rahu'),
              dot: const Color(0xFFC62828),
              label: rahuLabel,
              value: _range(summary.rahuKaal, lang),
              faded: rahu == RahuState.over,
            ),
          ),
        ],
      ),
    );
  }
}

class _Window extends StatelessWidget {
  const _Window({
    super.key,
    required this.dot,
    required this.label,
    required this.value,
    this.faded = false,
  });

  final Color dot;
  final String label;
  final String value;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: faded ? 0.55 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.mukta(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: MandirTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: AppFonts.mukta(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: MandirTheme.textDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _FullPanchangLink extends StatelessWidget {
  const _FullPanchangLink({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('home-today-panchang'),
      onTap: () => _open(context, 'home_today_panchang', DeferredScreens.panchang),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 12, 10),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded, size: 16, color: MandirTheme.primarySaffron),
            const SizedBox(width: 6),
            Text(
              _t(lang, en: 'Full Panchang', hi: 'पूरा पंचांग', mr: 'संपूर्ण पंचांग'),
              style: AppFonts.mukta(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: MandirTheme.primarySaffron,
              ),
            ),
            const Spacer(),
            Text(
              _t(lang, en: 'Tithi, Nakshatra', hi: 'तिथि, नक्षत्र', mr: 'तिथी, नक्षत्र'),
              style: AppFonts.mukta(fontSize: 13.5, color: MandirTheme.textMuted),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: MandirTheme.textMuted),
          ],
        ),
      ),
    );
  }
}

class _FestivalCountdown extends ConsumerWidget {
  const _FestivalCountdown({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final festivals = ref.watch(todayUpcomingFestivalsProvider).valueOrNull ?? const [];
    if (festivals.isEmpty) return const SizedBox.shrink();
    final names = TithiEngineNames(lang);
    return Container(
      color: Colors.white.withValues(alpha: 0.6),
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                _t(lang, en: 'Upcoming festivals', hi: 'आने वाले त्योहार', mr: 'येणारे सण'),
                style: AppFonts.mukta(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: MandirTheme.textDark,
                ),
              ),
              const Spacer(),
              InkWell(
                key: const Key('home-today-all-festivals'),
                onTap: () => _open(context, 'home_today_calendar', DeferredScreens.calendar),
                child: Row(
                  children: [
                    Text(
                      _t(lang, en: 'All', hi: 'सभी त्योहार', mr: 'सर्व सण'),
                      style: AppFonts.mukta(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: MandirTheme.primarySaffron,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: MandirTheme.primarySaffron),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final f in festivals)
            _FestivalRow(
              key: Key('home-today-festival-${f.id}'),
              name: names.observance(f.id, f.name),
              date: DateFormat('EEE, d MMM', lang == 'en' ? 'en' : lang).format(f.date),
              days: daysUntil(f),
              lang: lang,
            ),
        ],
      ),
    );
  }
}

class _FestivalRow extends StatelessWidget {
  const _FestivalRow({
    super.key,
    required this.name,
    required this.date,
    required this.days,
    required this.lang,
  });

  final String name;
  final String date;
  final int days;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final soon = days <= 1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.mukta(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: MandirTheme.textDark,
                  ),
                ),
                Text(
                  date,
                  style: AppFonts.mukta(fontSize: 13, color: MandirTheme.textMuted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: soon ? MandirTheme.primarySaffron : MandirTheme.chipBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              daysLeftLabel(days, lang),
              style: AppFonts.mukta(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: soon ? Colors.white : MandirTheme.chipText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
