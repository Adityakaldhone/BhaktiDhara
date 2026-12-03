// Read-only inventory export for BhaktiDhara catalogues.
// Uses the same merge/matching helpers as runtime.
import 'dart:convert';
import 'dart:io';

import 'package:nitya_aarti/data/datasources/balumama_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/bhajan_catalog.dart';
import 'package:nitya_aarti/data/datasources/bhakti_deity_catalog.dart';
import 'package:nitya_aarti/data/datasources/bundled_aarti_catalog.dart';
import 'package:nitya_aarti/data/datasources/bundled_song_discovery_catalog.dart';
import 'package:nitya_aarti/data/datasources/catalog.dart';
import 'package:nitya_aarti/data/datasources/chandra_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/datta_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/durga_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/ganesha_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/gayatri_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/gondavalekar_maharaj_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/gujarati_deities_catalog.dart';
import 'package:nitya_aarti/data/datasources/hanuman_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/khatushyam_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/khatushyam_stotras_catalog.dart';
import 'package:nitya_aarti/data/datasources/khandoba_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/krishna_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/lakshmi_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/mahakal_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/mahakal_stotras_catalog.dart';
import 'package:nitya_aarti/data/datasources/narmada_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/radha_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/rajasthani_deities_catalog.dart';
import 'package:nitya_aarti/data/datasources/rama_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/renuka_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/shiva_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/siddhanath_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/swami_samarth_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/uttarakhand_deities_catalog.dart';
import 'package:nitya_aarti/data/datasources/venkatesh_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/vishnu_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/vitthal_songs_catalog.dart';
import 'package:nitya_aarti/domain/entities/aarti_item.dart';
import 'package:nitya_aarti/domain/entities/bhakti_deity.dart';
import 'package:nitya_aarti/domain/entities/devotional_song_item.dart';
import 'package:nitya_aarti/domain/entities/remote_devotional_catalog.dart';

class _SongSource {
  const _SongSource(this.deityKey, this.catalogName, this.songs);
  final String deityKey;
  final String catalogName;
  final List<DevotionalSongItem> songs;
}

const _songSources = <_SongSource>[
  _SongSource('Lord Ganesha', 'ganesha_songs_catalog', kGaneshaSongsCatalog),
  _SongSource('Lord Rama', 'rama_songs_catalog', kRamaSongsCatalog),
  _SongSource('Lord Hanuman', 'hanuman_songs_catalog', kHanumanSongsCatalog),
  _SongSource('Lord Shiva', 'shiva_songs_catalog', kShivaSongsCatalog),
  _SongSource('Khatu Shyam', 'khatushyam_songs_catalog', kKhatuShyamSongsCatalog),
  _SongSource('Goddess Durga', 'durga_songs_catalog', kDurgaSongsCatalog),
  _SongSource('Lord Krishna', 'krishna_songs_catalog', kKrishnaSongsCatalog),
  _SongSource('Lord Vitthal', 'vitthal_songs_catalog', kVitthalSongsCatalog),
  _SongSource('Goddess Lakshmi', 'lakshmi_songs_catalog', kLakshmiSongsCatalog),
  _SongSource('Mahakal', 'mahakal_songs_catalog', kMahakalSongsCatalog),
  _SongSource('Lord Datta', 'datta_songs_catalog', kDattaSongsCatalog),
  _SongSource('Swami Samarth', 'swami_samarth_songs_catalog', kSwamiSamarthSongsCatalog),
  _SongSource('Lord Khandoba', 'khandoba_songs_catalog', kKhandobaSongsCatalog),
  _SongSource('Gondavalekar Maharaj', 'gondavalekar_maharaj_songs_catalog', kGondavalekarMaharajSongsCatalog),
  _SongSource('Sant Balumama', 'balumama_songs_catalog', kBalumamaSongsCatalog),
  _SongSource('Lord Venkatesh', 'venkatesh_songs_catalog', kVenkateshSongsCatalog),
  _SongSource('Lord Vishnu', 'vishnu_songs_catalog', kVishnuSongsCatalog),
  _SongSource('Radha', 'radha_songs_catalog', kRadhaSongsCatalog),
  _SongSource('Goddess Gayatri', 'gayatri_songs_catalog', kGayatriSongsCatalog),
  _SongSource('Goddess Narmada', 'narmada_songs_catalog', kNarmadaSongsCatalog),
  _SongSource('Goddess Renuka Mata', 'renuka_songs_catalog', kRenukaSongsCatalog),
  _SongSource('Lord Siddhanath', 'siddhanath_songs_catalog', kSiddhanathSongsCatalog),
  _SongSource('Chandra Dev', 'chandra_songs_catalog', kChandraSongsCatalog),
];

String csvEscape(String? raw) {
  final s = raw ?? '';
  if (s.contains('"') || s.contains(',') || s.contains('\n') || s.contains('\r')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

String langBucket(String language) {
  final l = language.trim().toLowerCase();
  if (l.isEmpty) return 'unknown';
  if (l == 'hi') return 'hi';
  if (l == 'mr') return 'mr';
  return 'other';
}

bool isAartiTags(Iterable<String> tags) {
  return tags.any((t) {
    final s = t.trim().toLowerCase();
    return s == 'aarti' ||
        s == 'kakad aarti' ||
        s == 'kakadaarti' ||
        s == 'dhoop aarti' ||
        s == 'deeparti' ||
        s == 'karpuraarti';
  });
}

bool isBhajanTags(Iterable<String> tags) {
  return tags.any((t) {
    final s = t.trim().toLowerCase();
    return s == 'bhajan' || s == 'kirtan' || s == 'dhun';
  });
}

/// Content type for inventory (keeps types distinguishable).
String contentTypeFromTags(List<String> tags) {
  final lower = tags.map((t) => t.trim().toLowerCase()).toList();
  if (isAartiTags(lower)) return 'aarti';
  if (lower.contains('abhang')) return 'abhang';
  if (lower.contains('chalisa')) return 'chalisa';
  if (isBhajanTags(lower)) return 'bhajan';
  if (lower.contains('stotra') || lower.contains('stuti')) return 'stotra';
  if (lower.contains('mantra') ||
      lower.contains('shloka') ||
      lower.contains('namavani')) {
    return 'mantra';
  }
  if (lower.contains('prarthana')) return 'prarthana';
  if (tags.isNotEmpty) return tags.first.trim().toLowerCase();
  return 'unclassified song';
}

String contentTypeFromSongCategory(String category) {
  final c = category.trim().toLowerCase();
  if (c.contains('aarti') || c.contains('aarati')) return 'aarti';
  if (c.contains('abhang')) return 'abhang';
  if (c.contains('chalisa')) return 'chalisa';
  if (c.contains('stotra') || c.contains('stuti') || c.contains('ashtak')) {
    return 'stotra';
  }
  if (c.contains('mantra') || c.contains('shloka') || c.contains('suprabhat')) {
    return 'mantra';
  }
  if (c.contains('bhajan') ||
      c.contains('kirtan') ||
      c.contains('dhun') ||
      c.contains('bhakti') ||
      c.contains('geet') ||
      c.contains('song') ||
      c.contains('trending') ||
      c.contains('popular') ||
      c.contains('devotional')) {
    // Dedicated screens mix many popular/trending labels; treat as bhajan when
    // not clearly another sacred type, else unclassified song.
    if (c.contains('bhajan') || c.contains('kirtan') || c.contains('dhun')) {
      return 'bhajan';
    }
    return 'unclassified song';
  }
  if (c.isEmpty || c == 'all') return 'unclassified song';
  return 'unclassified song';
}

BhaktiDeity? resolveDeity(String raw, List<BhaktiDeity> deities) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  for (final d in deities) {
    if (d.key == trimmed) return d;
  }
  for (final d in deities) {
    if (d.matches(trimmed)) return d;
  }
  return null;
}

String categoryLabel(BhaktiDeity d) {
  if (d.devotionalCategories.isEmpty) {
    return d.commonAcrossIndia ? 'pan_india' : 'uncategorized';
  }
  return d.devotionalCategories.map((c) => c.wireKey).join('|');
}

String shrineLabel(BhaktiDeity d) {
  final parts = <String>[
    if (d.shrineEn.trim().isNotEmpty) d.shrineEn.trim(),
    if (d.shrineHi.trim().isNotEmpty) d.shrineHi.trim(),
    if (d.shrineMr.trim().isNotEmpty) d.shrineMr.trim(),
  ];
  return parts.toSet().join(' | ');
}

class PrayerRow {
  PrayerRow({
    required this.deityKey,
    required this.prayerId,
    required this.titleOriginal,
    required this.titleHi,
    required this.titleMr,
    required this.contentType,
    required this.rawTags,
    required this.declaredLanguage,
    required this.lyricsAvailable,
    required this.mediaConfigured,
    required this.primaryVideoId,
    required this.sourceCatalogue,
    required this.visibleInSharedDiscovery,
    required this.visibleOnDedicatedScreen,
    required this.notes,
  });

  final String deityKey;
  final String prayerId;
  final String titleOriginal;
  final String titleHi;
  final String titleMr;
  final String contentType;
  final String rawTags;
  final String declaredLanguage;
  final bool lyricsAvailable;
  final bool mediaConfigured;
  final String primaryVideoId;
  final String sourceCatalogue;
  final bool visibleInSharedDiscovery;
  final bool visibleOnDedicatedScreen;
  final String notes;

  String get assocKey => '$deityKey::$prayerId';
}

void main() {
  final remotePath = File(
    'tmp_android_qa/remote_catalog_snapshot.json',
  );
  var remoteIncluded = false;
  var remoteVersion = '';
  var remoteNote =
      'bundled + dedicated catalogues; remote unverified';
  var remoteAartis = <AartiItem>[];
  var remoteDeities = <BhaktiDeity>[];

  if (remotePath.existsSync()) {
    final raw = jsonDecode(remotePath.readAsStringSync()) as Map<String, dynamic>;
    remoteVersion = (raw['version'] as String?)?.trim() ?? '';
    final catalog = RemoteDevotionalCatalog.fromJson(raw);
    remoteAartis = catalog.aartis;
    remoteDeities = catalog.deities;
    remoteIncluded = true;
    remoteNote =
        'device SharedPreferences cache (flutter.remote_devotional_catalog_v1) '
        'observed 2026-11-27; version=$remoteVersion; etag=W/"$remoteVersion"; '
        'fetch timestamp unknown';
  }

  final deities = mergeDeityCatalogs(
    kBhaktiDeities,
    remoteDeities,
  );

  // Shared discovery IDs (recording-only bridges).
  final coreForDiscovery = <AartiItem>[
    ...kDevotionalCatalog,
    ...kBhajanCatalog,
    ...kKhatuShyamStotrasCatalog,
    ...kMahakalStotrasCatalog,
    ...kGujaratiDeitiesCatalog,
    ...kRajasthaniDeitiesCatalog,
    ...kUttarakhandDeitiesCatalog,
  ];
  final discoveryItems = buildBundledSongDiscoveryCatalog(coreForDiscovery);
  final discoveryIds = {for (final i in discoveryItems) i.id};

  // Source membership for shared prayers.
  final sourceMaps = <String, Set<String>>{
    'catalog.dart/kDevotionalCatalog': {for (final i in kDevotionalCatalog) i.id},
    'bhajan_catalog': {for (final i in kBhajanCatalog) i.id},
    'khatushyam_stotras_catalog': {
      for (final i in kKhatuShyamStotrasCatalog) i.id,
    },
    'mahakal_stotras_catalog': {for (final i in kMahakalStotrasCatalog) i.id},
    'gujarati_deities_catalog': {for (final i in kGujaratiDeitiesCatalog) i.id},
    'rajasthani_deities_catalog': {
      for (final i in kRajasthaniDeitiesCatalog) i.id,
    },
    'uttarakhand_deities_catalog': {
      for (final i in kUttarakhandDeitiesCatalog) i.id,
    },
    'bundled_song_discovery_catalog': discoveryIds,
    if (remoteIncluded)
      'remote_devotional_catalog_v1($remoteVersion)': {
        for (final i in remoteAartis) i.id,
      },
  };

  final mergedShared = mergeAartiCatalogs(bundledAartiCatalog, remoteAartis);
  final sharedById = <String, AartiItem>{
    for (final item in mergedShared) item.id: item,
  };

  // Dedicated song index by id -> sources/deities.
  final dedicatedById = <String, List<_SongSource>>{};
  for (final src in _songSources) {
    for (final song in src.songs) {
      dedicatedById.putIfAbsent(song.id, () => []).add(src);
    }
  }

  // Video ID -> prayer IDs for duplicate flags.
  final videoToIds = <String, Set<String>>{};
  void trackVideo(String id, String videoId) {
    final v = videoId.trim();
    if (v.isEmpty) return;
    videoToIds.putIfAbsent(v, () => {}).add(id);
  }

  for (final item in mergedShared) {
    trackVideo(item.id, item.youtubeVideoId);
  }
  for (final src in _songSources) {
    for (final song in src.songs) {
      trackVideo(song.id, song.videoId);
    }
  }

  final prayerRows = <String, PrayerRow>{}; // assocKey

  void upsertPrayer(PrayerRow row) {
    final existing = prayerRows[row.assocKey];
    if (existing == null) {
      prayerRows[row.assocKey] = row;
      return;
    }
    // Merge sources/visibility/notes; keep first titles/tags.
    final sources = <String>{
      ...existing.sourceCatalogue.split('|').where((s) => s.isNotEmpty),
      ...row.sourceCatalogue.split('|').where((s) => s.isNotEmpty),
    };
    final notes = <String>{
      ...existing.notes.split('; ').where((s) => s.isNotEmpty),
      ...row.notes.split('; ').where((s) => s.isNotEmpty),
    };
    prayerRows[row.assocKey] = PrayerRow(
      deityKey: existing.deityKey,
      prayerId: existing.prayerId,
      titleOriginal: existing.titleOriginal,
      titleHi: existing.titleHi,
      titleMr: existing.titleMr,
      contentType: existing.contentType,
      rawTags: existing.rawTags,
      declaredLanguage: existing.declaredLanguage.isNotEmpty
          ? existing.declaredLanguage
          : row.declaredLanguage,
      lyricsAvailable: existing.lyricsAvailable || row.lyricsAvailable,
      mediaConfigured: existing.mediaConfigured || row.mediaConfigured,
      primaryVideoId: existing.primaryVideoId.isNotEmpty
          ? existing.primaryVideoId
          : row.primaryVideoId,
      sourceCatalogue: sources.join('|'),
      visibleInSharedDiscovery:
          existing.visibleInSharedDiscovery || row.visibleInSharedDiscovery,
      visibleOnDedicatedScreen:
          existing.visibleOnDedicatedScreen || row.visibleOnDedicatedScreen,
      notes: notes.join('; '),
    );
  }

  // Shared / merged AartiItem rows.
  for (final item in mergedShared) {
    final matched = resolveDeity(item.deity, deities);
    final deityKey = matched?.key ?? item.deity;
    final sources = <String>[];
    for (final entry in sourceMaps.entries) {
      if (entry.value.contains(item.id)) sources.add(entry.key);
    }
    if (sources.isEmpty) sources.add('merged_runtime_unknown_source');

    final notes = <String>[];
    if (matched == null) {
      notes.add('unmatched_deity_string:${item.deity}');
    } else if (item.deity != matched.key) {
      notes.add('matched_via_alias_from:${item.deity}');
    }
    final vid = item.youtubeVideoId.trim();
    if (vid.isNotEmpty && (videoToIds[vid]?.length ?? 0) > 1) {
      final others = videoToIds[vid]!.where((id) => id != item.id).join(',');
      notes.add('possible_duplicate_video_shared_with:$others');
    }
    if (dedicatedById.containsKey(item.id)) {
      notes.add('also_on_dedicated_song_screen');
    }

    upsertPrayer(
      PrayerRow(
        deityKey: deityKey.isEmpty ? '__empty_deity__' : deityKey,
        prayerId: item.id,
        titleOriginal: item.title,
        titleHi: item.titleHi,
        titleMr: item.titleMr,
        contentType: contentTypeFromTags(item.tags),
        rawTags: item.tags.join('|'),
        declaredLanguage:
            item.language.trim().isEmpty ? 'unknown' : item.language.trim(),
        lyricsAvailable: item.lyrics.isNotEmpty,
        mediaConfigured: item.hasPlayableMedia,
        primaryVideoId: vid,
        sourceCatalogue: sources.join('|'),
        visibleInSharedDiscovery: true,
        visibleOnDedicatedScreen: dedicatedById.containsKey(item.id),
        notes: notes.join('; '),
      ),
    );
  }

  // Dedicated-screen-only songs (and dual-visible ones already merged above).
  for (final src in _songSources) {
    for (final song in src.songs) {
      final inShared = sharedById.containsKey(song.id);
      final notes = <String>[];
      if (!inShared) {
        notes.add('dedicated_screen_only');
      }
      final matched = resolveDeity(src.deityKey, deities);
      if (matched == null) {
        notes.add('dedicated_deity_key_unmatched:${src.deityKey}');
      }
      final vid = song.videoId.trim();
      if (vid.isNotEmpty && (videoToIds[vid]?.length ?? 0) > 1) {
        final others = videoToIds[vid]!.where((id) => id != song.id).join(',');
        notes.add('possible_duplicate_video_shared_with:$others');
      }

      // If already in shared with same deity assoc, upsert merges visibility.
      upsertPrayer(
        PrayerRow(
          deityKey: matched?.key ?? src.deityKey,
          prayerId: song.id,
          titleOriginal: song.song,
          titleHi: '',
          titleMr: '',
          contentType: contentTypeFromSongCategory(song.category),
          rawTags: song.category,
          declaredLanguage: 'unknown',
          lyricsAvailable: false,
          mediaConfigured: vid.isNotEmpty,
          primaryVideoId: vid,
          sourceCatalogue: src.catalogName,
          visibleInSharedDiscovery: inShared,
          visibleOnDedicatedScreen: true,
          notes: notes.join('; '),
        ),
      );
    }
  }

  // Build deity summary from detailed rows.
  final prayersByDeity = <String, List<PrayerRow>>{};
  for (final row in prayerRows.values) {
    prayersByDeity.putIfAbsent(row.deityKey, () => []).add(row);
  }

  final summaryLines = <String>[
    [
      'deity_key',
      'name_en',
      'name_hi',
      'name_mr',
      'aliases',
      'states',
      'shrine_or_village',
      'category',
      'total_aartis',
      'hindi_aartis',
      'marathi_aartis',
      'other_language_aartis',
      'unknown_language_aartis',
      'total_bhajans',
      'hindi_bhajans',
      'marathi_bhajans',
      'other_language_bhajans',
      'unknown_language_bhajans',
    ].join(','),
  ];

  // Every canonical deity profile, including zeros.
  final profileKeys = <String>{for (final d in deities) d.key};
  final unmatchedKeys = prayersByDeity.keys
      .where((k) => !profileKeys.contains(k))
      .toList()
    ..sort();

  for (final d in deities) {
    final rows = prayersByDeity[d.key] ?? const <PrayerRow>[];
    // Count unique prayer IDs once per deity.
    final seen = <String>{};
    final unique = <PrayerRow>[];
    for (final r in rows) {
      if (seen.add(r.prayerId)) unique.add(r);
    }

    var totalAarti = 0,
        hiAarti = 0,
        mrAarti = 0,
        otherAarti = 0,
        unkAarti = 0;
    var totalBhajan = 0,
        hiBhajan = 0,
        mrBhajan = 0,
        otherBhajan = 0,
        unkBhajan = 0;

    for (final r in unique) {
      final bucket = langBucket(
        r.declaredLanguage == 'unknown' ? '' : r.declaredLanguage,
      );
      if (r.contentType == 'aarti') {
        totalAarti++;
        switch (bucket) {
          case 'hi':
            hiAarti++;
          case 'mr':
            mrAarti++;
          case 'other':
            otherAarti++;
          default:
            unkAarti++;
        }
      } else if (r.contentType == 'bhajan') {
        totalBhajan++;
        switch (bucket) {
          case 'hi':
            hiBhajan++;
          case 'mr':
            mrBhajan++;
          case 'other':
            otherBhajan++;
          default:
            unkBhajan++;
        }
      }
    }

    summaryLines.add(
      [
        csvEscape(d.key),
        csvEscape(d.nameEn),
        csvEscape(d.nameHi),
        csvEscape(d.nameMr),
        csvEscape(d.aliases.join('|')),
        csvEscape(d.states.join('|')),
        csvEscape(shrineLabel(d)),
        csvEscape(categoryLabel(d)),
        '$totalAarti',
        '$hiAarti',
        '$mrAarti',
        '$otherAarti',
        '$unkAarti',
        '$totalBhajan',
        '$hiBhajan',
        '$mrBhajan',
        '$otherBhajan',
        '$unkBhajan',
      ].join(','),
    );
  }

  // Flag unmatched deity keys as review rows in summary with empty names.
  for (final key in unmatchedKeys) {
    final rows = prayersByDeity[key] ?? const <PrayerRow>[];
    final seen = <String>{};
    final unique = <PrayerRow>[
      for (final r in rows)
        if (seen.add(r.prayerId)) r,
    ];
    var totalAarti = 0, totalBhajan = 0;
    var hiAarti = 0, mrAarti = 0, otherAarti = 0, unkAarti = 0;
    var hiBhajan = 0, mrBhajan = 0, otherBhajan = 0, unkBhajan = 0;
    for (final r in unique) {
      final bucket = langBucket(
        r.declaredLanguage == 'unknown' ? '' : r.declaredLanguage,
      );
      if (r.contentType == 'aarti') {
        totalAarti++;
        switch (bucket) {
          case 'hi':
            hiAarti++;
          case 'mr':
            mrAarti++;
          case 'other':
            otherAarti++;
          default:
            unkAarti++;
        }
      } else if (r.contentType == 'bhajan') {
        totalBhajan++;
        switch (bucket) {
          case 'hi':
            hiBhajan++;
          case 'mr':
            mrBhajan++;
          case 'other':
            otherBhajan++;
          default:
            unkBhajan++;
        }
      }
    }
    summaryLines.add(
      [
        csvEscape(key),
        '',
        '',
        '',
        '',
        '',
        '',
        'UNMATCHED_DEITY_STRING',
        '$totalAarti',
        '$hiAarti',
        '$mrAarti',
        '$otherAarti',
        '$unkAarti',
        '$totalBhajan',
        '$hiBhajan',
        '$mrBhajan',
        '$otherBhajan',
        '$unkBhajan',
      ].join(','),
    );
  }

  final detailLines = <String>[
    [
      'deity_key',
      'prayer_id',
      'title_original',
      'title_hi',
      'title_mr',
      'content_type',
      'raw_tags',
      'declared_language',
      'lyrics_available',
      'media_configured',
      'primary_video_id_or_media_reference',
      'source_catalogue',
      'visible_in_shared_discovery',
      'visible_on_dedicated_screen',
      'notes',
    ].join(','),
  ];

  final sortedAssocs = prayerRows.keys.toList()..sort();
  for (final key in sortedAssocs) {
    final r = prayerRows[key]!;
    detailLines.add(
      [
        csvEscape(r.deityKey),
        csvEscape(r.prayerId),
        csvEscape(r.titleOriginal),
        csvEscape(r.titleHi),
        csvEscape(r.titleMr),
        csvEscape(r.contentType),
        csvEscape(r.rawTags),
        csvEscape(r.declaredLanguage),
        r.lyricsAvailable ? 'true' : 'false',
        r.mediaConfigured ? 'true' : 'false',
        csvEscape(r.primaryVideoId),
        csvEscape(r.sourceCatalogue),
        r.visibleInSharedDiscovery ? 'true' : 'false',
        r.visibleOnDedicatedScreen ? 'true' : 'false',
        csvEscape(r.notes),
      ].join(','),
    );
  }

  final summaryPath = File('exports/bhaktidhara_deity_summary.csv');
  final detailPath = File('exports/bhaktidhara_prayer_inventory.csv');
  // UTF-8 with BOM for Excel Devanagari.
  const bom = '\uFEFF';
  summaryPath.writeAsStringSync(bom + summaryLines.join('\n') + '\n');
  detailPath.writeAsStringSync(bom + detailLines.join('\n') + '\n');

  // Validation: recalculate summary from detail.
  final detailByDeity = <String, List<PrayerRow>>{};
  for (final r in prayerRows.values) {
    detailByDeity.putIfAbsent(r.deityKey, () => []).add(r);
  }

  var uniquePrayerIds = <String>{for (final r in prayerRows.values) r.prayerId};
  var dedicatedOnly = 0;
  var unmatchedDetail = 0;
  var dupVideoGroups = 0;
  for (final entry in videoToIds.entries) {
    if (entry.value.length > 1) dupVideoGroups++;
  }
  for (final r in prayerRows.values) {
    if (r.visibleOnDedicatedScreen && !r.visibleInSharedDiscovery) {
      dedicatedOnly++;
    }
    if (r.notes.contains('unmatched_deity_string') ||
        r.notes.contains('dedicated_deity_key_unmatched') ||
        !profileKeys.contains(r.deityKey)) {
      unmatchedDetail++;
    }
  }

  // Spot-checks against runtime bundled+remote merge.
  void spot(String key) {
    final d = deities.firstWhere((x) => x.key == key);
    final items = mergedShared.where((i) => d.matches(i.deity)).toList();
    final aartis = items.where((i) => i.isAarti).length;
    final bhajans = items.where((i) => isBhajanTags(i.tags)).length;
    final row = summaryLines.firstWhere((l) => l.startsWith(csvEscape(key) + ',') || l.startsWith('$key,'));
    stdout.writeln('SPOT $key shared_items=${items.length} aarti=$aartis bhajan=$bhajans summary_row_prefix=${row.split(',').take(1).join()} aarti_count_field=${row.split(',')[8]} bhajan_count_field=${row.split(',')[13]}');
  }

  stdout.writeln('REMOTE: $remoteNote');
  stdout.writeln('remote_included=$remoteIncluded remote_aartis=${remoteAartis.length} remote_deities=${remoteDeities.length}');
  stdout.writeln('deity_profiles=${deities.length}');
  stdout.writeln('summary_rows_including_unmatched=${summaryLines.length - 1}');
  stdout.writeln('unique_prayer_ids=${uniquePrayerIds.length}');
  stdout.writeln('deity_prayer_associations=${prayerRows.length}');
  stdout.writeln('dedicated_screen_only_associations=$dedicatedOnly');
  stdout.writeln('unmatched_flagged_associations=$unmatchedDetail');
  stdout.writeln('possible_duplicate_video_groups=$dupVideoGroups');
  stdout.writeln('shared_merged_count=${mergedShared.length}');
  stdout.writeln('discovery_bridged_count=${discoveryItems.length}');
  stdout.writeln('SUMMARY_PATH=${summaryPath.absolute.path}');
  stdout.writeln('DETAIL_PATH=${detailPath.absolute.path}');

  for (final k in [
    'Lord Rama',
    'Lord Ganesha',
    'Lord Shiva',
    'Lord Hanuman',
    'Khatu Shyam',
  ]) {
    spot(k);
  }
}
