import 'dart:convert';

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
  final List<DeityCount> topics;
  final String deity;
  final bool loading;
  final bool hasMore;
  final bool failed;
  final int nextOffset;

  const FeedState({
    this.items = const [],
    this.deities = const [],
    this.topics = const [],
    this.deity = '',
    this.loading = false,
    this.hasMore = true,
    this.failed = false,
    this.nextOffset = 0,
  });

  FeedState<T> copyWith({
    List<T>? items,
    List<DeityCount>? deities,
    List<DeityCount>? topics,
    String? deity,
    bool? loading,
    bool? hasMore,
    bool? failed,
    int? nextOffset,
  }) => FeedState<T>(
    items: items ?? this.items,
    deities: deities ?? this.deities,
    topics: topics ?? this.topics,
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
        topics: state.nextOffset == 0 ? page.topics : null,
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

/// Which videos a Watch feed shows. Records compare by value, so the home
/// shelf and the full-screen feed it opens share one list.
typedef WatchQuery = ({String format, String deity, String topic, String q, String channel});

WatchQuery watchQuery({String format = '', String deity = '', String topic = '', String q = '', String channel = ''}) =>
    (format: format, deity: deity, topic: topic, q: q, channel: channel);

/// A Watch feed, newest first: `short` (vertical, छोटे) or `long` (मोठे)
/// videos, or both, optionally one deity, one kind or a search.
final watchFeedProvider = StateNotifierProvider.autoDispose
    .family<FeedNotifier<WatchVideo>, FeedState<WatchVideo>, WatchQuery>((ref, query) {
      final repo = ref.watch(mediaFeedRepositoryProvider);
      final lang = ref.watch(localeProvider).languageCode;
      return FeedNotifier<WatchVideo>(
        (_, offset) => repo.fetchVideos(
          lang: lang,
          deity: query.deity,
          format: query.format,
          topic: query.topic,
          q: query.q,
          channel: query.channel,
          offset: offset,
        ),
      );
    });

/// What the devotee watched, newest first, with how far they got. Kept only
/// on this phone (never sent to the server), at most [limit] videos.
class WatchHistoryNotifier extends StateNotifier<List<WatchHistoryEntry>> {
  WatchHistoryNotifier({String? baseUrl}) : _baseUrl = baseUrl ?? '', super(const []) {
    _ready = _load();
  }

  static const _key = 'watch_history_v1';
  static const limit = 200;

  final String _baseUrl;
  late final Future<void> _ready;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      final saved = [
        if (decoded is List)
          for (final e in decoded) ?WatchHistoryEntry.fromJson(e, baseUrl: _baseUrl),
      ];
      if (!mounted) return;
      // Anything recorded while loading stays on top.
      final ids = state.map((e) => e.video.id).toSet();
      state = [...state, ...saved.where((e) => !ids.contains(e.video.id))];
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode([for (final e in state) e.toJson()]));
    } catch (_) {}
  }

  WatchHistoryEntry? entryFor(int id) => state.where((e) => e.video.id == id).firstOrNull;

  /// A video came on screen: it moves to the top, keeping its progress.
  Future<void> opened(WatchVideo video, {DateTime? now}) async {
    await _ready;
    if (!mounted) return;
    final old = entryFor(video.id);
    final entry = WatchHistoryEntry(
      video: video,
      watchedAt: now ?? DateTime.now(),
      position: old?.position ?? 0,
      duration: old?.duration ?? 0,
    );
    state = [entry, ...state.where((e) => e.video.id != video.id)].take(limit).toList();
    await _save();
  }

  /// The player's position, every few seconds while it plays.
  Future<void> progress(int id, int position, int duration) async {
    await _ready;
    if (!mounted || duration <= 0) return;
    final i = state.indexWhere((e) => e.video.id == id);
    if (i < 0) return;
    final old = state[i];
    // Short videos loop: once watched to the end, it stays finished.
    if (old.finished && position < old.position) return;
    state = [...state]..[i] = old.copyWith(position: position, duration: duration);
    await _save();
  }

  Future<void> remove(int id) async {
    await _ready;
    state = state.where((e) => e.video.id != id).toList();
    await _save();
  }

  /// Undo a [remove]: the entry goes back where it was.
  Future<void> restore(WatchHistoryEntry entry, int index) async {
    await _ready;
    final rest = state.where((e) => e.video.id != entry.video.id).toList();
    state = rest..insert(index.clamp(0, rest.length), entry);
    await _save();
  }

  Future<void> clear() async {
    await _ready;
    state = const [];
    await _save();
  }
}

final watchHistoryProvider = StateNotifierProvider<WatchHistoryNotifier, List<WatchHistoryEntry>>(
  (ref) => WatchHistoryNotifier(),
);

/// Every video that has come on screen in the endless feed, watched fully,
/// partly or only swiped past. The feed shows each one once; after that it is
/// reached through its channel, search or the history. Kept on this phone
/// only, separate from the history (which the devotee can clear).
class WatchSeenNotifier extends StateNotifier<Set<int>> {
  WatchSeenNotifier() : super(const {}) {
    _ready = _load();
  }

  static const _key = 'watch_seen_v1';

  /// The oldest are forgotten past this; by then they are long gone from the feed.
  static const limit = 5000;

  late final Future<void> _ready;

  /// Ids in the order they were seen, oldest first.
  final _order = <int>[];

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_key) ?? const [];
      if (!mounted) return;
      final ids = [for (final s in saved) ?int.tryParse(s)];
      final fresh = _order.toList();
      _order
        ..clear()
        ..addAll(ids.where((id) => !fresh.contains(id)))
        ..addAll(fresh);
      state = _order.toSet();
    } catch (_) {}
  }

  Future<void> seen(int id) async {
    if (state.contains(id)) return;
    _order.add(id);
    if (_order.length > limit) _order.removeRange(0, _order.length - limit);
    state = _order.toSet();
    await _ready;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, [for (final id in _order) '$id']);
    } catch (_) {}
  }
}

final watchSeenProvider = StateNotifierProvider<WatchSeenNotifier, Set<int>>((ref) => WatchSeenNotifier());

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
    SharedPreferences.getInstance()
        .then((prefs) {
          final saved = prefs.getStringList(_key) ?? const [];
          if (mounted) state = {...state, ...saved.map(int.tryParse).whereType<int>()};
        })
        .catchError((_) {});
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

final likedVideosProvider = StateNotifierProvider<LikedVideosNotifier, Set<int>>((ref) => LikedVideosNotifier());

/// Like counts the server sent back after this phone hearted a video; they
/// win over the count that came with the feed.
final watchLikeCountsProvider = StateProvider<Map<int, int>>((ref) => const {});

/// Hearts or un-hearts [video]: the heart and the count change at once, and
/// the server's count replaces the guess when it answers.
Future<void> toggleWatchLike(WidgetRef ref, WatchVideo video) async {
  final liked = !ref.read(likedVideosProvider).contains(video.id);
  final counts = ref.read(watchLikeCountsProvider.notifier);
  final before = counts.state[video.id] ?? video.likes;
  counts.state = {...counts.state, video.id: (before + (liked ? 1 : -1)).clamp(0, 1 << 30)};
  await ref.read(likedVideosProvider.notifier).toggle(video.id);
  final fresh = await ref.read(mediaFeedRepositoryProvider).setLike(video.id, liked);
  if (fresh != null) counts.state = {...counts.state, video.id: fresh};
}
