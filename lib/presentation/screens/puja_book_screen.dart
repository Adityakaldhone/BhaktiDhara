import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/theme.dart';
import '../../data/datasources/puja_book/puja_book_catalog.dart';
import '../../domain/entities/puja_book_entry.dart';
import '../../domain/rights/content_rights_policy.dart';
import '../../domain/rights/lyric_fingerprint.dart';
import '../../l10n/app_localizations.dart';
import '../providers/content_rights_provider.dart';
import '../providers/locale_provider.dart';
import 'copyright_report_screen.dart';

String pujaBookPageId(PujaBookEntry entry) => 'puja-book:${entry.id}';

RightsVerdict pujaBookVerdict(ContentRightsPolicy policy, PujaBookEntry entry) {
  final id = pujaBookPageId(entry);
  final original = entry.bodyHi.trim();
  final mr = entry.bodyMr.trim();
  final en = entry.bodyEn.trim();
  return policy.evaluate(
    pageId: id,
    originalDigest: original.isEmpty ? '' : lyricPageDigest([original]),
    linked: {
      if (mr.isNotEmpty) 'mr': lyricPageDigest([mr]),
      if (en.isNotEmpty) 'en': lyricPageDigest([en]),
    },
  );
}

/// Curated BhaktiDhara Puja Vidhi, Vrat & Aarti Library: structured home puja
/// checklists, step-by-step Vidhi, festival guides, Kathas, and classical
/// public-domain Aartis & Chalisas in larger, easy-to-read typography.
class PujaBookScreen extends ConsumerStatefulWidget {
  const PujaBookScreen({super.key});

  @override
  ConsumerState<PujaBookScreen> createState() => _PujaBookScreenState();
}

class _PujaBookScreenState extends ConsumerState<PujaBookScreen> {
  final _searchCtrl = TextEditingController();
  PujaBookKind? _kind;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PujaBookEntry> _filtered(String lang) {
    final q = _query.trim().toLowerCase();
    final items = pujaBookCatalog.where((entry) {
      if (_kind != null && entry.kind != _kind) return false;
      if (q.isEmpty) return true;
      return entry.titleHi.toLowerCase().contains(q) ||
          entry.titleMr.toLowerCase().contains(q) ||
          entry.titleEn.toLowerCase().contains(q) ||
          entry.subtitleFor(lang).toLowerCase().contains(q) ||
          entry.timingFor(lang).toLowerCase().contains(q) ||
          entry.bodyFor(lang).toLowerCase().contains(q);
    }).toList();

    items.sort((a, b) {
      final rank = pujaBookKindOrder
          .indexOf(a.kind)
          .compareTo(pujaBookKindOrder.indexOf(b.kind));
      if (rank != 0) return rank;
      return pujaBookCatalog.indexOf(a).compareTo(pujaBookCatalog.indexOf(b));
    });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lang = ref.watch(localeProvider).languageCode;
    final items = _filtered(lang);

    return Scaffold(
      backgroundColor: MandirTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: MandirTheme.backgroundCream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 66,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: MandirTheme.textDark,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _screenTitle(lang),
              style: GoogleFonts.mukta(
                fontSize: 21.5,
                fontWeight: FontWeight.w700,
                color: MandirTheme.textDark,
                height: 1.1,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              _screenSubtitle(lang),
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              key: const Key('puja-book-search'),
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              style: GoogleFonts.mukta(
                fontSize: 16.5,
                color: MandirTheme.textDark,
              ),
              decoration: InputDecoration(
                hintText: _searchHint(lang),
                hintStyle: GoogleFonts.mukta(
                  fontSize: 16,
                  color: MandirTheme.textMuted,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: MandirTheme.secondaryMaroon,
                  size: 24,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          color: MandirTheme.textMuted,
                        ),
                      ),
                filled: true,
                fillColor: MandirTheme.surfaceWhite,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: MandirTheme.cardBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: MandirTheme.cardBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                    color: MandirTheme.primarySaffron,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              key: const Key('puja-book-chips'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _Chip(
                  label: '${l10n.filterAll} (${pujaBookCatalog.length})',
                  selected: _kind == null,
                  onTap: () => setState(() => _kind = null),
                ),
                const SizedBox(width: 8),
                for (final kind in pujaBookKindOrder) ...[
                  _Chip(
                    key: Key('puja-book-chip-${kind.name}'),
                    label: _kindLabel(kind, lang),
                    selected: _kind == kind,
                    onTap: () => setState(
                      () => _kind = _kind == kind ? null : kind,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.menu_book_outlined,
                            size: 44,
                            color: MandirTheme.textMuted.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _emptyText(lang),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.mukta(
                              fontSize: 17.5,
                              color: MandirTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    key: const Key('puja-book-list'),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => _EntryCard(
                      entry: items[i],
                      lang: lang,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PujaBookReaderScreen(entry: items[i]),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Structured Paddhati & Hymn Reader with interactive Samagri checklist and
/// larger high-contrast devotee typography.
class PujaBookReaderScreen extends ConsumerStatefulWidget {
  const PujaBookReaderScreen({super.key, required this.entry});

  final PujaBookEntry entry;

  @override
  ConsumerState<PujaBookReaderScreen> createState() =>
      _PujaBookReaderScreenState();
}

class _PujaBookReaderScreenState extends ConsumerState<PujaBookReaderScreen> {
  final Set<int> _checkedSamagri = {};
  double _textScale = 1.0;

  void _stepScale(double delta) {
    setState(() {
      _textScale = (_textScale + delta).clamp(0.9, 1.3);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final entry = widget.entry;
    final title = entry.titleFor(lang);
    final subtitle = entry.subtitleFor(lang);
    final timing = entry.timingFor(lang);
    final overview = entry.overviewFor(lang).trim();
    final samagri = entry.samagriFor(lang);
    final steps = entry.stepsFor(lang);
    final mantra = entry.sankalpMantra.trim();
    final guidance = entry.guidanceFor(lang).trim();
    final verdict = pujaBookVerdict(ref.watch(contentRightsProvider), entry);
    final withheld =
        !verdict.pageAvailable ||
        !verdict.lyricsShown ||
        (lang == 'mr' && !verdict.linked('mr')) ||
        (lang == 'en' && !verdict.linked('en'));

    return Scaffold(
      backgroundColor: MandirTheme.backgroundCream,
      appBar: AppBar(
        backgroundColor: MandirTheme.backgroundCream,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: MandirTheme.textDark,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          title,
          style: GoogleFonts.mukta(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: MandirTheme.textDark,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Decrease text size',
            onPressed: _textScale <= 0.91 ? null : () => _stepScale(-0.1),
            icon: Text(
              'A-',
              style: GoogleFonts.mukta(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: MandirTheme.secondaryMaroon,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Increase text size',
            onPressed: _textScale >= 1.29 ? null : () => _stepScale(0.1),
            icon: Text(
              'A+',
              style: GoogleFonts.mukta(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: MandirTheme.primarySaffron,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        key: const Key('puja-book-reader'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF4A1810), Color(0xFF6A2316)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: MandirTheme.goldenAccent.withValues(alpha: 0.45),
              ),
              boxShadow: [
                BoxShadow(
                  color: MandirTheme.secondaryMaroon.withValues(alpha: 0.14),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _KindEmblem(kind: entry.kind, size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: GoogleFonts.mukta(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFFFF8EE),
                              height: 1.15,
                            ),
                          ),
                          if (subtitle.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              style: GoogleFonts.mukta(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFF3D39B),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (timing.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFF3D39B).withValues(alpha: 0.28),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.schedule_rounded,
                            size: 18,
                            color: Color(0xFFF3D39B),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            timing,
                            style: GoogleFonts.mukta(
                              fontSize: 15,
                              height: 1.4,
                              color: const Color(0xFFFFF3DF),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (withheld)
            Container(
              key: const Key('puja-book-text-unavailable'),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: MandirTheme.surfaceWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: MandirTheme.cardBorder),
              ),
              child: Text(
                _withheldMessage(lang),
                style: GoogleFonts.mukta(
                  fontSize: 17,
                  height: 1.55,
                  color: MandirTheme.textMuted,
                ),
              ),
            )
          else ...[
            if (overview.isNotEmpty)
              _SectionCard(
                icon: entry.isStructured
                    ? Icons.auto_stories_rounded
                    : Icons.menu_book_rounded,
                title: entry.isStructured
                    ? _headingSignificance(lang)
                    : _headingText(entry.kind, lang),
                child: SelectableText(
                  overview,
                  style: GoogleFonts.mukta(
                    fontSize: (entry.isStructured ? 18.5 : 19.5) * _textScale,
                    height: 1.68,
                    color: MandirTheme.textDark,
                  ),
                ),
              ),

            if (samagri.isNotEmpty) ...[
              const SizedBox(height: 14),
              _SectionCard(
                icon: Icons.checklist_rounded,
                title:
                    '${_headingSamagri(lang)} (${_checkedSamagri.length}/${samagri.length})',
                child: Column(
                  children: [
                    for (var i = 0; i < samagri.length; i++)
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() {
                          if (!_checkedSamagri.remove(i)) {
                            _checkedSamagri.add(i);
                          }
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  _checkedSamagri.contains(i)
                                      ? Icons.check_circle_rounded
                                      : Icons.radio_button_unchecked_rounded,
                                  size: 22,
                                  color: _checkedSamagri.contains(i)
                                      ? const Color(0xFF2E7D32)
                                      : MandirTheme.primarySaffron,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  samagri[i],
                                  style: GoogleFonts.mukta(
                                    fontSize: 17 * _textScale,
                                    height: 1.45,
                                    color: _checkedSamagri.contains(i)
                                        ? MandirTheme.textMuted
                                        : MandirTheme.textDark,
                                    decoration: _checkedSamagri.contains(i)
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            if (steps.isNotEmpty) ...[
              const SizedBox(height: 14),
              _SectionCard(
                icon: Icons.format_list_numbered_rounded,
                title: _headingSteps(lang),
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            margin: const EdgeInsets.only(top: 2),
                            decoration: const BoxDecoration(
                              color: MandirTheme.primarySaffron,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${i + 1}',
                              style: GoogleFonts.mukta(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: SelectableText(
                              steps[i],
                              style: GoogleFonts.mukta(
                                fontSize: 17.5 * _textScale,
                                height: 1.52,
                                color: MandirTheme.textDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (i < steps.length - 1) const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ],

            if (mantra.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF5E4),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: MandirTheme.goldenAccent.withValues(alpha: 0.65),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.spa_rounded,
                          size: 20,
                          color: MandirTheme.secondaryMaroon,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _headingMantra(lang),
                          style: GoogleFonts.mukta(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: MandirTheme.secondaryMaroon,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      mantra,
                      style: GoogleFonts.mukta(
                        fontSize: 19 * _textScale,
                        fontWeight: FontWeight.w700,
                        height: 1.52,
                        color: const Color(0xFF4A1810),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (guidance.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F7F2),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFC5DAC2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 20,
                          color: Color(0xFF2E5D34),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _headingGuidance(lang),
                          style: GoogleFonts.mukta(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF2E5D34),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    SelectableText(
                      guidance,
                      style: GoogleFonts.mukta(
                        fontSize: 16.5 * _textScale,
                        height: 1.55,
                        color: const Color(0xFF223324),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],

          const SizedBox(height: 16),
          CopyrightReportLink(
            pageId: pujaBookPageId(entry),
            pageTitle: title,
            color: MandirTheme.textMuted,
          ),
        ],
      ),
    );
  }
}

class _KindEmblem extends StatelessWidget {
  const _KindEmblem({required this.kind, required this.size});

  final PujaBookKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (icon, grad) = switch (kind) {
      PujaBookKind.vrat => (
        Icons.self_improvement_rounded,
        const [Color(0xFFD84315), Color(0xFF8E2408)],
      ),
      PujaBookKind.tyohar => (
        Icons.celebration_rounded,
        const [Color(0xFFE65100), Color(0xFFB71C1C)],
      ),
      PujaBookKind.aarti => (
        Icons.local_fire_department_rounded,
        const [Color(0xFFC58B25), Color(0xFF8D550B)],
      ),
      PujaBookKind.chalisa => (
        Icons.auto_stories_rounded,
        const [Color(0xFF7B1E1E), Color(0xFF4A1010)],
      ),
      PujaBookKind.mantra => (
        Icons.spa_rounded,
        const [Color(0xFF2E6B47), Color(0xFF19422A)],
      ),
      PujaBookKind.katha => (
        Icons.menu_book_rounded,
        const [Color(0xFF6A1B9A), Color(0xFF410E62)],
      ),
    };

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: grad,
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Icon(icon, color: const Color(0xFFFFF8EE), size: size * 0.52),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: MandirTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MandirTheme.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: MandirTheme.primarySaffron),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.mukta(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    color: MandirTheme.secondaryMaroon,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          child,
        ],
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.entry,
    required this.lang,
    required this.onTap,
  });

  final PujaBookEntry entry;
  final String lang;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = entry.subtitleFor(lang);
    final samagriCount = entry.samagriFor(lang).length;
    final stepsCount = entry.stepsFor(lang).length;

    return Material(
      color: MandirTheme.surfaceWhite,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('puja-book-item-${entry.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: MandirTheme.cardBorder),
          ),
          child: Row(
            children: [
              _KindEmblem(kind: entry.kind, size: 50),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _KindPill(label: _kindLabel(entry.kind, lang)),
                        if (samagriCount > 0 || stepsCount > 0) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _metaTag(samagriCount, stepsCount, lang),
                              style: GoogleFonts.mukta(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: MandirTheme.textMuted,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      entry.titleFor(lang),
                      style: GoogleFonts.mukta(
                        fontSize: 18.5,
                        fontWeight: FontWeight.w700,
                        color: MandirTheme.textDark,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: GoogleFonts.mukta(
                          fontSize: 14.5,
                          color: MandirTheme.textMuted,
                          height: 1.24,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 24,
                color: MandirTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? MandirTheme.primarySaffron
              : MandirTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected
                ? MandirTheme.primarySaffron
                : MandirTheme.cardBorder,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.mukta(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : MandirTheme.textDark,
            ),
          ),
        ),
      ),
    );
  }
}

class _KindPill extends StatelessWidget {
  const _KindPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1E2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: GoogleFonts.mukta(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: MandirTheme.secondaryMaroon,
        ),
      ),
    );
  }
}

String _screenTitle(String lang) => switch (lang) {
  'mr' => 'पूजा विधी, व्रत व आरती',
  'hi' => 'पूजा विधि, व्रत व आरती',
  _ => 'Puja Vidhi, Vrat & Aarti',
};

String _screenSubtitle(String lang) => switch (lang) {
  'mr' => 'साहित्य यादी, पायरी-पायरीने विधी आणि पावन स्तोत्रे',
  'hi' => 'सामग्री सूची, क्रमबद्ध विधि एवं पावन स्तोत्र',
  _ => 'Samagri checklists, step-by-step Vidhi & prayers',
};

String _searchHint(String lang) => switch (lang) {
  'mr' => 'व्रत, सण, आरती किंवा मंत्र शोधा...',
  'hi' => 'व्रत, त्योहार, आरती या मंत्र खोजें...',
  _ => 'Search vrat, festival, aarti or mantra...',
};

String _emptyText(String lang) => switch (lang) {
  'mr' => 'शोधलेल्या नावाने माहिती उपलब्ध नाही.',
  'hi' => 'खोजे गए विषय पर कोई सामग्री नहीं मिली।',
  _ => 'No Puja Vidhi guides match your search.',
};

String _withheldMessage(String lang) => switch (lang) {
  'mr' => 'हा मजकूर हक्क तपासणीसाठी तात्पुरता उपलब्ध नाही.',
  'hi' => 'यह पाठ अधिकार समीक्षा के लिए अस्थायी रूप से रोका गया है।',
  _ => 'This text is temporarily withheld pending rights review.',
};

String _metaTag(int samagri, int steps, String lang) {
  if (lang == 'mr') return '• $samagri साहित्य • $steps पायऱ्या';
  if (lang == 'hi') return '• $samagri सामग्री • $steps चरण';
  return '• $samagri items • $steps steps';
}

String _headingSignificance(String lang) => switch (lang) {
  'mr' => 'महत्त्व व पार्श्वभूमी',
  'hi' => 'महत्व एवं पृष्ठभूमि',
  _ => 'Significance & Context',
};

String _headingText(PujaBookKind kind, String lang) {
  if (kind == PujaBookKind.katha) {
    return switch (lang) {
      'mr' => 'संपूर्ण कथा सार',
      'hi' => 'पावन कथा प्रसंग',
      _ => 'Story & Moral Insight',
    };
  }
  return switch (lang) {
    'mr' => 'मूळ पाठ व भावार्थ',
    'hi' => 'मूल पाठ एवं भावार्थ',
    _ => 'Sacred Verses & Meaning',
  };
}

String _headingSamagri(String lang) => switch (lang) {
  'mr' => 'पूजा साहित्य यादी (टिक करा)',
  'hi' => 'पूजा सामग्री सूची',
  _ => 'Pooja Samagri Checklist',
};

String _headingSteps(String lang) => switch (lang) {
  'mr' => 'पायरी-पायरीने पूजा विधी',
  'hi' => 'क्रमबद्ध पूजा विधि',
  _ => 'Step-by-Step Vidhi',
};

String _headingMantra(String lang) => switch (lang) {
  'mr' => 'मुख्य संकल्प / ध्यान मंत्र',
  'hi' => 'प्रमुख संकल्प / ध्यान मंत्र',
  _ => 'Key Sankalp / Prayer',
};

String _headingGuidance(String lang) => switch (lang) {
  'mr' => 'गृहस्थ नियम व पर्यावरण सूचना',
  'hi' => 'गृहस्थ नियम व सुरक्षा सुझाव',
  _ => 'Household & Eco-Mindful Note',
};

String _kindLabel(PujaBookKind kind, String lang) {
  if (lang == 'en') {
    return switch (kind) {
      PujaBookKind.aarti => 'Aarti',
      PujaBookKind.vrat => 'Nitya & Vrat',
      PujaBookKind.tyohar => 'Festival',
      PujaBookKind.chalisa => 'Chalisa & Stotra',
      PujaBookKind.mantra => 'Vedic Mantra',
      PujaBookKind.katha => 'Katha',
    };
  }
  return switch (kind) {
    PujaBookKind.aarti => 'आरती',
    PujaBookKind.vrat => 'नित्य व व्रत',
    PujaBookKind.tyohar => lang == 'mr' ? 'सण व उत्सव' : 'पर्व व त्योहार',
    PujaBookKind.chalisa => 'चालीसा व स्तोत्र',
    PujaBookKind.mantra => 'मंत्र',
    PujaBookKind.katha => 'कथा',
  };
}
