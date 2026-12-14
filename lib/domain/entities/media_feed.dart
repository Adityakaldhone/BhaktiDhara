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
  final String deity;
  final bool vertical;
  final VideoSeries? series;

  const WatchVideo({
    required this.id,
    required this.isYoutube,
    this.youtubeId,
    this.videoUrl,
    this.posterUrl,
    this.title = '',
    this.channel = '',
    this.deity = '',
    this.vertical = false,
    this.series,
  });

  /// Link shared with friends: the YouTube page, or null for our own videos.
  String? get shareUrl => isYoutube ? 'https://youtu.be/$youtubeId' : null;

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
      deity: json['deity'] as String? ?? '',
      vertical: json['vertical'] == true,
      series: VideoSeries.fromJson(json['series']),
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
    'deity': deity,
    'vertical': vertical,
    if (series != null) 'series': series!.toJson(),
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

  const Wallpaper({
    required this.id,
    required this.thumbUrl,
    required this.hdUrl,
    required this.width,
    required this.height,
    this.deity = '',
  });

  double get aspectRatio => width > 0 && height > 0 ? width / height : 9 / 16;

  static Wallpaper? fromJson(Object? json, {required String baseUrl}) {
    if (json is! Map) return null;
    final id = json['id'];
    final thumb = resolveMediaUrl(json['thumbUrl'], baseUrl);
    final hd = resolveMediaUrl(json['hdUrl'], baseUrl);
    if (id is! num || thumb == null || hd == null) return null;
    return Wallpaper(
      id: id.toInt(),
      thumbUrl: thumb,
      hdUrl: hd,
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      deity: json['deity'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'thumbUrl': thumbUrl,
    'hdUrl': hdUrl,
    'width': width,
    'height': height,
    'deity': deity,
  };
}

/// A deity filter chip and how many items it has.
class DeityCount {
  final String deity;
  final int count;

  const DeityCount(this.deity, this.count);

  static List<DeityCount> listFrom(Object? json) {
    if (json is! List) return const [];
    return [
      for (final e in json)
        if (e is Map && e['deity'] is String && (e['deity'] as String).isNotEmpty)
          DeityCount(e['deity'] as String, (e['count'] as num?)?.toInt() ?? 0),
    ];
  }
}

/// One page of a feed.
class FeedPage<T> {
  final List<T> items;
  final bool hasMore;
  final int nextOffset;
  final List<DeityCount> deities;

  const FeedPage({
    required this.items,
    required this.hasMore,
    required this.nextOffset,
    this.deities = const [],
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
