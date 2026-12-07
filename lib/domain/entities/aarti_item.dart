import 'lyric_stanza.dart';

/// Metadata and lyrics for a single aarti / stuti / chalisa.
class AartiItem {
  /// Unique string identifier (used for routing / analytics).
  final String id;

  /// Display title shown in catalog and altar header (English).
  final String title;

  /// Title in Hindi.
  final String titleHi;

  /// Title in Marathi.
  final String titleMr;

  /// Deity associated with this aarti (English).
  final String deity;

  /// Deity name in Hindi.
  final String deityHi;

  /// Deity name in Marathi.
  final String deityMr;

  /// Singer / performer attribution.
  final String singer;

  /// Primary YouTube video ID.
  final String youtubeVideoId;

  /// Fallback video IDs tried in order if the primary returns error 100/150.
  final List<String> backupVideoIds;

  /// Human-readable duration string shown in the catalog (e.g. "9:48").
  final String durationText;

  /// Ordered list of timestamped stanzas.
  final List<LyricStanza> lyrics;

  /// Hex string for deity-specific accent colour.
  final String accentColorHex;

  /// Unicode emoji for the deity chip icon.
  final String deityEmoji;

  /// Content type tags (e.g. ['Aarti', 'Chalisa', 'Bhajan']).
  final List<String> tags;

  /// Short description / spiritual significance (Devanagari Marathi).
  final String aboutMr;

  /// Short description (Hindi).
  final String aboutHi;

  /// Short description (English).
  final String about;

  /// Optional primary prayer language code (`mr`, `hi`, `sa`, `gu`, `en`),
  /// kept independent of the app's UI language.
  final String language;

  /// Admin / remote catalog display order. Lower = earlier. Unset = [unsetSortOrder].
  final int sortOrder;

  /// Sentinel meaning "no explicit admin order" (keeps relative catalog order).
  static const int unsetSortOrder = 1000000;

  /// Written text was withheld by the copyright review policy (paused,
  /// awaiting approval or not covered). The page shows "Lyrics unavailable".
  final bool lyricsWithheld;

  /// False when the text may be displayed but not used in search previews.
  final bool lyricsSearchable;

  /// The server removed the video (a video or page pause). A bundled copy of
  /// the same song must not put the player back.
  final bool videoWithheld;

  const AartiItem({
    required this.id,
    required this.title,
    this.titleHi = '',
    this.titleMr = '',
    required this.deity,
    this.deityHi = '',
    this.deityMr = '',
    required this.singer,
    required this.youtubeVideoId,
    this.backupVideoIds = const [],
    required this.durationText,
    required this.lyrics,
    required this.accentColorHex,
    required this.deityEmoji,
    this.tags = const ['Aarti'],
    this.about = '',
    this.aboutHi = '',
    this.aboutMr = '',
    this.language = '',
    this.sortOrder = unsetSortOrder,
    this.lyricsWithheld = false,
    this.lyricsSearchable = true,
    this.videoWithheld = false,
  });

  factory AartiItem.fromJson(Map<String, dynamic> json) {
    final lyricsRaw = json['lyrics'];
    final lyrics = <LyricStanza>[];
    if (lyricsRaw is List) {
      for (final item in lyricsRaw) {
        if (item is Map<String, dynamic>) {
          final stanza = LyricStanza.fromJson(item);
          if (stanza.devanagari.isNotEmpty) lyrics.add(stanza);
        } else if (item is Map) {
          final stanza = LyricStanza.fromJson(Map<String, dynamic>.from(item));
          if (stanza.devanagari.isNotEmpty) lyrics.add(stanza);
        }
      }
    }

    List<String> stringList(Object? raw) {
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final rawOrder = json['sortOrder'];
    final parsedOrder = rawOrder is num
        ? rawOrder.toInt()
        : int.tryParse('$rawOrder') ?? unsetSortOrder;

    return AartiItem(
      id: (json['id'] as String?)?.trim() ?? '',
      title: (json['title'] as String?)?.trim() ?? '',
      titleHi: (json['titleHi'] as String?)?.trim() ?? '',
      titleMr: (json['titleMr'] as String?)?.trim() ?? '',
      deity: (json['deity'] as String?)?.trim() ?? '',
      deityHi: (json['deityHi'] as String?)?.trim() ?? '',
      deityMr: (json['deityMr'] as String?)?.trim() ?? '',
      singer: (json['singer'] as String?)?.trim() ?? 'Traditional',
      youtubeVideoId: (json['youtubeVideoId'] as String?)?.trim() ?? '',
      backupVideoIds: stringList(json['backupVideoIds']),
      durationText: (json['durationText'] as String?)?.trim() ?? '',
      lyrics: lyrics,
      accentColorHex: (json['accentColorHex'] as String?)?.trim() ?? '#8B1D18',
      deityEmoji: (json['deityEmoji'] as String?)?.trim() ?? '🙏',
      tags: stringList(json['tags']).isNotEmpty
          ? stringList(json['tags'])
          : const ['Aarti'],
      about: (json['about'] as String?)?.trim() ?? '',
      aboutHi: (json['aboutHi'] as String?)?.trim() ?? '',
      aboutMr: (json['aboutMr'] as String?)?.trim() ?? '',
      language: (json['language'] as String?)?.trim().toLowerCase() ?? '',
      sortOrder: parsedOrder,
      lyricsWithheld: json['lyricsWithheld'] == true,
      lyricsSearchable: json['lyricsSearchable'] != false,
      videoWithheld: json['videoWithheld'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'titleHi': titleHi,
    'titleMr': titleMr,
    'deity': deity,
    'deityHi': deityHi,
    'deityMr': deityMr,
    'singer': singer,
    'youtubeVideoId': youtubeVideoId,
    'backupVideoIds': backupVideoIds,
    'durationText': durationText,
    'lyrics': lyrics.map((s) => s.toJson()).toList(),
    'accentColorHex': accentColorHex,
    'deityEmoji': deityEmoji,
    'tags': tags,
    'about': about,
    'aboutHi': aboutHi,
    'aboutMr': aboutMr,
    if (language.isNotEmpty) 'language': language,
    'sortOrder': sortOrder,
    if (lyricsWithheld) 'lyricsWithheld': true,
    if (!lyricsSearchable) 'lyricsSearchable': false,
    if (videoWithheld) 'videoWithheld': true,
  };

  AartiItem copyWithSortOrder(int order) => AartiItem(
    id: id,
    title: title,
    titleHi: titleHi,
    titleMr: titleMr,
    deity: deity,
    deityHi: deityHi,
    deityMr: deityMr,
    singer: singer,
    youtubeVideoId: youtubeVideoId,
    backupVideoIds: backupVideoIds,
    durationText: durationText,
    lyrics: lyrics,
    accentColorHex: accentColorHex,
    deityEmoji: deityEmoji,
    tags: tags,
    about: about,
    aboutHi: aboutHi,
    aboutMr: aboutMr,
    language: language,
    sortOrder: order,
    lyricsWithheld: lyricsWithheld,
    lyricsSearchable: lyricsSearchable,
    videoWithheld: videoWithheld,
  );

  AartiItem copyWithRights({
    List<LyricStanza>? lyrics,
    String? youtubeVideoId,
    List<String>? backupVideoIds,
    bool? lyricsWithheld,
    bool? lyricsSearchable,
    bool? videoWithheld,
  }) => AartiItem(
    id: id,
    title: title,
    titleHi: titleHi,
    titleMr: titleMr,
    deity: deity,
    deityHi: deityHi,
    deityMr: deityMr,
    singer: singer,
    youtubeVideoId: youtubeVideoId ?? this.youtubeVideoId,
    backupVideoIds: backupVideoIds ?? this.backupVideoIds,
    durationText: durationText,
    lyrics: lyrics ?? this.lyrics,
    accentColorHex: accentColorHex,
    deityEmoji: deityEmoji,
    tags: tags,
    about: about,
    aboutHi: aboutHi,
    aboutMr: aboutMr,
    language: language,
    sortOrder: sortOrder,
    lyricsWithheld: lyricsWithheld ?? this.lyricsWithheld,
    lyricsSearchable: lyricsSearchable ?? this.lyricsSearchable,
    videoWithheld: videoWithheld ?? this.videoWithheld,
  );

  bool get isValidRemote =>
      id.isNotEmpty &&
      title.isNotEmpty &&
      deity.isNotEmpty &&
      (youtubeVideoId.isNotEmpty || lyrics.isNotEmpty || lyricsWithheld);

  /// True when any tag classifies this devotional as an aarti (including
  /// Kakad Aarti, Dhoop Aarti, Deeparti, Karpuraarti).
  bool get isAarti => tags.any((t) {
    final s = t.trim().toLowerCase();
    return s == 'aarti' ||
        s == 'kakad aarti' ||
        s == 'kakadaarti' ||
        s == 'dhoop aarti' ||
        s == 'deeparti' ||
        s == 'karpuraarti';
  });

  /// True only when at least one audio/video source is configured.
  bool get hasPlayableMedia =>
      youtubeVideoId.trim().isNotEmpty ||
      backupVideoIds.any((id) => id.trim().isNotEmpty);

  /// Genuine devotional content type label derived from [tags].
  String primaryTypeLabel(String localeCode) {
    final lower = tags.map((t) => t.trim().toLowerCase()).toList();
    String pick(String en, String hi, String mr) => switch (localeCode) {
      'hi' => hi,
      'mr' => mr,
      _ => en,
    };
    if (isAarti) return pick('Aarti', 'आरती', 'आरती');
    if (lower.contains('abhang')) return pick('Abhang', 'अभंग', 'अभंग');
    if (lower.contains('chalisa')) return pick('Chalisa', 'चालीसा', 'चालीसा');
    if (lower.contains('bhajan') ||
        lower.contains('kirtan') ||
        lower.contains('dhun')) {
      return pick('Bhajan', 'भजन', 'भजन');
    }
    if (lower.contains('stotra') || lower.contains('stuti'))
      return pick('Stotra', 'स्तोत्र', 'स्तोत्र');
    if (lower.contains('mantra') ||
        lower.contains('shloka') ||
        lower.contains('namavani')) {
      return pick('Mantra', 'मंत्र', 'मंत्र');
    }
    if (lower.contains('prarthana'))
      return pick('Prarthana', 'प्रार्थना', 'प्रार्थना');
    if (tags.isNotEmpty) return tags.first;
    return pick('Prayer', 'प्रार्थना', 'प्रार्थना');
  }

  /// Localized display label for [language] when set, independent of UI locale.
  String? languageBadge(String uiLocale) {
    final code = language.trim().toLowerCase();
    if (code.isEmpty) return null;
    String pick(String en, String hi, String mr) => switch (uiLocale) {
      'hi' => hi,
      'mr' => mr,
      _ => en,
    };
    return switch (code) {
      'mr' => pick('Marathi', 'मराठी', 'मराठी'),
      'hi' => pick('Hindi', 'हिंदी', 'हिंदी'),
      'sa' => pick('Sanskrit', 'संस्कृत', 'संस्कृत'),
      'gu' => pick('Gujarati', 'गुजराती', 'गुजराती'),
      'rj' => pick('Rajasthani', 'राजस्थानी', 'राजस्थानी'),
      'ta' => pick('Tamil', 'तमिल', 'तमिळ'),
      'en' => pick('English', 'अंग्रेज़ी', 'इंग्रजी'),
      _ => code.toUpperCase(),
    };
  }

  /// Localized language label for lists/pickers, falling back to an explicit
  /// unspecified label when [language] metadata is missing.
  String languageLabelOrUnspecified(String uiLocale) =>
      languageBadge(uiLocale) ??
      switch (uiLocale) {
        'hi' => 'भाषा निर्दिष्ट नहीं',
        'mr' => 'भाषा नमूद नाही',
        _ => 'Language not specified',
      };

  /// Returns the localized title based on locale code.
  String localizedTitle(String localeCode) {
    switch (localeCode) {
      case 'hi':
        return titleHi.isNotEmpty ? titleHi : title;
      case 'mr':
        return titleMr.isNotEmpty ? titleMr : title;
      default:
        return title;
    }
  }

  /// Returns the localized deity name based on locale code.
  String localizedDeity(String localeCode) {
    switch (localeCode) {
      case 'hi':
        return deityHi.isNotEmpty ? deityHi : deity;
      case 'mr':
        return deityMr.isNotEmpty ? deityMr : deity;
      default:
        return deity;
    }
  }

  /// Returns the localized description / about text based on locale code.
  String localizedAbout(String localeCode) {
    switch (localeCode) {
      case 'hi':
        return aboutHi.isNotEmpty
            ? aboutHi
            : (aboutMr.isNotEmpty ? aboutMr : about);
      case 'mr':
        return aboutMr.isNotEmpty
            ? aboutMr
            : (aboutHi.isNotEmpty ? aboutHi : about);
      default:
        return about.isNotEmpty
            ? about
            : (aboutMr.isNotEmpty ? aboutMr : aboutHi);
    }
  }

  /// Returns the active video ID, or the first backup if override is needed.
  String videoIdWithFallback(int fallbackIndex) {
    if (fallbackIndex == 0) return youtubeVideoId;
    final idx = fallbackIndex - 1;
    return (idx < backupVideoIds.length) ? backupVideoIds[idx] : youtubeVideoId;
  }

  /// Returns the canonical collection title for the deity, e.g. "Shri Gondavlekar Maharaj Aarti",
  /// "श्री गोंदवलेकर महाराज आरती", "Shri Swami Samarth Aarti", "Shri Gajanan Maharaj Aarti".
  String deityAartiTitle(String localeCode) {
    final name = localizedDeity(localeCode);
    return getDeityAartiTitle(
      deity,
      localeCode,
      localizedName: name == deity ? null : name,
    );
  }

  /// Static helper returning the canonical Deity Aarti collection title based on locale.
  /// [localizedName] is used for deities without a dedicated title below.
  static String getDeityAartiTitle(
    String deity,
    String localeCode, {
    String? localizedName,
  }) {
    final clean = deity.trim();
    switch (clean) {
      case 'Lord Ganesha':
      case 'Ganesh':
      case 'Ganesha':
        return localeCode == 'en' ? 'Shri Ganesh Aarti' : 'श्री गणेश आरती';
      case 'Lord Hanuman':
      case 'Hanuman':
        return localeCode == 'en' ? 'Shri Hanuman Aarti' : 'श्री हनुमान आरती';
      case 'Lord Shiva':
      case 'Shiva':
      case 'Shiv':
        return localeCode == 'en' ? 'Shri Shiv Aarti' : 'श्री शिव आरती';
      case 'Goddess Durga':
      case 'Durga':
        return localeCode == 'en' ? 'Shri Durga Aarti' : 'श्री दुर्गा आरती';
      case 'Lord Vitthal':
      case 'Vitthal':
        return localeCode == 'en'
            ? 'Shri Vitthal Aarti'
            : (localeCode == 'hi' ? 'श्री विट्ठल आरती' : 'श्री विठ्ठल आरती');
      case 'Lord Krishna':
      case 'Krishna':
        return localeCode == 'en' ? 'Shri Krishna Aarti' : 'श्री कृष्ण आरती';
      case 'Lord Rama':
      case 'Rama':
      case 'Ram':
        return localeCode == 'en' ? 'Shri Ram Aarti' : 'श्री राम आरती';
      case 'Lord Datta':
      case 'Datta':
      case 'Dattatreya':
        return localeCode == 'en'
            ? 'Shri Datta Aarti'
            : (localeCode == 'hi' ? 'श्री दत्तात्रेय आरती' : 'श्री दत्त आरती');
      case 'Goddess Lakshmi':
      case 'Lakshmi':
        return localeCode == 'en'
            ? 'Shri Mahalakshmi Aarti'
            : 'श्री महालक्ष्मी आरती';
      case 'Goddess Santoshi Mata':
      case 'Santoshi Mata':
        return localeCode == 'en'
            ? 'Shri Santoshi Mata Aarti'
            : 'श्री संतोषी माता आरती';
      case 'Goddess Tulsi':
      case 'Tulsi':
        return localeCode == 'en'
            ? 'Shri Tulsi Mata Aarti'
            : (localeCode == 'hi'
                  ? 'श्री तुलसी माता आरती'
                  : 'श्री तुळशी माता आरती');
      case 'Lord Vishnu':
      case 'Vishnu':
        return localeCode == 'en'
            ? 'Shri Vishnu Aarti'
            : (localeCode == 'hi' ? 'श्री विष्णु आरती' : 'श्री विष्णू आरती');
      case 'Lord Satyanarayan':
      case 'Satyanarayan':
        return localeCode == 'en'
            ? 'Shri Satyanarayan Aarti'
            : 'श्री सत्यनारायण आरती';
      case 'Lord Venkatesh':
      case 'Venkatesh':
      case 'Balaji':
        return localeCode == 'en'
            ? 'Shri Venkatesh Aarti'
            : (localeCode == 'hi' ? 'श्री वेंकटेश आरती' : 'श्री व्यंकटेश आरती');
      case 'Lord Khandoba':
      case 'Khandoba':
        return localeCode == 'en' ? 'Shri Khandoba Aarti' : 'श्री खंडोबा आरती';
      case 'Lord Shani':
      case 'Shani':
        return localeCode == 'en'
            ? 'Shri Shani Dev Aarti'
            : (localeCode == 'hi' ? 'श्री शनि देव आरती' : 'श्री शनिदेव आरती');
      case 'Sai Baba':
        return localeCode == 'en'
            ? 'Shri Sai Baba Aarti'
            : (localeCode == 'hi'
                  ? 'श्री साईं बाबा आरती'
                  : 'श्री साई बाबा आरती');
      case 'Gajanan Maharaj':
      case 'Shri Gajanan Maharaj':
        return localeCode == 'en'
            ? 'Shri Gajanan Maharaj Aarti'
            : 'श्री गजानन महाराज आरती';
      case 'Sant':
        return localeCode == 'en' ? 'Sant Aarti Sangrah' : 'संत आरती संग्रह';
      case 'Lord Siddhanath':
      case 'Siddhanath':
        return localeCode == 'en'
            ? 'Shri Siddhanath Aarti'
            : 'श्री सिद्धनाथ आरती';
      case 'Goddess Renuka Mata':
      case 'Renuka Mata':
        return localeCode == 'en'
            ? 'Shri Renuka Mata Aarti'
            : 'श्री रेणुका माता आरती';
      case 'Sant Balumama':
      case 'Balumama':
        return localeCode == 'en'
            ? 'Shri Balumama Aarti'
            : (localeCode == 'hi'
                  ? 'श्री बालूमामा आरती'
                  : 'श्री बाळूमामा आरती');
      case 'Gondavalekar Maharaj':
      case 'Gondavlekar Maharaj':
      case 'Brahmachaitanya Gondavalekar Maharaj':
        return localeCode == 'en'
            ? 'Shri Gondavlekar Maharaj Aarti'
            : 'श्री गोंदवलेकर महाराज आरती';
      case 'Navnath':
        return localeCode == 'en' ? 'Shri Navnath Aarti' : 'श्री नवनाथ आरती';
      case 'Swami Samarth':
      case 'Shri Swami Samarth':
        return localeCode == 'en'
            ? 'Shri Swami Samarth Aarti'
            : 'श्री स्वामी समर्थ आरती';
      case 'Lord Bhairavnath':
      case 'Bhairavnath':
        return localeCode == 'en'
            ? 'Shri Bhairavnath Aarti'
            : (localeCode == 'hi'
                  ? 'श्री कालभैरव आरती'
                  : 'श्री काळभैरवनाथ आरती');
      case 'Chandra Dev':
      case 'Chandra':
        return localeCode == 'en'
            ? 'Shri Chandra Dev Aarti'
            : 'श्री चंद्र देव आरती';
      case 'Goddess Narmada':
      case 'Narmada':
        return localeCode == 'en'
            ? 'Shri Narmada Mata Aarti'
            : 'श्री नर्मदा माता आरती';
      case 'Goddess Ganga':
      case 'Ganga':
        return localeCode == 'en'
            ? 'Shri Ganga Mata Aarti'
            : 'श्री गंगा माता आरती';
      case 'Surya Dev':
      case 'Surya':
        return localeCode == 'en'
            ? 'Shri Surya Dev Aarti'
            : 'श्री सूर्य देव आरती';
      case 'Goddess Gayatri':
      case 'Gayatri':
        return localeCode == 'en'
            ? 'Shri Gayatri Mata Aarti'
            : 'श्री गायत्री माता आरती';
      case 'Khatu Shyam':
      case 'Lord Khatu Shyam':
      case 'Shyam Baba':
        return localeCode == 'en'
            ? 'Shri Khatu Shyam Aarti'
            : 'श्री खाटू श्याम आरती';
      case 'Mahakal':
      case 'Lord Mahakal':
      case 'Mahakaleshwar':
        return localeCode == 'en' ? 'Shri Mahakal Aarti' : 'श्री महाकाल आरती';
      default:
        if (localeCode == 'en') return '$deity Aarti';
        return localizedName != null
            ? '$localizedName आरती'
            : 'श्री $deity आरती';
    }
  }
}
