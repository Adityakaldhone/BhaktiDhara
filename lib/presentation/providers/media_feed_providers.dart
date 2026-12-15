import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/repositories/media_feed_repository.dart';
import '../../domain/entities/app_remote_config.dart';
import '../../domain/entities/media_feed.dart';
import 'locale_provider.dart';
import 'remote_config_provider.dart';

final mediaFeedRepositoryProvider = Provider<MediaFeedRepository>((ref) => MediaFeedRepository());

/// Off until the admin switches it on (there must be videos to show).
final watchTabEnabledProvider = Provider<bool>(
  (ref) => ref.watch(remoteConfigProvider).featureFlags[AppRemoteConfig.watchTab] == true,
);

final wallpapersEnabledProvider = Provider<bool>(
  (ref) => ref.watch(remoteConfigProvider).featureFlags[AppRemoteConfig.wallpapers] == true,
);

/// A paged feed with a deity filter. [items] grow as the user scrolls.
class FeedState<T> {
  final List<T> items;
  final List<DeityCount> deities;
  final String deity;
  final bool loading;
  final bool hasMore;
  final bool failed;
  final int nextOffset;

  const FeedState({
    this.items = const [],
    this.deities = const [],
    this.deity = '',
    this.loading = false,
    this.hasMore = true,
    this.failed = false,
    this.nextOffset = 0,
  });

  FeedState<T> copyWith({
    List<T>? items,
    List<DeityCount>? deities,
    String? deity,
    bool? loading,
    bool? hasMore,
    bool? failed,
    int? nextOffset,
  }) => FeedState<T>(
    items: items ?? this.items,
    deities: deities ?? this.deities,
    deity: deity ?? this.deity,
    loading: loading ?? this.loading,
    hasMore: hasMore ?? this.hasMore,
    failed: failed ?? this.failed,
    nextOffset: nextOffset ?? this.nextOffset,
  );
}

typedef FeedLoader<T> = Future<FeedPage<T>> Function(String deity, int offset);

class FeedNotifier<T> extends StateNotifier<FeedState<T>> {
  // Not const: a const FeedState() would be FeedState<Never> and reject items.
  FeedNotifier(this._load) : super(FeedState<T>()) {
    loadMore();
  }

  final FeedLoader<T> _load;
  int _generation = 0;

  Future<void> loadMore() async {
    if (state.loading || !state.hasMore) return;
    final generation = _generation;
    state = state.copyWith(loading: true, failed: false);
    try {
      final page = await _load(state.deity, state.nextOffset);
      if (!mounted || generation != _generation) return;
      state = state.copyWith(
        items: [...state.items, ...page.items],
        // The deity list only comes with the unfiltered first page.
        deities: state.nextOffset == 0 && state.deity.isEmpty ? page.deities : null,
        hasMore: page.hasMore,
        nextOffset: page.nextOffset,
        loading: false,
      );
    } catch (_) {
      if (!mounted || generation != _generation) return;
      state = state.copyWith(loading: false, failed: true);
    }
  }

  Future<void> selectDeity(String deity) {
    if (deity == state.deity) return Future.value();
    _generation++;
    state = FeedState<T>(deities: state.deities, deity: deity);
    return loadMore();
  }

  Future<void> retry() {
    _generation++;
    state = FeedState<T>(deities: state.deities, deity: state.deity);
    return loadMore();
  }
}

final watchFeedProvider = StateNotifierProvider.autoDispose<FeedNotifier<WatchVideo>, FeedState<WatchVideo>>((
  ref,
) {
  final repo = ref.watch(mediaFeedRepositoryProvider);
  final lang = ref.watch(localeProvider).languageCode;
  return FeedNotifier<WatchVideo>(
    (deity, offset) => repo.fetchVideos(lang: lang, deity: deity, offset: offset),
  );
});

/// The wallpaper categories. Kept alive so the Today card and the grid share
/// one answer; pull to refresh invalidates it.
final wallpaperCatalogProvider = FutureProvider<WallpaperCatalog>((ref) {
  return ref.watch(mediaFeedRepositoryProvider).fetchWallpaperCatalog();
});

/// One category's wallpapers, keyed by its slug. The grid and the viewer
/// share it, so swiping past the last one loads the next page.
final wallpaperCategoryFeedProvider = StateNotifierProvider.autoDispose
    .family<FeedNotifier<Wallpaper>, FeedState<Wallpaper>, String>((ref, slug) {
      final repo = ref.watch(mediaFeedRepositoryProvider);
      return FeedNotifier<Wallpaper>((_, offset) => repo.fetchWallpapers(category: slug, offset: offset));
    });

/// Videos the devotee hearted, kept on the device.
class LikedVideosNotifier extends StateNotifier<Set<int>> {
  LikedVideosNotifier() : super(const {}) {
    SharedPreferences.getInstance().then((prefs) {
      final saved = prefs.getStringList(_key) ?? const [];
      if (mounted) state = {...state, ...saved.map(int.tryParse).whereType<int>()};
    }).catchError((_) {});
  }

  static const _key = 'watch_liked_v1';

  Future<void> toggle(int id) async {
    state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, state.map((e) => '$e').toList());
    } catch (_) {}
  }
}

final likedVideosProvider = StateNotifierProvider<LikedVideosNotifier, Set<int>>(
  (ref) => LikedVideosNotifier(),
);
