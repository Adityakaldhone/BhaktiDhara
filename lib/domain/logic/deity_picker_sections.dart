import '../entities/aarti_item.dart';
import '../entities/bhakti_deity.dart';
import 'indian_states.dart';
import 'ishta_devta.dart';

/// Resolved browse sections for the state-first Ishta Devta picker.
class IshtaBrowseSections {
  const IshtaBrowseSections({
    required this.savedIshta,
    required this.popularInState,
    required this.commonAcrossIndia,
    required this.nearbyStates,
    required this.browseAll,
  });

  final BhaktiDeity? savedIshta;
  final List<BhaktiDeity> popularInState;
  final List<BhaktiDeity> commonAcrossIndia;
  final List<BhaktiDeity> nearbyStates;
  final List<BhaktiDeity> browseAll;

  bool get isEmpty =>
      savedIshta == null &&
      popularInState.isEmpty &&
      commonAcrossIndia.isEmpty &&
      nearbyStates.isEmpty &&
      browseAll.isEmpty;
}

/// Resolves state codes for [deity], combining explicit [BhaktiDeity.states]
/// with legacy regional catalog ID prefix fallback (`guj_`, `rj_`, `uk_`).
List<String> effectiveStatesForDeity(
  BhaktiDeity deity,
  List<AartiItem> catalog,
) {
  final out = <String>{
    for (final s in deity.states)
      if (normalizeIndianStateCode(s) case final code?) code,
  };
  if (out.isEmpty) {
    for (final item in catalog) {
      if (!deity.matches(item.deity)) continue;
      if (item.id.startsWith('guj_')) {
        out.add('GJ');
      } else if (item.id.startsWith('rj_')) {
        out.add('RJ');
      } else if (item.id.startsWith('uk_')) {
        out.add('UK');
      }
    }
  }
  return out.toList(growable: false);
}

/// Preserves admin-pinned [BhaktiDeity.sortOrder] items first, followed by
/// existing curated [ishtaDeities] ordering for unpinned profiles.
List<BhaktiDeity> orderDeitiesForPicker(List<BhaktiDeity> deities) {
  final adminPinned =
      deities.where((d) => d.sortOrder != BhaktiDeity.unsetSortOrder).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  final pinnedKeys = adminPinned.map((d) => d.key).toSet();
  final unpinnedCurated = ishtaDeities(
    deities.where((d) => !pinnedKeys.contains(d.key)).toList(),
  );
  return [...adminPinned, ...unpinnedCurated];
}

/// Builds deduplicated browse sections in required priority:
/// - Saved Ishta pinned first for returning users (if [prioritizeSavedIshta])
/// - Section 1: Popular in [preferredState] (when state is known)
/// - Section 2: Common deities across India
/// - Section 3: Deities from neighbouring states (when state is known)
/// - Section 4: Remaining deities across all states, saints & local/family deities
IshtaBrowseSections buildIshtaBrowseSections({
  required List<BhaktiDeity> deities,
  required List<AartiItem> catalog,
  required String? preferredState,
  String? savedIshtaKey,
  bool prioritizeSavedIshta = false,
  BhaktiDeityCategory? activeCategory,
  String? browseStateFilter,
}) {
  final ordered = orderDeitiesForPicker(deities);
  final seenKeys = <String>{};
  final normalizedState = normalizeIndianStateCode(preferredState);
  final neighbors = neighborStateCodes(normalizedState).toSet();
  final filterState = normalizeIndianStateCode(browseStateFilter);

  BhaktiDeity? savedDeity;
  if (prioritizeSavedIshta &&
      savedIshtaKey != null &&
      savedIshtaKey.trim().isNotEmpty) {
    final trimmed = savedIshtaKey.trim();
    var idx = ordered.indexWhere((d) => d.key == trimmed);
    if (idx == -1) {
      idx = ordered.indexWhere((d) => d.matches(trimmed));
    }
    if (idx != -1 && seenKeys.add(ordered[idx].key)) {
      savedDeity = ordered[idx];
    }
  }

  // If the user explicitly narrowed the Browse section by category or state,
  // still show top sections cleanly when unfiltered, and filter Browse All below.
  final popular = <BhaktiDeity>[];
  final common = <BhaktiDeity>[];
  final nearby = <BhaktiDeity>[];

  final filteringBrowse = activeCategory != null || filterState != null;

  if (!filteringBrowse) {
    if (normalizedState != null) {
      for (final d in ordered) {
        if (seenKeys.contains(d.key)) continue;
        final dStates = effectiveStatesForDeity(d, catalog);
        if (dStates.contains(normalizedState) && seenKeys.add(d.key)) {
          popular.add(d);
        }
      }
    }

    for (final d in ordered) {
      if (seenKeys.contains(d.key)) continue;
      if (d.commonAcrossIndia && seenKeys.add(d.key)) {
        common.add(d);
      }
    }

    if (normalizedState != null && neighbors.isNotEmpty) {
      for (final d in ordered) {
        if (seenKeys.contains(d.key)) continue;
        final dStates = effectiveStatesForDeity(d, catalog);
        if (dStates.any(neighbors.contains) && seenKeys.add(d.key)) {
          nearby.add(d);
        }
      }
    }
  }

  final browseAll = <BhaktiDeity>[];
  for (final d in ordered) {
    if (seenKeys.contains(d.key)) continue;
    if (activeCategory != null &&
        !d.devotionalCategories.contains(activeCategory)) {
      continue;
    }
    if (filterState != null &&
        !effectiveStatesForDeity(d, catalog).contains(filterState)) {
      continue;
    }
    if (seenKeys.add(d.key)) {
      browseAll.add(d);
    }
  }

  return IshtaBrowseSections(
    savedIshta: savedDeity,
    popularInState: popular,
    commonAcrossIndia: common,
    nearbyStates: nearby,
    browseAll: browseAll,
  );
}

/// Searches the entire deity catalogue across localized names, canonical keys,
/// aliases, village/shrine search terms, category labels, and linked prayers.
///
/// Exact and stronger lexical matches ALWAYS beat regional preference.
List<BhaktiDeity> searchIshtaDeities({
  required List<BhaktiDeity> deities,
  required String query,
  List<AartiItem> catalog = const [],
  String? preferredState,
  String? savedIshtaKey,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return orderDeitiesForPicker(deities);

  final ordered = orderDeitiesForPicker(deities);
  final normalizedState = normalizeIndianStateCode(preferredState);
  final neighbors = neighborStateCodes(normalizedState).toSet();

  final scored =
      <(BhaktiDeity deity, int score, int regionTieBreak, int baseIndex)>[];

  for (var i = 0; i < ordered.length; i++) {
    final d = ordered[i];
    final primaryFields = <String>[
      d.key,
      d.nameEn,
      d.nameHi,
      d.nameMr,
      if (d.shrineEn.isNotEmpty) d.shrineEn,
      if (d.shrineHi.isNotEmpty) d.shrineHi,
      if (d.shrineMr.isNotEmpty) d.shrineMr,
      ...d.aliases,
      ...d.searchTerms,
    ];

    var bestScore = 0;
    for (final raw in primaryFields) {
      final field = raw.trim().toLowerCase();
      if (field.isEmpty) continue;
      if (field == q) {
        bestScore = 4;
        break;
      }
      final tokens = field
          .split(RegExp(r'[\s,/()]+'))
          .where((t) => t.isNotEmpty);
      if (tokens.any((t) => t == q || t.startsWith(q))) {
        if (bestScore < 3) bestScore = 3;
      } else if (field.contains(q)) {
        if (bestScore < 2) bestScore = 2;
      }
    }

    if (bestScore < 2) {
      for (final cat in d.devotionalCategories) {
        final labels = [cat.label('en'), cat.label('hi'), cat.label('mr')];
        if (labels.any((l) => l.toLowerCase().contains(q))) {
          if (bestScore < 1) bestScore = 1;
        }
      }
    }

    if (bestScore < 1 && catalog.isNotEmpty) {
      for (final item in catalog) {
        if (!d.matches(item.deity)) continue;
        final titles = [item.title, item.titleHi, item.titleMr];
        if (titles.any((t) => t.toLowerCase().contains(q))) {
          bestScore = 1;
          break;
        }
      }
    }

    if (bestScore == 0) continue;

    final dStates = effectiveStatesForDeity(d, catalog);
    var tie = 0;
    if (savedIshtaKey != null && d.key == savedIshtaKey) {
      tie = 4;
    } else if (normalizedState != null && dStates.contains(normalizedState)) {
      tie = 3;
    } else if (d.commonAcrossIndia) {
      tie = 2;
    } else if (dStates.any(neighbors.contains)) {
      tie = 1;
    }
    scored.add((d, bestScore, tie, i));
  }

  scored.sort((a, b) {
    final scoreCmp = b.$2.compareTo(a.$2);
    if (scoreCmp != 0) return scoreCmp;
    final tieCmp = b.$3.compareTo(a.$3);
    if (tieCmp != 0) return tieCmp;
    return a.$4.compareTo(b.$4);
  });

  return [for (final s in scored) s.$1];
}
