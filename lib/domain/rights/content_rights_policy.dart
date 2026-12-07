import '../entities/aarti_item.dart';
import '../entities/jaap_mantra.dart';
import '../entities/lyric_stanza.dart';
import 'lyric_fingerprint.dart';

/// Approval the server published for one text digest (only sent while
/// enforcement is on for the app).
class ApprovedText {
  final Set<String> uses;
  final DateTime? until;
  final Set<String> pages;

  const ApprovedText({
    required this.uses,
    this.until,
    this.pages = const {'*'},
  });

  factory ApprovedText.fromJson(Map<String, dynamic> json) => ApprovedText(
    uses: {for (final u in (json['uses'] as List? ?? const [])) '$u'},
    until: DateTime.tryParse('${json['until'] ?? ''}'),
    pages: {
      for (final p in (json['pages'] as List? ?? const ['*'])) '$p',
    },
  );

  Map<String, dynamic> toJson() => {
    'uses': uses.toList()..sort(),
    'until': until?.toUtc().toIso8601String(),
    'pages': pages.toList()..sort(),
  };

  bool allows(String use, String pageId, DateTime now) {
    if (!uses.contains(use)) return false;
    if (until != null && !now.isBefore(until!)) return false;
    return pages.contains('*') ||
        pages.contains(pageId) ||
        pages.any((p) => _basePageId(p) == pageId);
  }
}

/// Outcome for one page. Roman text and translations are linked to the
/// original: when the original is withheld they are withheld too.
class RightsVerdict {
  final bool pageAvailable;
  final bool lyricsShown;
  final bool romanShown;
  final bool videoAllowed;
  final bool searchable;
  final bool offlineAllowed;
  final Map<String, bool> linkedShown;
  final String reason;

  const RightsVerdict({
    required this.pageAvailable,
    required this.lyricsShown,
    required this.romanShown,
    required this.videoAllowed,
    required this.searchable,
    required this.offlineAllowed,
    this.linkedShown = const {},
    this.reason = '',
  });

  static const open = RightsVerdict(
    pageAvailable: true,
    lyricsShown: true,
    romanShown: true,
    videoAllowed: true,
    searchable: true,
    offlineAllowed: true,
  );

  bool linked(String key) => linkedShown[key] ?? lyricsShown;
}

/// Client copy of `/api/v1/content-policy`.
///
/// Precedence matches the server: pauses first, then text awaiting approval,
/// then (only with enforcement on) text without a current approval.
class ContentRightsPolicy {
  final String version;
  final bool enforcement;
  final Map<String, Set<String>> pausedPages;
  final Set<String> heldLyricsPages;
  final Set<String> heldRomanPages;
  final Set<String> pausedDigests;
  final Set<String> pendingDigests;
  final Set<String> pausedVideoIds;
  final Map<String, ApprovedText> approved;
  final int refreshAfterSeconds;
  final DateTime? generatedAt;

  const ContentRightsPolicy({
    this.version = '',
    this.enforcement = false,
    this.pausedPages = const {},
    this.heldLyricsPages = const {},
    this.heldRomanPages = const {},
    this.pausedDigests = const {},
    this.pendingDigests = const {},
    this.pausedVideoIds = const {},
    this.approved = const {},
    this.refreshAfterSeconds = 900,
    this.generatedAt,
  });

  static const empty = ContentRightsPolicy();

  factory ContentRightsPolicy.fromJson(Map<String, dynamic> json) {
    Set<String> strings(Object? raw) => {
      if (raw is List)
        for (final e in raw) '$e'.trim(),
    }..remove('');
    final pages = <String, Set<String>>{};
    final rawPages = json['pausedPages'];
    if (rawPages is Map) {
      rawPages.forEach((k, v) => pages['$k'] = strings(v));
    }
    final approved = <String, ApprovedText>{};
    final rawApproved = json['approved'];
    if (rawApproved is Map) {
      rawApproved.forEach((k, v) {
        if (v is Map) {
          approved['$k'] = ApprovedText.fromJson(Map<String, dynamic>.from(v));
        }
      });
    }
    final refresh = json['refreshAfterSeconds'];
    return ContentRightsPolicy(
      version: '${json['version'] ?? ''}',
      enforcement: json['enforcement'] == true,
      pausedPages: pages,
      heldLyricsPages: strings(json['heldLyricsPages']),
      heldRomanPages: strings(json['heldRomanPages']),
      pausedDigests: strings(json['pausedDigests']),
      pendingDigests: strings(json['pendingDigests']),
      pausedVideoIds: strings(json['pausedVideoIds']),
      approved: approved,
      refreshAfterSeconds: refresh is num && refresh >= 60
          ? refresh.toInt()
          : 900,
      generatedAt: DateTime.tryParse('${json['generatedAt'] ?? ''}'),
    );
  }

  Map<String, dynamic> toJson() => {
    'schema': 1,
    'version': version,
    'enforcement': enforcement,
    'pausedPages': {
      for (final e in pausedPages.entries) e.key: e.value.toList()..sort(),
    },
    'heldLyricsPages': heldLyricsPages.toList()..sort(),
    'heldRomanPages': heldRomanPages.toList()..sort(),
    'pausedDigests': pausedDigests.toList()..sort(),
    'pendingDigests': pendingDigests.toList()..sort(),
    'pausedVideoIds': pausedVideoIds.toList()..sort(),
    'approved': {for (final e in approved.entries) e.key: e.value.toJson()},
    'refreshAfterSeconds': refreshAfterSeconds,
    if (generatedAt != null) 'generatedAt': generatedAt!.toIso8601String(),
  };

  /// Nothing to withhold: skips hashing entirely.
  bool get isNeutral =>
      !enforcement &&
      pausedPages.isEmpty &&
      heldLyricsPages.isEmpty &&
      heldRomanPages.isEmpty &&
      pausedDigests.isEmpty &&
      pendingDigests.isEmpty &&
      pausedVideoIds.isEmpty;

  /// Pause scopes for [pageId]. A pause on a duplicate-id page (`song:x#2`)
  /// applies to every page with that id, since the app cannot tell them apart.
  Set<String> pauseScopesFor(String pageId) {
    final base = _basePageId(pageId);
    final out = <String>{
      ...?pausedPages[pageId],
      if (heldLyricsPages.contains(pageId) || heldLyricsPages.contains(base))
        'lyrics',
      if (heldRomanPages.contains(pageId) || heldRomanPages.contains(base))
        'roman',
    };
    for (final e in pausedPages.entries) {
      if (_basePageId(e.key) == pageId) out.addAll(e.value);
    }
    return out;
  }

  bool isPagePaused(String pageId) => pauseScopesFor(pageId).contains('page');

  bool _textAllowed(String digest, String pageId, String use, DateTime now) {
    if (digest.isEmpty) return true;
    if (pausedDigests.contains(digest) || pendingDigests.contains(digest)) {
      return false;
    }
    if (!enforcement) return true;
    return approved[digest]?.allows(use, pageId, now) ?? false;
  }

  String _textReason(String digest, String pageId, DateTime now) {
    if (pausedDigests.contains(digest)) return 'paused_version';
    if (pendingDigests.contains(digest)) return 'pending_review';
    if (enforcement) {
      final a = approved[digest];
      if (a == null) return 'not_approved';
      if (a.until != null && !now.isBefore(a.until!)) return 'expired';
      return 'out_of_scope';
    }
    return '';
  }

  /// Verdict for a page. [linked] maps a key (e.g. `translation:mr`) to the
  /// text of a translation or other derived text linked to the original.
  RightsVerdict evaluate({
    required String pageId,
    String originalDigest = '',
    String romanDigest = '',
    Map<String, String> linked = const {},
    Iterable<String> videoIds = const [],
    DateTime? now,
  }) {
    if (isNeutral) return RightsVerdict.open;
    final at = now ?? DateTime.now();
    final scopes = pauseScopesFor(pageId);
    if (scopes.contains('page')) {
      return const RightsVerdict(
        pageAvailable: false,
        lyricsShown: false,
        romanShown: false,
        videoAllowed: false,
        searchable: false,
        offlineAllowed: false,
        reason: 'paused_page',
      );
    }
    final videoAllowed =
        !scopes.contains('video') &&
        !videoIds.any((v) => pausedVideoIds.contains(v.trim()));
    final lyricsPaused = scopes.contains('lyrics');
    final romanPaused = lyricsPaused || scopes.contains('roman');
    final lyricsShown =
        !lyricsPaused && _textAllowed(originalDigest, pageId, 'display', at);
    final reason = lyricsPaused
        ? 'paused_lyrics'
        : (lyricsShown ? '' : _textReason(originalDigest, pageId, at));
    bool linkedOk(String digest) =>
        lyricsShown && _textAllowed(digest, pageId, 'display', at);
    return RightsVerdict(
      pageAvailable: true,
      lyricsShown: lyricsShown,
      romanShown: !romanPaused && linkedOk(romanDigest),
      videoAllowed: videoAllowed,
      searchable:
          lyricsShown && _textAllowed(originalDigest, pageId, 'search', at),
      offlineAllowed:
          lyricsShown && _textAllowed(originalDigest, pageId, 'offline', at),
      linkedShown: {for (final e in linked.entries) e.key: linkedOk(e.value)},
      reason: reason,
    );
  }

  RightsVerdict verdictForItem(AartiItem item, {DateTime? now}) {
    if (isNeutral) return RightsVerdict.open;
    return evaluate(
      pageId: songPageId(item),
      originalDigest: originalDigestOf(item.lyrics),
      romanDigest: romanDigestOf(item.lyrics),
      videoIds: [item.youtubeVideoId, ...item.backupVideoIds],
      now: now,
    );
  }

  /// [item] with withheld text and paused video removed. A paused page keeps
  /// its id and title but loses all text and video; callers listing pages
  /// should drop it via [applyToCatalog].
  AartiItem gateItem(AartiItem item, {DateTime? now}) {
    if (isNeutral) return item;
    final v = verdictForItem(item, now: now);
    if (v.lyricsShown && v.romanShown && v.videoAllowed && v.searchable) {
      return item;
    }
    List<LyricStanza>? lyrics;
    if (!v.lyricsShown) {
      lyrics = const [];
    } else if (!v.romanShown &&
        item.lyrics.any((s) => s.transliteration.isNotEmpty)) {
      lyrics = [
        for (final s in item.lyrics)
          LyricStanza(
            startTimeMs: s.startTimeMs,
            devanagari: s.devanagari,
            transliteration: '',
          ),
      ];
    }
    return item.copyWithRights(
      lyrics: lyrics,
      youtubeVideoId: v.videoAllowed ? null : '',
      backupVideoIds: v.videoAllowed ? null : const [],
      lyricsWithheld:
          item.lyricsWithheld || (!v.lyricsShown && item.lyrics.isNotEmpty),
      lyricsSearchable: v.searchable,
    );
  }

  /// Catalog for lists and search: paused pages removed, the rest gated.
  List<AartiItem> applyToCatalog(List<AartiItem> items, {DateTime? now}) {
    if (isNeutral) return items;
    final at = now ?? DateTime.now();
    return [
      for (final item in items)
        if (!isPagePaused(songPageId(item))) gateItem(item, now: at),
    ];
  }
}

String jaapPageId(JaapMantra mantra) => 'jaap:${mantra.id}';

/// Verdict for a jaap mantra page (original plus linked Roman text).
RightsVerdict jaapVerdict(ContentRightsPolicy policy, JaapMantra mantra) {
  if (policy.isNeutral) return RightsVerdict.open;
  return policy.evaluate(
    pageId: jaapPageId(mantra),
    originalDigest: lyricPageDigest([mantra.devanagari]),
    romanDigest: lyricPageDigest([mantra.transliteration]),
  );
}

/// Page id used by the rights inventory for an aarti/bhajan page.
String songPageId(AartiItem item) => 'song:${item.id}';

String _basePageId(String pageId) {
  final hash = pageId.indexOf('#');
  return hash < 0 ? pageId : pageId.substring(0, hash);
}
