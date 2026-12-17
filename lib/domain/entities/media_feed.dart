/// A katha series an episode belongs to, e.g. "भक्त ध्रुव की कथा" 1 of 3.
class VideoSeries {
  final String key;
  final String title;
  final int episode;
  final int episodes;

  const VideoSeries({required this.key, required this.title, required this.episode, required this.episodes});

  static VideoSeries? fromJson(Object? json) {
    if (json is! Map) return null;
    final key = json['key'];
    final title = json['title'];
    final episode = (json['episode'] as num?)?.toInt() ?? 0;
    if (key is! String || key.isEmpty || title is! String || episode <= 0) return null;
    return VideoSeries(
      key: key,
      title: title,
      episode: episode,
      episodes: (json['episodes'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {'key': key, 'title': title, 'episode': episode, 'episodes': episodes};
}

/// One video in the Watch tab: an embeddable YouTube video, or an MP4 we own.
class WatchVideo {
  final int id;
  final bool isYoutube;
  final String? youtubeId;
  final String? videoUrl;
  final String? posterUrl;
  final String title;
  final String channel;

  /// YouTube channel id (UC…) for videos that came from a channel sync.
  final String channelId;
  final String? channelAvatar;
  final String deity;
  final bool vertical;
  final VideoSeries? series;

  /// aarti, bhajan, mantra, katha or empty: guessed from the title.
  final String topic;

  /// When the channel uploaded it, as the server sent it (ISO 8601).
  final String? publishedAt;

  /// Hearts given in this app (not YouTube's likes).
  final int likes;

  const WatchVideo({
    required this.id,
    required this.isYoutube,
    this.youtubeId,
    this.videoUrl,
    this.posterUrl,
    this.title = '',
    this.channel = '',
    this.channelId = '',
    this.channelAvatar,
    this.deity = '',
    this.vertical = false,
    this.series,
    this.topic = '',
    this.publishedAt,
    this.likes = 0,
  });

  /// Link shared with friends: the YouTube page, or null for our own videos.
  String? get shareUrl => isYoutube ? 'https://youtu.be/$youtubeId' : null;

  /// The video on YouTube, where people can comment on it.
  Uri? get youtubeUri => isYoutube
      ? Uri.parse(vertical ? 'https://www.youtube.com/shorts/$youtubeId' : 'https://www.youtube.com/watch?v=$youtubeId')
      : null;

  /// The channel's page in YouTube.
  Uri? get channelUri =>
      RegExp(r'^UC[A-Za-z0-9_-]{22}$').hasMatch(channelId) ? Uri.parse('https://www.youtube.com/channel/$channelId') : null;

  /// Opens the channel in YouTube with its subscribe prompt.
  Uri? get subscribeUri => RegExp(r'^UC[A-Za-z0-9_-]{22}$').hasMatch(channelId)
      ? Uri.parse('https://www.youtube.com/channel/$channelId?sub_confirmation=1')
      : null;

  static WatchVideo? fromJson(Object? json, {required String baseUrl}) {
    if (json is! Map) return null;
    final id = json['id'];
    final kind = json['kind'];
    if (id is! num) return null;
    final youtubeId = json['youtubeId'];
    final videoUrl = resolveMediaUrl(json['videoUrl'], baseUrl);
    if (kind == 'youtube') {
      if (youtubeId is! String || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(youtubeId)) return null;
    } else if (kind == 'own') {
      if (videoUrl == null) return null;
    } else {
      return null;
    }
    return WatchVideo(
      id: id.toInt(),
      isYoutube: kind == 'youtube',
      youtubeId: kind == 'youtube' ? youtubeId as String : null,
      videoUrl: kind == 'own' ? videoUrl : null,
      posterUrl: resolveMediaUrl(json['posterUrl'], baseUrl),
      title: json['title'] as String? ?? '',
      channel: json['channel'] as String? ?? '',
      channelId: json['channelId'] as String? ?? '',
      channelAvatar: _httpsUrl(json['channelAvatar']),
      deity: json['deity'] as String? ?? '',
      vertical: json['vertical'] == true,
      series: VideoSeries.fromJson(json['series']),
      topic: json['topic'] as String? ?? '',
      publishedAt: json['publishedAt'] as String?,
      likes: (json['likes'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': isYoutube ? 'youtube' : 'own',
    'youtubeId': youtubeId,
    'videoUrl': videoUrl,
    'posterUrl': posterUrl,
    'title': title,
    'channel': channel,
    'channelId': channelId,
    'channelAvatar': channelAvatar,
    'deity': deity,
    'vertical': vertical,
    if (series != null) 'series': series!.toJson(),
    'topic': topic,
    'publishedAt': ?publishedAt,
    'likes': likes,
  };
}

/// One video the devotee watched, kept only on this phone.
class WatchHistoryEntry {
  final WatchVideo video;
  final DateTime watchedAt;

  /// Seconds reached and the video's length; 0 while unknown.
  final int position;
  final int duration;

  const WatchHistoryEntry({required this.video, required this.watchedAt, this.position = 0, this.duration = 0});

  /// 0 to 1; 0 when the length is unknown.
  double get progress => duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0;

  /// Watched to (nearly) the end. Short videos loop, so one full pass counts.
  bool get finished => progress >= 0.9;

  /// Started but not finished: worth a "continue" button.
  bool get resumable => !finished && position >= 10 && duration > 0;

  WatchHistoryEntry copyWith({DateTime? watchedAt, int? position, int? duration}) => WatchHistoryEntry(
    video: video,
    watchedAt: watchedAt ?? this.watchedAt,
    position: position ?? this.position,
    duration: duration ?? this.duration,
  );

  static WatchHistoryEntry? fromJson(Object? json, {required String baseUrl}) {
    if (json is! Map) return null;
    final video = WatchVideo.fromJson(json['video'], baseUrl: baseUrl);
    final at = DateTime.tryParse(json['at'] as String? ?? '');
    if (video == null || at == null) return null;
    return WatchHistoryEntry(
      video: video,
      watchedAt: at,
      position: (json['pos'] as num?)?.toInt() ?? 0,
      duration: (json['dur'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'video': video.toJson(),
    'at': watchedAt.toIso8601String(),
    'pos': position,
    'dur': duration,
  };
}

/// A text-free 9:16 phone wallpaper.
class Wallpaper {
  final int id;
  final String thumbUrl;
  final String hdUrl;
  final int width;
  final int height;
  final String deity;
  final String title;
  final DateTime? createdAt;

  const Wallpaper({
    required this.id,
    required this.thumbUrl,
    required this.hdUrl,
    required this.width,
    required this.height,
    this.deity = '',
    this.title = '',
    this.createdAt,
  });

  double get aspectRatio => width > 0 && height > 0 ? width / height : 9 / 16;

  /// Added in the last week: the grid marks it "नवीन".
  bool isNew(DateTime now) => createdAt != null && now.difference(createdAt!).inDays < 7;

  static Wallpaper? fromJson(Object? json, {required String baseUrl}) {
    if (json is! Map) return null;
    final id = json['id'];
    final thumb = resolveMediaUrl(json['thumbUrl'], baseUrl);
    final hd = resolveMediaUrl(json['hdUrl'], baseUrl);
    if (id is! num || thumb == null || hd == null) return null;
    final created = json['createdAt'];
    return Wallpaper(
      id: id.toInt(),
      thumbUrl: thumb,
      hdUrl: hd,
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      deity: json['deity'] as String? ?? '',
      title: json['title'] as String? ?? '',
      createdAt: created is String ? DateTime.tryParse(created) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'thumbUrl': thumbUrl,
    'hdUrl': hdUrl,
    'width': width,
    'height': height,
    'deity': deity,
    'title': title,
    'createdAt': ?createdAt?.toIso8601String(),
  };
}

/// A group of wallpapers, usually one deity, made in the admin panel.
class WallpaperCategory {
  final int id;
  final String slug;
  final String deityKey;
  final Map<String, String> names;
  final int count;
  final Wallpaper? cover;

  const WallpaperCategory({
    required this.id,
    required this.slug,
    required this.names,
    required this.count,
    this.deityKey = '',
    this.cover,
  });

  String name(String lang) => names[lang] ?? names['en'] ?? names['mr'] ?? slug;

  static WallpaperCategory? fromJson(Object? json, {required String baseUrl}) {
    if (json is! Map) return null;
    final id = json['id'];
    final slug = json['slug'];
    if (id is! num || slug is! String || slug.isEmpty) return null;
    final rawNames = json['names'];
    return WallpaperCategory(
      id: id.toInt(),
      slug: slug,
      deityKey: json['deityKey'] as String? ?? '',
      names: {
        if (rawNames is Map)
          for (final e in rawNames.entries)
            if (e.key is String && e.value is String && (e.value as String).isNotEmpty)
              e.key as String: e.value as String,
      },
      count: (json['count'] as num?)?.toInt() ?? 0,
      cover: Wallpaper.fromJson(json['cover'], baseUrl: baseUrl),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'slug': slug,
    'deityKey': deityKey,
    'names': names,
    'count': count,
    'cover': ?cover?.toJson(),
  };
}

/// Every category the app shows, and the newest wallpapers for the Today card.
class WallpaperCatalog {
  final List<WallpaperCategory> categories;
  final List<Wallpaper> latest;
  final int total;

  const WallpaperCatalog({this.categories = const [], this.latest = const [], this.total = 0});

  bool get isEmpty => categories.isEmpty;

  static WallpaperCatalog fromJson(Object? json, {required String baseUrl}) {
    if (json is! Map) return const WallpaperCatalog();
    final categories = [
      if (json['categories'] is List)
        for (final e in json['categories'] as List)
          ?WallpaperCategory.fromJson(e, baseUrl: baseUrl),
    ];
    final latest = [
      if (json['latest'] is List)
        for (final e in json['latest'] as List)
          ?Wallpaper.fromJson(e, baseUrl: baseUrl),
    ];
    return WallpaperCatalog(
      categories: categories,
      latest: latest,
      total: (json['total'] as num?)?.toInt() ?? categories.fold(0, (a, c) => a + c.count),
    );
  }

  Map<String, dynamic> toJson() => {
    'categories': [for (final c in categories) c.toJson()],
    'latest': [for (final w in latest) w.toJson()],
    'total': total,
  };
}

/// A deity filter chip and how many items it has.
class DeityCount {
  final String deity;
  final int count;

  const DeityCount(this.deity, this.count);

  /// [key] names the field: `deity`, or `topic` for the kinds of video.
  static List<DeityCount> listFrom(Object? json, {String key = 'deity'}) {
    if (json is! List) return const [];
    return [
      for (final e in json)
        if (e is Map && e[key] is String && (e[key] as String).isNotEmpty)
          DeityCount(e[key] as String, (e['count'] as num?)?.toInt() ?? 0),
    ];
  }
}

/// One page of a feed.
class FeedPage<T> {
  final List<T> items;
  final bool hasMore;
  final int nextOffset;
  final List<DeityCount> deities;

  /// Watch only: how many videos of each kind (aarti, bhajan, ...).
  final List<DeityCount> topics;

  const FeedPage({
    required this.items,
    required this.hasMore,
    required this.nextOffset,
    this.deities = const [],
    this.topics = const [],
  });
}

/// Server paths become absolute URLs; only http(s) URLs are accepted.
String? resolveMediaUrl(Object? raw, String baseUrl) {
  if (raw is! String || raw.trim().isEmpty) return null;
  final value = raw.trim();
  if (value.startsWith('/')) {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return '$base$value';
  }
  final uri = Uri.tryParse(value);
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return null;
  return value;
}

/// A channel picture comes straight from YouTube's image servers: https only.
String? _httpsUrl(Object? value) =>
    value is String && value.startsWith('https://') ? value : null;
