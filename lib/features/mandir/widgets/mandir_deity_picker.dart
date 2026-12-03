import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/motion.dart';
import '../../../core/theme/theme.dart';
import '../../../domain/entities/aarti_item.dart';
import '../../../domain/entities/bhakti_deity.dart';
import '../../../domain/logic/deity_picker_sections.dart';
import '../../../domain/logic/ishta_devta.dart';
import '../../../presentation/providers/aarti_favorites_provider.dart';
import '../../../presentation/providers/aarti_providers.dart';
import '../../../presentation/providers/akhand_diya_provider.dart';
import '../../../presentation/providers/bhakti_darshan_providers.dart';
import '../../../presentation/providers/locale_provider.dart';
import '../../../presentation/providers/nitya_onboarding_providers.dart';
import '../../../presentation/widgets/bhakti/deity_cutout_image.dart';
import '../../../presentation/widgets/language_prayer_choice_sheet.dart';
import '../../../presentation/widgets/request_deity_sheet.dart';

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

/// Lets the devotee seat a different Ishta Devta in the Garbhagriha.
/// Resolves to the chosen deity and its main prayer (if published), or null if dismissed.
Future<(BhaktiDeity, AartiItem?)?> showMandirDeityPicker(BuildContext context) {
  return showModalBottomSheet<(BhaktiDeity, AartiItem?)>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    builder: (_) => const _DeityPickerSheet(),
  );
}

class _DeityPickerSheet extends ConsumerStatefulWidget {
  const _DeityPickerSheet();

  @override
  ConsumerState<_DeityPickerSheet> createState() => _DeityPickerSheetState();
}

class _DeityPickerSheetState extends ConsumerState<_DeityPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final current = ref.watch(jyotDeityProvider);
    final savedIshtaKey = ref.watch(ishtaDevtaProvider);
    final allDeities = ref.watch(allBhaktiDeitiesProvider);
    final catalog = ref.watch(aartiCatalogProvider).valueOrNull;
    final savedPrayerIds = ref.watch(aartiFavoritesProvider);
    final cleanQuery = _searchQuery.trim();

    final orderedDeities = cleanQuery.isEmpty
        ? moveMatchingFirst(
            ishtaDeities(allDeities),
            (d) =>
                d.key == current.key ||
                (savedIshtaKey != null && d.matches(savedIshtaKey)),
          )
        : searchIshtaDeities(
            deities: allDeities,
            query: cleanQuery,
            catalog: catalog ?? const [],
            savedIshtaKey: savedIshtaKey,
          );

    final options = <DefaultPrayerResolution>[
      for (final deity in orderedDeities)
        resolveDefaultPrayerFor(
          deity,
          catalog ?? const [],
          preferredLanguage: lang,
          savedPrayerIds: savedPrayerIds,
        ),
    ];

    final mediaSize = MediaQuery.sizeOf(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxAvailable = math.max(300.0, mediaSize.height - keyboardInset - 32);
    final height = math.min(mediaSize.height * 0.80, maxAvailable);
    return Padding(
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              MandirTheme.surfaceWhite,
              MandirTheme.backgroundCream,
              Color(0xFFF6EAD0),
            ],
            stops: [0.0, 0.52, 1.0],
          ),
          border: Border(
            top: BorderSide(
              color: MandirTheme.goldenAccent.withValues(alpha: 0.55),
              width: 1.4,
            ),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x3D2E1409),
              blurRadius: 28,
              offset: Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: MandirTheme.goldenAccent.withValues(alpha: 0.40),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: [Color(0xFFFFF8E8), MandirTheme.imageSurface],
                        ),
                        border: Border.all(
                          color: MandirTheme.goldenAccent.withValues(
                            alpha: 0.55,
                          ),
                          width: 1.1,
                        ),
                      ),
                      child: const Icon(
                        Icons.temple_hindu_rounded,
                        color: MandirTheme.secondaryMaroon,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _t(
                              lang,
                              en: 'Choose your Ishta Devta',
                              hi: 'अपने इष्ट देव चुनें',
                              mr: 'तुमचे इष्ट दैवत निवडा',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.mukta(
                              fontSize: 20,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: MandirTheme.secondaryMaroon,
                            ),
                          ),
                          Text(
                            _t(
                              lang,
                              en: 'They will be seated in your Mandir',
                              hi: 'वे आपके मंदिर में विराजमान होंगे',
                              mr: 'ते तुमच्या मंदिरात विराजमान होतील',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.mukta(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: MandirTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: MandirTheme.cardBackground,
                      shape: const CircleBorder(
                        side: BorderSide(color: MandirTheme.cardBorder),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).pop(null),
                        child: const SizedBox(
                          width: 34,
                          height: 34,
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: MandirTheme.textDark,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      MandirTheme.goldenAccent.withValues(alpha: 0.0),
                      MandirTheme.goldenAccent.withValues(alpha: 0.45),
                      MandirTheme.goldenAccent.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  height: 46,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _searchQuery.isNotEmpty
                          ? MandirTheme.goldenAccent
                          : MandirTheme.cardBorder,
                      width: 1.2,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0D3E2723),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: MandirTheme.primarySaffron,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: GoogleFonts.mukta(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: MandirTheme.textDark,
                          ),
                          cursorColor: MandirTheme.primarySaffron,
                          decoration: InputDecoration(
                            hintText: _t(
                              lang,
                              en: 'Search deity...',
                              hi: 'देवता खोजें...',
                              mr: 'दैवत शोधा...',
                            ),
                            hintStyle: GoogleFonts.mukta(
                              fontSize: 14.5,
                              color: MandirTheme.textMuted,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                          ),
                          onChanged: (v) => setState(() => _searchQuery = v),
                        ),
                      ),
                      if (_searchQuery.isNotEmpty)
                        GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: MandirTheme.chipBackground,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              color: MandirTheme.secondaryMaroon,
                              size: 14,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: allDeities.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                          color: MandirTheme.primarySaffron,
                        ),
                      )
                    : options.isEmpty
                    ? _EmptySearch(
                        lang: lang,
                        query: cleanQuery,
                        onRequest: () => showRequestDeitySheet(
                          context,
                          lang: lang,
                          initialText: cleanQuery,
                          source: 'mandir_deity_picker',
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 0.74,
                            ),
                        itemCount: options.length,
                        itemBuilder: (context, i) {
                          final resolution = options[i];
                          final selected = resolution.deity.key == current.key;
                          return _DeityCard(
                            deity: resolution.deity,
                            lang: lang,
                            selected: selected,
                            onTap: () async {
                              HapticFeedback.selectionClick();
                              if (selected) {
                                Navigator.of(context).pop(null);
                                return;
                              }
                              if (!resolution.needsLanguageChoice) {
                                Navigator.of(context).pop((
                                  resolution.deity,
                                  resolution.resolvedPrayer,
                                ));
                                return;
                              }
                              final chosen =
                                  await showLanguagePrayerChoiceSheet(
                                    context,
                                    deity: resolution.deity,
                                    choices: resolution.availableChoices,
                                    lang: lang,
                                    source: 'mandir_deity_picker',
                                    mandirDarkTheme: false,
                                  );
                              if (!context.mounted || chosen == null) return;
                              final AartiItem? selectedPrayer =
                                  switch (chosen) {
                                    SelectedExistingPrayerChoice(
                                      :final prayer,
                                    ) =>
                                      prayer,
                                    ContinueWithDeityOnlyChoice() => null,
                                  };
                              Navigator.of(
                                context,
                              ).pop((resolution.deity, selectedPrayer));
                            },
                          );
                        },
                      ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(
                  color: MandirTheme.surfaceWhite,
                  border: Border(
                    top: BorderSide(color: MandirTheme.cardBorder),
                  ),
                ),
                child: Material(
                  color: MandirTheme.chipBackground,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: MandirTheme.goldenAccent.withValues(alpha: 0.45),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => showRequestDeitySheet(
                      context,
                      lang: lang,
                      initialText: cleanQuery,
                      source: 'mandir_deity_picker',
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.add_circle_outline_rounded,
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.mukta(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: MandirTheme.secondaryMaroon,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: MandirTheme.secondaryMaroon,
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
    );
  }
}

class _EmptySearch extends StatelessWidget {
  const _EmptySearch({
    required this.lang,
    required this.query,
    required this.onRequest,
  });

  final String lang;
  final String query;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: MandirTheme.primarySaffron.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.temple_hindu_rounded,
                size: 34,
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
              style: GoogleFonts.mukta(
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: MandirTheme.secondaryMaroon,
              ),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: onRequest,
              style: ElevatedButton.styleFrom(
                backgroundColor: MandirTheme.secondaryMaroon,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: Text(
                _t(
                  lang,
                  en: 'Request "$query" 🙏',
                  hi: '"$query" जोड़ने का अनुरोध करें 🙏',
                  mr: '"$query" जोडण्याची विनंती करा 🙏',
                ),
                style: GoogleFonts.mukta(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeityCard extends StatelessWidget {
  const _DeityCard({
    required this.deity,
    required this.lang,
    required this.selected,
    required this.onTap,
  });

  final BhaktiDeity deity;
  final String lang;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      selected: selected,
      label: deity.localizedName(lang),
      excludeSemantics: true,
      child: Material(
        key: Key('mandir-deity-${deity.key}'),
        color: selected ? const Color(0xFFFFF1D6) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected
                ? MandirTheme.primarySaffron
                : MandirTheme.cardBorder,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        elevation: selected ? 3 : 1,
        shadowColor: selected
            ? MandirTheme.primarySaffron.withValues(alpha: 0.25)
            : const Color(0x187B301E),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppMotion.state,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 7),
            child: Stack(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: selected
                                  ? const [Color(0xFFFFF8E8), Color(0xFFF6D696)]
                                  : const [
                                      Color(0xFFFFFBF2),
                                      MandirTheme.imageSurface,
                                    ],
                            ),
                            border: Border.all(
                              color: selected
                                  ? MandirTheme.primarySaffron
                                  : MandirTheme.cardMandala,
                              width: selected ? 1.6 : 1.1,
                            ),
                          ),
                          child: ClipOval(
                            child: DeityPortraitImage(
                              imageAsset: deity.imageAsset,
                              imageUrl: deity.imageUrl,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              cacheWidth: 200,
                              errorBuilder: (_, _, _) => const Center(
                                child: Icon(
                                  Icons.temple_hindu_rounded,
                                  color: MandirTheme.secondaryMaroon,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      deity.localizedName(lang),
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.mukta(
                        fontSize: 13,
                        height: 1.12,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w700,
                        color: selected
                            ? MandirTheme.secondaryMaroon
                            : MandirTheme.textDark,
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: MandirTheme.primarySaffron,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _t(
                            lang,
                            en: 'Seated',
                            hi: 'विराजमान',
                            mr: 'विराजमान',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.mukta(
                            fontSize: 9.5,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (selected)
                  const Positioned(
                    top: 0,
                    right: 0,
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: MandirTheme.primarySaffron,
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
