import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/media_feed.dart';
import '../../services/backend_service.dart';

class MediaFeedLoadException implements Exception {
  const MediaFeedLoadException();
}

/// Watch videos and wallpapers from the backend. The first page of each feed
/// is cached, so both screens still open offline.
class MediaFeedRepository {
  MediaFeedRepository({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseOverride = baseUrl;

  static const _timeout = Duration(seconds: 8);
  static const videoPageSize = 12;
  static const wallpaperPageSize = 30;

  final http.Client _client;
  final String? _baseOverride;

  String get _base => (_baseOverride ?? BackendService.backendUrl).trim();

  /// Newest first. [format] is `short` (vertical), `long`, or empty for both;
  /// [topic] is aarti, bhajan, mantra, katha or empty; [q] searches titles
  /// and channel names (search results are never cached).
  Future<FeedPage<WatchVideo>> fetchVideos({
    required String lang,
    String deity = '',
    String format = '',
    String topic = '',
    String q = '',
    String channel = '',
    int offset = 0,
  }) {
    return _fetch(
      path: '/api/v1/watch/videos',
      listKey: 'videos',
      cacheKey: q.isEmpty ? 'watch_videos_v3_${lang}_${format}_${deity}_${topic}_$channel' : null,
      query: {
        'lang': lang,
        'deity': deity,
        if (format.isNotEmpty) 'format': format,
        if (topic.isNotEmpty) 'topic': topic,
        if (q.isNotEmpty) 'q': q,
        if (channel.isNotEmpty) 'channel': channel,
        'order': 'new',
        'offset': '$offset',
        'limit': '$videoPageSize',
      },
      offset: offset,
      parse: (e) => WatchVideo.fromJson(e, baseUrl: _base),
      toJson: (v) => v.toJson(),
    );
  }

  /// One category's wallpapers, newest first, [wallpaperPageSize] at a time.
  Future<FeedPage<Wallpaper>> fetchWallpapers({String category = '', int offset = 0}) {
    return _fetch(
      path: '/api/v1/wallpapers',
      listKey: 'wallpapers',
      cacheKey: 'wallpapers_v2_$category',
      query: {'category': category, 'offset': '$offset', 'limit': '$wallpaperPageSize'},
      offset: offset,
      parse: (e) => Wallpaper.fromJson(e, baseUrl: _base),
      toJson: (w) => w.toJson(),
    );
  }

  static const _catalogCacheKey = 'wallpaper_catalog_v1';

  /// The categories made in the admin panel. The last good answer is kept, so
  /// the grid opens at once and still works offline.
  Future<WallpaperCatalog> fetchWallpaperCatalog() async {
    try {
      final response = await _client.get(Uri.parse('$_base/api/v1/wallpapers/categories')).timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final catalog = WallpaperCatalog.fromJson(decoded, baseUrl: _base);
        await _writeCache(_catalogCacheKey, catalog.toJson());
        return catalog;
      }
    } catch (_) {}
    final cached = await _readCache(_catalogCacheKey);
    if (cached is Map) return WallpaperCatalog.fromJson(cached, baseUrl: _base);
    throw const MediaFeedLoadException();
  }

  /// The last catalog this phone saw, without going to the network.
  Future<WallpaperCatalog?> cachedWallpaperCatalog() async {
    final cached = await _readCache(_catalogCacheKey);
    return cached is Map ? WallpaperCatalog.fromJson(cached, baseUrl: _base) : null;
  }

  void recordView(int videoId) => _ping('/api/v1/watch/videos/$videoId/view');

  /// Gives or takes back a heart; the new count, or null when offline.
  Future<int?> setLike(int videoId, bool liked) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$_base/api/v1/watch/videos/$videoId/like'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'liked': liked}),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      return decoded is Map ? (decoded['likes'] as num?)?.toInt() : null;
    } catch (_) {
      return null;
    }
  }

  void recordDownload(int wallpaperId) => _ping('/api/v1/wallpapers/$wallpaperId/download');

  void _ping(String path) {
    _client.post(Uri.parse('$_base$path')).timeout(_timeout).then((_) {}, onError: (_) {});
  }

  Future<FeedPage<T>> _fetch<T>({
    required String path,
    required String listKey,
    required String? cacheKey,
    required Map<String, String> query,
    required int offset,
    required T? Function(Object?) parse,
    required Map<String, dynamic> Function(T) toJson,
  }) async {
    List<T> parseList(Object? raw) => [
      if (raw is List)
        for (final e in raw)
          if (parse(e) case final T item) item,
    ];

    try {
      final uri = Uri.parse('$_base$path').replace(queryParameters: query);
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map) {
          final page = FeedPage<T>(
            items: parseList(decoded[listKey]),
            hasMore: decoded['hasMore'] == true,
            nextOffset: (decoded['nextOffset'] as num?)?.toInt() ?? offset,
            deities: DeityCount.listFrom(decoded['deities']),
            topics: DeityCount.listFrom(decoded['topics'], key: 'topic'),
          );
          if (offset == 0 && cacheKey != null) {
            await _writeCache(cacheKey, {
              'items': page.items.map(toJson).toList(),
              'deities': [
                for (final d in page.deities) {'deity': d.deity, 'count': d.count},
              ],
              'topics': [
                for (final t in page.topics) {'topic': t.deity, 'count': t.count},
              ],
            });
          }
          return page;
        }
      }
    } catch (_) {}
    if (offset == 0 && cacheKey != null) {
      final cached = await _readCache(cacheKey);
      if (cached is Map) {
        final items = parseList(cached['items']);
        return FeedPage<T>(
          items: items,
          hasMore: false,
          nextOffset: items.length,
          deities: DeityCount.listFrom(cached['deities']),
          topics: DeityCount.listFrom(cached['topics'], key: 'topic'),
        );
      }
    }
    throw const MediaFeedLoadException();
  }

  Future<void> _writeCache(String key, Object value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(value));
    } catch (_) {}
  }

  Future<Object?> _readCache(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      return raw == null ? null : jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }
}
