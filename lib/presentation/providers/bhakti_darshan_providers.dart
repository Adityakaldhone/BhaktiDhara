import '../../data/datasources/resolved_deity_catalog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/recent_deities_repository.dart';
import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/bhakti_deity.dart';
import 'aarti_providers.dart';
import 'nitya_onboarding_providers.dart';
import 'remote_catalog_provider.dart';
import 'content_rights_provider.dart';

/// Bundled + remote deities (local keys win).
final allBhaktiDeitiesProvider = Provider<List<BhaktiDeity>>((ref) {
  final remote = ref.watch(remoteCatalogProvider);
  return remote.allDeities;
});

/// Complete repository-backed inventory (aartis, abhangs, bhajans, mantras and
/// stotras across bundled and remote catalogs), de-duplicated by id.
final bhaktiContentProvider = Provider<List<AartiItem>>((ref) {
  final repoCatalog = ref.watch(aartiCatalogProvider).valueOrNull;
  if (repoCatalog != null) return repoCatalog;
  return ref
      .watch(contentRightsProvider)
      .applyToCatalog(ref.watch(remoteCatalogProvider).allAartis);
});

/// Repository for persisting recent deity order.
final recentDeitiesRepositoryProvider = Provider<RecentDeitiesRepository>((
  ref,
) {
  return RecentDeitiesRepository();
});

/// Preloaded initial recent deities list (can be overridden in ProviderScope for synchronous startup).
final initialRecentDeitiesProvider = Provider<List<String>>((ref) => const []);

/// Incremented whenever a deity is opened from Sacred Collection to force the carousel to index 0.
final bhaktiCarouselResetTriggerProvider = StateProvider<int>((ref) => 0);

/// Manages the cached LRU list of deity keys opened from Sacred Collection.
class RecentDeitiesNotifier extends StateNotifier<List<String>> {
  final RecentDeitiesRepository _repository;
  final Ref _ref;

  RecentDeitiesNotifier(this._repository, this._ref, List<String> initial)
    : super(initial) {
    if (initial.isEmpty) {
      _loadFromPrefs();
    }
  }

  Future<void> _loadFromPrefs() async {
    final cached = await _repository.loadRecentDeities();
    if (cached.isNotEmpty && mounted) {
      state = cached;
    }
  }

  /// Records that a deity's card was opened from Sacred Collection.
  /// Moves this deity to index 0, shifts previous deities down, resets carousel to index 0, and caches in SharedPreferences.
  Future<void> recordDeityOpened(String rawDeity) async {
    // 1. Resolve canonical deity key matching rawDeity
    final deities = _ref.read(allBhaktiDeitiesProvider);
    final match = deities.cast<BhaktiDeity?>().firstWhere(
      (d) => d != null && d.matches(rawDeity),
      orElse: () => null,
    );
    final canonicalKey = match?.key ?? rawDeity;

    // 2. Put this deity key at index 0 (LRU move to front)
    final updated = List<String>.from(state);
    updated.remove(canonicalKey);
    updated.insert(0, canonicalKey);
    state = updated;

    // 3. Update pinned deity key and reset the Bhakti tab carousel to 1st index
    _ref.read(pinnedDeityKeyProvider.notifier).state = canonicalKey;
    _ref.read(bhaktiCarouselResetTriggerProvider.notifier).state++;
    _ref.read(selectedDeityIndexProvider.notifier).state = 0;

    // 4. Persist updated order to SharedPreferences
    await _repository.saveRecentDeities(updated);
  }
}

/// Provider for the list of recently opened deity keys.
final recentDeitiesProvider =
    StateNotifierProvider<RecentDeitiesNotifier, List<String>>((ref) {
      final repo = ref.watch(recentDeitiesRepositoryProvider);
      final initial = ref.watch(initialRecentDeitiesProvider);
      return RecentDeitiesNotifier(repo, ref, initial);
    });

/// Deity key to show first in the carousel (e.g. last opened from Sacred Collection).
final pinnedDeityKeyProvider = StateProvider<String?>((ref) {
  final recent = ref.watch(recentDeitiesProvider);
  return recent.isNotEmpty ? recent.first : null;
});

/// Deities that have content, in display order with saved Ishta Devta first,
/// followed by recently opened / pinned deities and remaining deities.
final bhaktiDeitiesProvider = Provider<List<BhaktiDeity>>((ref) {
  final content = ref.watch(bhaktiContentProvider);
  final recentKeys = ref.watch(recentDeitiesProvider);
  final pinnedKey = ref.watch(pinnedDeityKeyProvider);
  final ishtaKey = ref.watch(ishtaDevtaProvider);
  final allDeities = ref.watch(allBhaktiDeitiesProvider);

  final available = allDeities
      .where((d) => content.any((item) => d.matches(item.deity)))
      .toList();

  final keysToOrder = <String>[
    if (ishtaKey != null && ishtaKey.trim().isNotEmpty) ishtaKey.trim(),
    if (pinnedKey != null && pinnedKey.trim().isNotEmpty) pinnedKey.trim(),
    ...recentKeys,
  ];

  if (keysToOrder.isEmpty) {
    return available;
  }

  final ordered = <BhaktiDeity>[];
  final remaining = List<BhaktiDeity>.from(available);

  for (final key in keysToOrder) {
    var index = remaining.indexWhere((d) => d.key == key);
    if (index == -1) {
      index = remaining.indexWhere((d) => d.matches(key));
    }
    if (index != -1) {
      ordered.add(remaining.removeAt(index));
    }
  }
  // Append remaining deities in their default order
  ordered.addAll(remaining);

  return ordered;
});

/// Index of the deity currently shown inside the mandap.
final selectedDeityIndexProvider = StateProvider<int>((ref) => 0);

/// All catalog items for a deity key.
final deityContentProvider = Provider.family<List<AartiItem>, String>((
  ref,
  deityKey,
) {
  final deities = ref.watch(allBhaktiDeitiesProvider);
  final deity = deities.firstWhere(
    (d) => d.key == deityKey,
    orElse: () => BhaktiDeity(
      key: deityKey,
      nameEn: deityKey,
      nameHi: deityKey,
      nameMr: deityKey,
      imageAsset: 'assets/bhakti/durga.webp',
    ),
  );
  return ref
      .watch(bhaktiContentProvider)
      .where((item) => deity.matches(item.deity))
      .toList();
});

/// Category buttons available for a deity, in [BhaktiCategory] order.
final deityCategoriesProvider = Provider.family<List<BhaktiCategory>, String>((
  ref,
  deityKey,
) {
  if (deityKey == 'Lord Ganesha' || deityKey == 'Ganesha') {
    return const [
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Lord Shiva' ||
      deityKey == 'Shiva' ||
      deityKey == 'Mahadev') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Lord Hanuman' || deityKey == 'Hanuman') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Swami Samarth' || deityKey == 'Shri Swami Samarth') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.mantra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Lord Khandoba' || deityKey == 'Khandoba') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Gondavalekar Maharaj' ||
      deityKey == 'Brahmachaitanya Gondavalekar Maharaj') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Goddess Lakshmi' ||
      deityKey == 'Lakshmi' ||
      deityKey == 'Mahalakshmi') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Lord Rama' ||
      deityKey == 'Rama' ||
      deityKey == 'Prabhu Shri Ram') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Goddess Renuka Mata' ||
      deityKey == 'Renuka Mata' ||
      deityKey == 'Renuka Yellamma' ||
      deityKey == 'Yellamma') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Chandra Dev' || deityKey == 'Chandra') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Lord Siddhanath' || deityKey == 'Siddhanath') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Lord Vitthal' ||
      deityKey == 'Vitthal' ||
      deityKey == 'Shri Vitthal') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Lord Vishnu' ||
      deityKey == 'Vishnu' ||
      deityKey == 'Shri Vishnu') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Goddess Narmada' ||
      deityKey == 'Narmada' ||
      deityKey == 'Narmada Mata') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Lord Venkatesh' ||
      deityKey == 'Venkatesh' ||
      deityKey == 'Shri Venkatesh' ||
      deityKey == 'Venkateswara' ||
      deityKey == 'Balaji') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Sant Balumama' ||
      deityKey == 'Balumama' ||
      deityKey == 'Sadguru Balumama') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.mantra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Goddess Durga' ||
      deityKey == 'Durga' ||
      deityKey == 'Durga Mata' ||
      deityKey == 'Maa Durga') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Radha' ||
      deityKey == 'Radha Rani' ||
      deityKey == 'Shri Radha') {
    return const [BhaktiCategory.aarti, BhaktiCategory.song];
  }
  if (deityKey == 'Goddess Gayatri' ||
      deityKey == 'Gayatri' ||
      deityKey == 'Gayatri Mata') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Lord Krishna' ||
      deityKey == 'Krishna' ||
      deityKey == 'Shri Krishna') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Lord Datta' ||
      deityKey == 'Datta' ||
      deityKey == 'Shri Datta' ||
      deityKey == 'Dattatreya' ||
      deityKey == 'Shri Dattatreya') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Mahakal' ||
      deityKey == 'Lord Mahakal' ||
      deityKey == 'Mahakaleshwar' ||
      deityKey == 'Shri Mahakal') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  if (deityKey == 'Khatu Shyam' ||
      deityKey == 'Lord Khatu Shyam' ||
      deityKey == 'Shyam Baba' ||
      deityKey == 'Shri Khatu Shyam') {
    return const [
      BhaktiCategory.aarti,
      BhaktiCategory.chalisa,
      BhaktiCategory.mantra,
      BhaktiCategory.stotra,
      BhaktiCategory.song,
    ];
  }
  final items = ref.watch(deityContentProvider(deityKey));
  return BhaktiCategory.values
      .where((c) => items.any((item) => c.matchesTags(item.tags)))
      .toList();
});
