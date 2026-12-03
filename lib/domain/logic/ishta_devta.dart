import '../../data/datasources/bhakti_deity_catalog.dart';
import '../entities/aarti_item.dart';
import '../entities/bhakti_deity.dart';

/// SharedPreferences key holding the chosen [BhaktiDeity.key].
const kIshtaPrefsKey = 'ishta_devta_key';

/// Most-chosen deities, shown first on the Ishta Devta picker; every other
/// deity follows in catalog order.
const kIshtaDeityKeys = [
  'Lord Ganesha',
  'Goddess Tuljabhavani',
  'Khatu Shyam',
  'Radha',
  'Banke Bihari',
  'Lord Shiva',
  'Lord Hanuman',
  'Lord Vitthal',
  'Lord Jyotiba',
  'Lord Bhairavnath',
  'Goddess Durga',
  'Lord Krishna',
  'Lord Rama',
  'Sai Baba',
  'Goddess Lakshmi',
  'Swami Samarth',
  'Lord Datta',
];

List<BhaktiDeity> ishtaDeities([List<BhaktiDeity> deities = kBhaktiDeities]) =>
    [
      for (final key in kIshtaDeityKeys) ...deities.where((d) => d.key == key),
      ...deities.where((d) => !kIshtaDeityKeys.contains(d.key)),
    ];

/// The deity saved as Ishta Devta, or Shri Ganesh when none was picked.
BhaktiDeity ishtaOrDefault(
  String? key, [
  List<BhaktiDeity> deities = kBhaktiDeities,
]) => deities.firstWhere(
  (d) => d.key == key,
  orElse: () => deities.firstWhere((d) => d.key == kIshtaDeityKeys.first),
);

/// Returns true for legacy synthetic fallback IDs created by earlier versions.
bool isSyntheticFallbackPrayerId(String? id) =>
    id != null && id.startsWith('smaran_');

/// All genuine catalog items belonging to [deity].
List<AartiItem> itemsForDeity(BhaktiDeity deity, List<AartiItem> catalog) =>
    catalog.where((i) => deity.matches(i.deity)).toList();

/// Result of resolving the default prayer for a [deity].
class DefaultPrayerResolution {
  final BhaktiDeity deity;
  final List<AartiItem> availableChoices;
  final AartiItem? explicitSaved;
  final AartiItem? preferredAarti;
  final String? preferredLanguage;

  const DefaultPrayerResolution({
    required this.deity,
    required this.availableChoices,
    this.explicitSaved,
    this.preferredAarti,
    this.preferredLanguage,
  });

  /// The auto-resolved prayer when an explicit user pin or a verified
  /// preferred-language aarti exists; `null` otherwise.
  AartiItem? get resolvedPrayer => explicitSaved ?? preferredAarti;

  bool get hasExplicitSaved => explicitSaved != null;

  /// True when items exist for [deity] in other/unspecified languages, but no
  /// explicit user pin and no verified preferred-language aarti were found.
  bool get needsLanguageChoice =>
      explicitSaved == null &&
      preferredAarti == null &&
      availableChoices.isNotEmpty;
}

/// Resolves the default prayer for [deity]:
/// 1. Keep any explicitly saved prayer in [savedPrayerIds] ahead of defaults.
/// 2. When [preferredLanguage] is specified, pick the first verified aarti in
///    that language — never silently falling back to an unverified or
///    different-language item.
/// 3. When [preferredLanguage] is omitted (`null`), fall back to the first
///    aarti or first genuine devotional item for legacy untargeted callers.
DefaultPrayerResolution resolveDefaultPrayerFor(
  BhaktiDeity deity,
  List<AartiItem> catalog, {
  String? preferredLanguage,
  List<String> savedPrayerIds = const [],
}) {
  final items = itemsForDeity(deity, catalog);
  if (items.isEmpty) {
    return DefaultPrayerResolution(
      deity: deity,
      availableChoices: const [],
      preferredLanguage: preferredLanguage,
    );
  }

  AartiItem? explicitSaved;
  for (final savedId in savedPrayerIds) {
    if (isSyntheticFallbackPrayerId(savedId)) continue;
    for (final item in items) {
      if (item.id == savedId) {
        explicitSaved = item;
        break;
      }
    }
    if (explicitSaved != null) break;
  }

  final lang = preferredLanguage?.trim().toLowerCase();
  AartiItem? preferredAarti;
  if (lang == null || lang.isEmpty) {
    preferredAarti = items.firstWhere(
      (i) => i.tags.any((t) => t.toLowerCase() == 'aarti'),
      orElse: () =>
          items.firstWhere((i) => i.isAarti, orElse: () => items.first),
    );
  } else {
    for (final item in items) {
      if (item.isAarti && item.language.trim().toLowerCase() == lang) {
        preferredAarti = item;
        break;
      }
    }
  }

  return DefaultPrayerResolution(
    deity: deity,
    availableChoices: items,
    explicitSaved: explicitSaved,
    preferredAarti: preferredAarti,
    preferredLanguage: preferredLanguage,
  );
}

/// Moves the first item satisfying [matches] to index 0 while preserving the
/// relative order of all other items and never duplicating or fabricating entries.
List<T> moveMatchingFirst<T>(List<T> items, bool Function(T item) matches) {
  final idx = items.indexWhere(matches);
  if (idx <= 0) return items;
  return <T>[items[idx], ...items.sublist(0, idx), ...items.sublist(idx + 1)];
}

/// The primary published prayer opened for [deity] after it is picked:
/// prioritizes any explicitly saved prayer in [savedPrayerIds], then a
/// verified aarti matching [preferredLanguage] (when given), or `null` when
/// no verified match exists yet.
AartiItem? mainAartiFor(
  BhaktiDeity deity,
  List<AartiItem> catalog, {
  String? preferredLanguage,
  List<String> savedPrayerIds = const [],
}) => resolveDefaultPrayerFor(
  deity,
  catalog,
  preferredLanguage: preferredLanguage,
  savedPrayerIds: savedPrayerIds,
).resolvedPrayer;
