import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/theme.dart';
import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/bhakti_deity.dart';
import 'request_deity_section.dart';
import 'request_deity_sheet.dart';

sealed class LanguagePrayerChoiceResult {
  const LanguagePrayerChoiceResult();
}

class SelectedExistingPrayerChoice extends LanguagePrayerChoiceResult {
  const SelectedExistingPrayerChoice(this.prayer);
  final AartiItem prayer;
}

class ContinueWithDeityOnlyChoice extends LanguagePrayerChoiceResult {
  const ContinueWithDeityOnlyChoice();
}

String _t(
  String lang, {
  required String en,
  required String hi,
  required String mr,
}) => switch (lang) {
  'hi' => hi,
  'mr' => mr,
  _ => en,
};

String preferredLanguageDisplayName(String lang) => switch (lang) {
  'hi' => 'हिंदी',
  'mr' => 'मराठी',
  _ => 'English',
};

/// Shows available prayers with their known (or unspecified) languages and offers
/// the request-aarti action when no verified aarti exists in [lang].
Future<LanguagePrayerChoiceResult?> showLanguagePrayerChoiceSheet(
  BuildContext context, {
  required BhaktiDeity deity,
  required List<AartiItem> choices,
  required String lang,
  required String source,
  bool mandirDarkTheme = false,
}) {
  return showModalBottomSheet<LanguagePrayerChoiceResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final name = deity.localizedName(lang);
      final targetLang = preferredLanguageDisplayName(lang);
      final bg = mandirDarkTheme
          ? const Color(0xFF280B05)
          : MandirTheme.backgroundCream;
      final titleColor = mandirDarkTheme
          ? const Color(0xFFFFE08A)
          : MandirTheme.secondaryMaroon;
      final bodyColor = mandirDarkTheme
          ? const Color(0xCCFFE9B0)
          : MandirTheme.textMuted;
      final cardBg = mandirDarkTheme ? const Color(0xFF3A1206) : Colors.white;
      final cardBorder = mandirDarkTheme
          ? const Color(0x66FFE08A)
          : MandirTheme.cardBorder;
      final itemTitleColor = mandirDarkTheme
          ? const Color(0xFFFFF4D2)
          : MandirTheme.cardTitle;
      final requestBtnBg = mandirDarkTheme
          ? const Color(0xFFFFB300)
          : MandirTheme.secondaryMaroon;
      final requestBtnFg = mandirDarkTheme
          ? const Color(0xFF3A1206)
          : Colors.white;

      return Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.78,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: cardBorder, width: 1.2)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cardBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _t(
                    lang,
                    en: 'No verified $targetLang aarti for $name yet',
                    hi: '$name के लिए सत्यापित $targetLang आरती अभी उपलब्ध नहीं है',
                    mr: '$name साठी प्रमाणित $targetLang आरती अजून उपलब्ध नाही',
                  ),
                  style: GoogleFonts.mukta(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _t(
                    lang,
                    en: 'Choose an available prayer below or request an aarti in your language.',
                    hi: 'नीचे उपलब्ध प्रार्थना चुनें या अपनी भाषा में आरती का अनुरोध करें।',
                    mr: 'खालील उपलब्ध प्रार्थना निवडा किंवा तुमच्या भाषेतील आरतीची विनंती करा.',
                  ),
                  style: GoogleFonts.mukta(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: bodyColor,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: choices.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final item = choices[index];
                      final typeLabel = item.primaryTypeLabel(lang);
                      final langLabel = item.languageLabelOrUnspecified(lang);
                      return Material(
                        key: Key('language-choice-${item.id}'),
                        color: cardBg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: cardBorder),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.of(
                            sheetCtx,
                          ).pop(SelectedExistingPrayerChoice(item)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.localizedTitle(lang),
                                        style: GoogleFonts.mukta(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                          color: itemTitleColor,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          _PillBadge(
                                            label: typeLabel,
                                            bg: titleColor.withValues(
                                              alpha: 0.14,
                                            ),
                                            fg: titleColor,
                                          ),
                                          _PillBadge(
                                            label: langLabel,
                                            bg: bodyColor.withValues(
                                              alpha: 0.14,
                                            ),
                                            fg: bodyColor,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: titleColor,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  key: const Key('language-choice-request-btn'),
                  onPressed: () {
                    final initial = _t(
                      lang,
                      en: '$name (English Aarti)',
                      hi: '$name (हिंदी आरती)',
                      mr: '$name (मराठी आरती)',
                    );
                    showRequestDeitySheet(
                      sheetCtx,
                      lang: lang,
                      initialText: initial,
                      initialKind: DeityRequestKind.aarti,
                      source: source,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: requestBtnBg,
                    foregroundColor: requestBtnFg,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.playlist_add_rounded, size: 20),
                  label: Text(
                    _t(
                      lang,
                      en: 'Request $targetLang Aarti 🙏',
                      hi: '$targetLang आरती का अनुरोध करें 🙏',
                      mr: '$targetLang आरतीची विनंती करा 🙏',
                    ),
                    style: GoogleFonts.mukta(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                TextButton(
                  key: const Key('language-choice-continue-deity'),
                  onPressed: () => Navigator.of(
                    sheetCtx,
                  ).pop(const ContinueWithDeityOnlyChoice()),
                  child: Text(
                    _t(
                      lang,
                      en: 'Continue with $name only',
                      hi: 'केवल $name चुनें',
                      mr: 'फक्त $name निवडा',
                    ),
                    style: GoogleFonts.mukta(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: GoogleFonts.mukta(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: fg,
          height: 1.15,
        ),
      ),
    );
  }
}
