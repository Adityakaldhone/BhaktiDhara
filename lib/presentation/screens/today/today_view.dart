import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tithi_engine/tithi_engine.dart';

import '../../../core/design/bhakti_glyphs.dart';
import '../../../core/design/bhakti_tokens.dart';
import '../../../core/theme/app_fonts.dart';
import '../../../core/theme/theme.dart';
import '../../../domain/entities/aarti_item.dart';
import '../../../domain/entities/app_remote_config.dart';
import '../../../domain/logic/nitya_puja.dart';
import '../../../domain/logic/sacred_collection_order.dart';
import '../../../domain/logic/today_summary.dart';
import '../../../services/tithi_engine_names.dart';
import '../../providers/aarti_providers.dart';
import '../../providers/greeting_providers.dart';
import '../../providers/jaap_providers.dart';
import '../../providers/locale_provider.dart';
import '../../providers/media_feed_providers.dart';
import '../../../domain/entities/media_feed.dart';
import '../../providers/nitya_onboarding_providers.dart';
import '../../providers/remote_config_provider.dart';
import '../../providers/today_providers.dart';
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

/// The Today sections: today's aarti; नामजप and राशीभविष्य; पूजा विधी and
/// आरती संग्रह; पंचांग; then the greeting, festivals and ishta devata.
/// [onShowAllDeities] opens the Aarti tab.
class TodayContent extends ConsumerWidget {
  const TodayContent({super.key, required this.onShowAllDeities});

  final VoidCallback onShowAllDeities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final greetings = ref.watch(greetingsEnabledProvider);
    bool on(String flag) => ref.watch(featureEnabledProvider(flag));
    final showPanchang = on(AppRemoteConfig.panchang);
    final showJaap = on(AppRemoteConfig.jaap);
    final showRashi = on(AppRemoteConfig.horoscope);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Today's aarti, then the cards, then the rest of the day.
          _TodayAartiCard(lang: lang),
          const SizedBox(height: 16),
          _WallpaperCard(lang: lang),
          _TilePair([
            if (showJaap) _NaamjapCard(lang: lang),
            if (showRashi) _RashiCard(lang: lang),
          ]),
          const SizedBox(height: 12),
          _TilePair([
            _PujaVidhiCard(lang: lang),
            _AartiCollectionCard(lang: lang, onOpen: onShowAllDeities),
          ]),
          if (showPanchang) ...[
            const SizedBox(height: 12),
            _PanchangCard(lang: lang),
          ],
          if (greetings) ...[
            const SizedBox(height: 24),
            _GreetingCard(lang: lang),
          ],
          _FestivalsRow(lang: lang),
          const SizedBox(height: 24),
          _IshtaRow(lang: lang, onShowAll: onShowAllDeities),
        ],
      ),
    );
  }
}

// ── Today's cards ────────────────────────────────────────────────────────────

/// The categories whose covers fan out on Today's wallpaper card: Radha,
/// Shiva and Krishna (back left, back right, front centre), by catalog key.
/// A deity without a visible category is filled in from the others, so the
/// card never shows a gap.
@visibleForTesting
List<WallpaperCategory> wallpaperCardCategories(WallpaperCatalog catalog) {
  const featured = ['Radha', 'Lord Shiva', 'Lord Krishna'];
  final withCover = [for (final c in catalog.categories) if (c.cover != null) c];
  final picked = <WallpaperCategory>[];
  for (final key in featured) {
    final match = withCover.where((c) => c.deityKey == key && !picked.contains(c));
    if (match.isNotEmpty) picked.add(match.first);
  }
  for (final c in withCover) {
    if (picked.length >= 3) break;
    if (!picked.contains(c)) picked.insert(0, c);
  }
  return picked;
}

/// "देवांचे वॉलपेपर": opens the deity grid. Shown only when the admin has
/// switched wallpapers on and at least one category has wallpapers.
class _WallpaperCard extends ConsumerWidget {
  const _WallpaperCard({required this.lang});

  final String lang;

  static const _fan = [(-10.0, 0.0, 14.0), (10.0, 70.0, 14.0), (0.0, 34.0, 4.0)];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(wallpapersEnabledProvider)) return const SizedBox.shrink();
    final catalog = ref.watch(wallpaperCatalogProvider).valueOrNull;
    if (catalog == null || catalog.isEmpty) return const SizedBox.shrink();
    final shown = wallpaperCardCategories(catalog);
    // Named in reading order: left, front, right.
    final named = shown.length == 3 ? [shown[0], shown[2], shown[1]] : shown;
    final names = [for (final c in named) c.name(lang)];
    final more = catalog.categories.length - names.length;
    final line = more > 0
        ? '${names.join(', ')} ${_t(lang, 'व $more देवता', 'और $more देवता', 'and $more more')}'
        : names.join(', ');
    final title = _t(lang, 'देवांचे वॉलपेपर', 'देवताओं के वॉलपेपर', 'Deity wallpapers');
    final faces = [for (final c in shown) c.cover!];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        label: '$title, $line',
        excludeSemantics: true,
        child: Material(
          color: BhaktiColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BhaktiRadii.card),
            side: const BorderSide(color: BhaktiColors.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('today-wallpapers'),
            onTap: () => _push(context, () => DeferredScreens.wallpapers(source: 'today')),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.wallpaper_rounded, size: 17, color: BhaktiColors.deepSaffron),
                            const SizedBox(width: 6),
                            Text(
                              _t(lang, 'वॉलपेपर', 'वॉलपेपर', 'Wallpapers'),
                              style: _body(14, weight: FontWeight.w800, color: BhaktiColors.deepSaffron),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(title, style: _heading(21)),
                        const SizedBox(height: 2),
                        Text(line, style: _body(15, color: BhaktiColors.inkMuted, height: 1.35)),
                        const SizedBox(height: 10),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: BhaktiColors.ink,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                            child: Text(
                              _t(lang, 'पाहा', 'देखें', 'View'),
                              style: _body(15, weight: FontWeight.w700, color: BhaktiColors.surface),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 136,
                    height: 130,
                    child: Stack(
                      children: [
                        for (var i = 0; i < faces.length; i++)
                          Positioned(
                            left: _fan[3 - faces.length + i].$2,
                            top: _fan[3 - faces.length + i].$3,
                            child: Transform.rotate(
                              angle: _fan[3 - faces.length + i].$1 * math.pi / 180,
                              child: Container(
                                width: 64,
                                height: 112,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: BhaktiColors.surface, width: 3),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x55501E0A), blurRadius: 18, offset: Offset(0, 10), spreadRadius: -10),
                                  ],
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: CachedNetworkImage(
                                  imageUrl: faces[i].thumbUrl,
                                  fit: BoxFit.cover,
                                  memCacheWidth: 200,
                                  placeholder: (_, _) => const ColoredBox(color: BhaktiColors.surfaceWarm),
                                  errorWidget: (_, _, _) => const ColoredBox(color: BhaktiColors.surfaceWarm),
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
      ),
    );
  }
}

const _naamInk = Color(0xFF7B1E1E);
const _rashiInk = Color(0xFF9A6A12);
const _vidhiInk = Color(0xFF8A5A0E);
const _panchangInk = Color(0xFF2E6B4F);
const _gold = Color(0xFFF2B33D);
const _flame = Color(0xFFE8591E);
const _softInk = Color(0xFF4A3B33);

/// A card on the Today grid: a soft tint, a hairline in a deeper tint, and a
/// glyph and title along the top.
class _TodayTile extends StatelessWidget {
  const _TodayTile({
    super.key,
    required this.background,
    required this.border,
    required this.glyph,
    required this.glyphColor,
    this.glyphTone,
    this.glyphFilled = false,
    required this.title,
    required this.semantics,
    required this.onTap,
    required this.child,
  });

  final Color background;
  final Color border;
  final BhaktiGlyphKind glyph;
  final Color glyphColor;
  final Color? glyphTone;
  final bool glyphFilled;
  final String title;
  final String semantics;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(30);
    return Semantics(
      button: true,
      label: semantics,
      excludeSemantics: true,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    BhaktiGlyph(
                      glyph,
                      size: 26,
                      color: glyphColor,
                      tone: glyphTone,
                      filled: glyphFilled,
                    ),
                    const SizedBox(width: 8),
                    // Large enough to read at a glance; a long title (English
                    // "Aarti collection") shrinks to fit instead of cutting off.
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          title,
                          maxLines: 1,
                          style: _body(21, weight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Two cards side by side at the same height; one alone takes the row.
/// Each card is as tall as its content needs, so a card's own footer can sit
/// at its bottom edge.
class _TilePair extends StatelessWidget {
  const _TilePair(this.tiles);

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    if (tiles.length == 1) return IntrinsicHeight(child: tiles.first);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: tiles[0]),
          const SizedBox(width: 12),
          Expanded(child: tiles[1]),
        ],
      ),
    );
  }
}

/// A short call to action at the foot of a card.
Widget _cta(String text, Color color) => Text(
  '$text ›',
  textAlign: TextAlign.center,
  style: _body(16, weight: FontWeight.w700, color: color),
);

class _NaamjapCard extends ConsumerWidget {
  const _NaamjapCard({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jaap = ref.watch(jaapProvider);
    final goal = math.max(1, jaap.progress.dailyGoalMalas) * 108;
    final count = jaap.todayCount;
    final done = count >= goal;
    final title = _t(lang, 'नामजप', 'नामजप', 'Naam jaap');
    final action = done
        ? _t(lang, 'आजचा जप पूर्ण', 'आज का जप पूरा', 'Done for today')
        : count > 0
        ? _t(lang, 'जप पुढे करा', 'जप जारी रखें', 'Carry on')
        : _t(lang, 'माळ सुरू करा', 'माला शुरू करें', 'Start the mala');
    return _TodayTile(
      key: const Key('today-shortcut-naamjap'),
      background: const Color(0xFFFFF4F1),
      border: const Color(0xFFF1DCD6),
      glyph: BhaktiGlyphKind.mala,
      glyphColor: _naamInk,
      title: title,
      semantics: '$title, $count / $goal, $action',
      onTap: () => _push(context, DeferredScreens.jaapCounter),
      child: Column(
        children: [
          SizedBox.square(
            dimension: 84,
            child: CustomPaint(
              painter: _RingPainter(
                progress: count / goal,
                color: _naamInk,
                track: const Color(0xFFF3DCD8),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$count',
                      style: _body(24, weight: FontWeight.w800, height: 1.1)
                          .copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                    Text(
                      '/ $goal',
                      style: _body(14, color: BhaktiColors.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _cta(action, _naamInk),
        ],
      ),
    );
  }
}

/// Points to the horoscope without naming a rashi: the app has no rashi of
/// the devotee's own until they pick one there, and showing मेष by default
/// reads as if it were theirs.
class _RashiCard extends StatelessWidget {
  const _RashiCard({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context) {
    final title = _t(lang, 'राशीभविष्य', 'राशिफल', 'Horoscope');
    final line = _t(
      lang,
      'तुमची रास निवडा व आजचे भविष्य वाचा',
      'अपनी राशि चुनें और आज का राशिफल पढ़ें',
      "Pick your sign and read today's forecast",
    );
    return _TodayTile(
      key: const Key('today-shortcut-rashi'),
      background: const Color(0xFFFFF8EA),
      border: const Color(0xFFF1E2C2),
      glyph: BhaktiGlyphKind.rashi,
      glyphColor: _rashiInk,
      glyphTone: _gold,
      title: title,
      semantics: '$title, $line',
      onTap: () => _push(context, DeferredScreens.horoscope),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t(lang, '12 राशी', '12 राशियाँ', '12 signs'),
            style: _body(20, weight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(line, style: _body(16, color: _softInk, height: 1.3)),
          const Spacer(),
          const SizedBox(height: 8),
          _cta(_t(lang, 'भविष्य पाहा', 'राशिफल देखें', 'Read'), _rashiInk),
        ],
      ),
    );
  }
}

/// Today's nitya puja in the Mandir, step by step: what is done and what is
/// next. Opens the Puja Vidhi book, which explains each step.
class _PujaVidhiCard extends ConsumerWidget {
  const _PujaVidhiCard({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sevas = ref.watch(nityaPujaProvider) ?? const <String>{};
    final done = completedNityaSteps(sevas).toSet();
    final next = nextNityaStep(sevas);
    final steps = NityaStep.values;
    // Three steps around the next one: the last two done and the next.
    final nextIndex = next == null ? steps.length : steps.indexOf(next);
    final start = (nextIndex - 2).clamp(0, steps.length - 3);
    final shown = steps.sublist(start, start + 3);
    final title = _t(lang, 'पूजा विधी', 'पूजा विधि', 'Puja vidhi');
    final status = next == null
        ? _t(lang, 'आजची पूजा पूर्ण', 'आज की पूजा पूर्ण', 'Puja done today')
        : '${_t(lang, 'आजची पूजा', 'आज की पूजा', "Today's puja")} · '
              '${done.length} / $nityaPujaSteps';
    return _TodayTile(
      key: const Key('today-shortcut-puja-vidhi'),
      background: const Color(0xFFFFF8EA),
      border: const Color(0xFFF1E2C2),
      glyph: BhaktiGlyphKind.kalash,
      glyphColor: _vidhiInk,
      glyphTone: _flame,
      glyphFilled: true,
      title: title,
      semantics:
          '$title, $status, '
          '${next == null ? '' : nityaStepLabel(next, lang)}',
      onTap: () => _push(context, DeferredScreens.pujaBook),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            status,
            style: _body(15, weight: FontWeight.w700, color: _vidhiInk),
          ),
          const SizedBox(height: 6),
          for (final step in shown) ...[
            _CheckRow(
              label: nityaStepLabel(step, lang),
              done: done.contains(step),
            ),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.done});

  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? BhaktiColors.success : null,
            border: done
                ? null
                : Border.all(color: const Color(0xFFD2B48C), width: 2.5),
          ),
          child: done
              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
              : null,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _body(
              16,
              weight: FontWeight.w600,
              color: done ? BhaktiColors.success : BhaktiColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _AartiCollectionCard extends StatelessWidget {
  const _AartiCollectionCard({required this.lang, required this.onOpen});

  final String lang;
  final VoidCallback onOpen;

  static const _faces = ['Lord Ganesha', 'Lord Shiva', 'Lord Krishna'];

  @override
  Widget build(BuildContext context) {
    final title = _t(lang, 'आरती संग्रह', 'आरती संग्रह', 'Aarti collection');
    final line = _t(
      lang,
      'सर्व देवांच्या आरत्या',
      'सभी देवताओं की आरतियाँ',
      'Aartis of every deity',
    );
    return _TodayTile(
      key: const Key('today-shortcut-aarti'),
      background: const Color(0xFFFFF4EC),
      border: const Color(0xFFF4DCCB),
      glyph: BhaktiGlyphKind.aarti,
      glyphColor: BhaktiColors.saffronText,
      glyphFilled: true,
      title: title,
      semantics: '$title, $line',
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 46,
            child: Stack(
              children: [
                for (var i = 0; i < _faces.length; i++)
                  Positioned(
                    left: i * 30.0,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFFFE2C4),
                        border: Border.all(
                          color: const Color(0xFFFFF4EC),
                          width: 3,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: OverflowBox(
                        maxHeight: 70,
                        alignment: Alignment.topCenter,
                        child: Image.asset(
                          MandirTheme.getDeityImageAsset(_faces[i]),
                          height: 70,
                          fit: BoxFit.fitHeight,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(line, style: _body(16, color: _softInk, height: 1.3)),
          const Spacer(),
          const SizedBox(height: 8),
          _cta(_t(lang, 'उघडा', 'खोलें', 'Open'), BhaktiColors.saffronText),
        ],
      ),
    );
  }
}

/// Rebuilds its child once a minute, for countdowns.
class _MinuteTick extends StatefulWidget {
  const _MinuteTick({required this.builder});

  final WidgetBuilder builder;

  @override
  State<_MinuteTick> createState() => _MinuteTickState();
}

class _MinuteTickState extends State<_MinuteTick> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    // Line up with the start of the next minute, then tick every minute.
    _timer = Timer(Duration(seconds: 60 - now.second), () {
      if (!mounted) return;
      setState(() {});
      _timer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() {});
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// "राहू काळ · 17 मिनिटे बाकी" while it runs, its hours before and after.
@visibleForTesting
String rahuKaalStatus((DateTime, DateTime) rahu, DateTime now, String lang) {
  final hm = DateFormat('HH:mm');
  final name = _t(lang, 'राहू काळ', 'राहु काल', 'Rahu Kaal');
  final span = '${hm.format(rahu.$1)}–${hm.format(rahu.$2)}';
  if (now.isBefore(rahu.$1)) return '$name $span';
  if (!now.isBefore(rahu.$2)) {
    return '$name ${_t(lang, 'संपला', 'समाप्त', 'over')} · $span';
  }
  // Whole minutes, rounded up: 30 seconds left still reads as 1 minute.
  final left = (rahu.$2.difference(now).inSeconds + 59) ~/ 60;
  final h = left ~/ 60, m = left % 60;
  final parts = [
    if (h > 0) '$h ${_t(lang, 'तास', 'घंटे', 'h')}',
    if (m > 0 || h == 0) '$m ${_t(lang, 'मिनिटे', 'मिनट', 'min')}',
  ].join(' ');
  return '$name · $parts ${_t(lang, 'बाकी', 'बाकी', 'left')}';
}

class _PanchangCard extends ConsumerWidget {
  const _PanchangCard({required this.lang});

  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(todaySummaryProvider).valueOrNull;
    final snapshot = ref.watch(todaySnapshotProvider).valueOrNull;
    final info = snapshot == null
        ? null
        : (snapshot.currentTithi ?? snapshot.sunriseTithi);
    final tithi = info == null ? null : TithiEngineNames(lang).tithiLabel(info);
    final title = _t(lang, 'पंचांग', 'पंचांग', 'Panchang');
    final hm = DateFormat('HH:mm');

    return Semantics(
      key: const Key('today-shortcut-panchang'),
      button: true,
      label: [title, ?tithi].join(', '),
      child: Material(
        color: const Color(0xFFF1F7F3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: const BorderSide(color: Color(0xFFD5E8DC)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _push(context, DeferredScreens.panchang),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (info != null) ...[
                      _MoonPhase(tithiNumber: info.tithiNumber),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const BhaktiGlyph(
                                BhaktiGlyphKind.panchang,
                                size: 20,
                                color: _panchangInk,
                                tone: _gold,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                title,
                                style: _body(
                                  16,
                                  weight: FontWeight.w700,
                                  color: _panchangInk,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            tithi ??
                                _t(
                                  lang,
                                  'आजची तिथी व मुहूर्त',
                                  'आज की तिथि व मुहूर्त',
                                  "Today's tithi & muhurat",
                                ),
                            style: _heading(22),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 28,
                      color: _panchangInk,
                    ),
                  ],
                ),
                if (summary != null) ...[
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: _MinuteTick(
                      builder: (context) => _DayBar(
                        summary: summary,
                        status: rahuKaalStatus(
                          summary.rahuKaal,
                          DateTime.now(),
                          lang,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Row(
                      children: [
                        _InlineTime(
                          label: _t(lang, 'सूर्योदय', 'सूर्योदय', 'Sunrise'),
                          time: hm.format(summary.sunrise),
                        ),
                        const Spacer(),
                        _InlineTime(
                          label: _t(lang, 'सूर्यास्त', 'सूर्यास्त', 'Sunset'),
                          time: hm.format(summary.sunset),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sunrise to sunset as a bar, with Rahu Kaal hatched and a dot for now.
class _DayBar extends StatelessWidget {
  const _DayBar({required this.summary, required this.status});

  final TodaySummary summary;
  final String status;

  @override
  Widget build(BuildContext context) {
    final span = summary.sunset.difference(summary.sunrise).inSeconds;
    double frac(DateTime t) => span <= 0
        ? 0
        : (t.difference(summary.sunrise).inSeconds / span).clamp(0.0, 1.0);
    final rahuStart = frac(summary.rahuKaal.$1);
    final rahuEnd = frac(summary.rahuKaal.$2);
    final now = dayFraction(summary, DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          status,
          key: const Key('today-rahu-status'),
          textAlign: TextAlign.center,
          style: _body(16, weight: FontWeight.w700, color: BhaktiColors.rahu),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            return SizedBox(
              height: 24,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Positioned(
                    left: 0,
                    right: 0,
                    top: 6,
                    height: 12,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.all(Radius.circular(6)),
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFFFFD27A),
                            Color(0xFFFFB25C),
                            Color(0xFFE9733A),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: rahuStart * w,
                    width: math.max((rahuEnd - rahuStart) * w, 10),
                    top: 3,
                    height: 18,
                    child: const _RahuBlock(),
                  ),
                  if (now != null)
                    Positioned(
                      left: (now * w - 12).clamp(-4.0, w - 20),
                      top: 0,
                      child: const _NowDot(),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _InlineTime extends StatelessWidget {
  const _InlineTime({required this.label, required this.time});

  final String label;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$label '),
          TextSpan(
            text: time,
            style: _body(
              17,
              weight: FontWeight.w800,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
      style: _body(16, color: BhaktiColors.inkMuted),
    );
  }
}

/// Tonight's moon for [tithiNumber] (1–30): waxing through Shukla paksha,
/// full at Purnima (15), waning through Krishna paksha to Amavasya (30).
class _MoonPhase extends StatelessWidget {
  const _MoonPhase({required this.tithiNumber});

  final int tithiNumber;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size.square(64),
        painter: _MoonPainter(tithiNumber),
      ),
    );
  }
}

class _MoonPainter extends CustomPainter {
  _MoonPainter(this.tithiNumber);

  final int tithiNumber;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF2F3A5C));
    // Phase angle at the middle of the tithi: 0 new, π full.
    final phase = ((tithiNumber.clamp(1, 30) - .5) * 12) * math.pi / 180;
    final lit = (1 - math.cos(phase)) / 2;
    if (lit <= .01) return;
    final waxing = tithiNumber <= 15;
    // The lit limb is a half disc; the terminator is a half ellipse whose
    // width runs from r (crescent) through 0 (half) to r again (gibbous).
    final t = (1 - 2 * lit).abs() * r;
    final rect = Rect.fromCircle(center: c, radius: r);
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..arcTo(rect, -math.pi / 2, waxing ? math.pi : -math.pi, false);
    final ellipse = Rect.fromCenter(center: c, width: t * 2, height: r * 2);
    final gibbous = lit > .5;
    // Back from the bottom to the top along the terminator.
    final sweep = (waxing == gibbous) ? math.pi : -math.pi;
    path.arcTo(ellipse, math.pi / 2, sweep, false);
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFF3D0));
  }

  @override
  bool shouldRepaint(_MoonPainter old) => old.tithiNumber != tithiNumber;
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * p,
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
                          15,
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
                        style: _heading(21).copyWith(height: 1.4),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 48,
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
                  14,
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
    final duration = item.durationText.trim();

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(BhaktiRadii.hero),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80C45A1E),
            blurRadius: 48,
            spreadRadius: -28,
            offset: Offset(0, 28),
          ),
        ],
      ),
      child: Material(
        key: const Key('today-aarti-card'),
        borderRadius: BorderRadius.circular(BhaktiRadii.hero),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          height: 252,
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.56, -0.4),
              radius: 1.05,
              colors: [Color(0xFFFFE7BD), Color(0xFFFBB874), Color(0xFFE0743A)],
              stops: [0, 0.45, 1],
            ),
          ),
          // The card opens this deity's aarti list; the pill plays it.
          child: InkWell(
            onTap: () => _push(
              context,
              () => DeferredScreens.deityAartiList(deity: item.deity),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: 0,
                  bottom: 0,
                  height: 232,
                  width: 168,
                  child: Image.asset(
                    MandirTheme.getDeityImageAsset(deityKey),
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomRight,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                Positioned(
                  left: 20,
                  top: 20,
                  right: 150,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_t(lang, 'आजची आरती', 'आज की आरती', "Today's aarti")}'
                        ' · ${weekdayName(weekday, lang)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _body(
                          15,
                          weight: FontWeight.w700,
                          color: const Color(0xFF6E2409),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _aartiTitle(item, lang),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: _heading(27).copyWith(height: 1.35),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 16,
                  child: Material(
                    key: const Key('today-aarti-play'),
                    color: const Color(0xE0FFFCF6),
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    elevation: 0,
                    child: InkWell(
                      onTap: () =>
                          _push(context, () => DeferredScreens.altar(item)),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: const BoxDecoration(
                                color: BhaktiColors.ink,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                size: 32,
                                color: BhaktiColors.surface,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _t(
                                    lang,
                                    'ऐका व सोबत गा',
                                    'सुनें और साथ गाएँ',
                                    'Listen & sing along',
                                  ),
                                  style: _body(18, weight: FontWeight.w700),
                                ),
                                if (duration.isNotEmpty)
                                  Text(
                                    duration,
                                    style: _body(
                                      15,
                                      color: BhaktiColors.inkMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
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
                  style: _heading(23),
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
    final accent = highlight
        ? const Color(0xFFFFE1C7)
        : BhaktiColors.saffronText;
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
                style: _heading(30).copyWith(color: fg, height: 1.25),
              ),
              Text(
                when,
                style: _body(15, weight: FontWeight.w700, color: accent),
              ),
              const SizedBox(height: 2),
              Text(
                name,
                style: _body(
                  17,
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
          style: _heading(23),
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
            style: _body(17, weight: FontWeight.w700),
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
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(BhaktiRadii.card);
    return Material(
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
    );
  }
}
