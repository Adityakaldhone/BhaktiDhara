// Read-only export of every bundled page that can show lyric text, for the
// copyright review dry-run (`python -m app.rights.dry_run`).
//
//   dart run tool/export_lyric_pages.dart [--out exports/private/rights/bundled_lyric_pages.json]
//
// Text is exported exactly as compiled into this checkout: no trimming,
// normalisation or merging happens here. Grouping is done by the Python side.
import 'dart:convert';
import 'dart:io';

import 'package:nitya_aarti/data/datasources/balumama_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/bhajan_catalog.dart';
import 'package:nitya_aarti/data/datasources/bundled_aarti_catalog.dart';
import 'package:nitya_aarti/data/datasources/catalog.dart';
import 'package:nitya_aarti/data/datasources/chandra_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/datta_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/durga_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/ganesha_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/gayatri_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/gondavalekar_maharaj_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/gujarati_deities_catalog.dart';
import 'package:nitya_aarti/data/datasources/hanuman_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/hanuman_stotras_catalog.dart';
import 'package:nitya_aarti/data/datasources/jaap_mantra_catalog.dart';
import 'package:nitya_aarti/data/datasources/khandoba_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/khatushyam_aartis_catalog.dart';
import 'package:nitya_aarti/data/datasources/khatushyam_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/khatushyam_stotras_catalog.dart';
import 'package:nitya_aarti/data/datasources/krishna_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/lakshmi_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/mahakal_aartis_catalog.dart';
import 'package:nitya_aarti/data/datasources/mahakal_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/mahakal_stotras_catalog.dart';
import 'package:nitya_aarti/data/datasources/marathi_aarti_catalog.dart';
import 'package:nitya_aarti/data/datasources/narmada_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/popular_demanded_aartis_catalog.dart';
import 'package:nitya_aarti/data/datasources/puja_book/puja_book_catalog.dart';
import 'package:nitya_aarti/data/datasources/radha_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/rajasthani_deities_catalog.dart';
import 'package:nitya_aarti/data/datasources/rama_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/regional_lyrics_catalog.dart';
import 'package:nitya_aarti/data/datasources/renuka_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/shiva_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/siddhanath_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/swami_samarth_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/uttarakhand_deities_catalog.dart';
import 'package:nitya_aarti/data/datasources/venkatesh_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/vishnu_songs_catalog.dart';
import 'package:nitya_aarti/data/datasources/vitthal_songs_catalog.dart';
import 'package:nitya_aarti/domain/entities/aarti_item.dart';
import 'package:nitya_aarti/domain/entities/devotional_song_item.dart';
import 'package:nitya_aarti/domain/entities/lyric_stanza.dart';

const _ds = 'lib/data/datasources';

/// Most specific catalog first: an id is attributed to the first list that
/// contains it.
final _aartiSources = <(String, List<AartiItem>)>[
  ('marathi_aarti_catalog', kMarathiAartiCatalog),
  ('khatushyam_aartis_catalog', kKhatuShyamAartisCatalog),
  ('mahakal_aartis_catalog', kMahakalAartisCatalog),
  ('popular_demanded_aartis_catalog', kPopularDemandedAartisCatalog),
  ('hanuman_stotras_catalog', kHanumanStotrasCatalog),
  ('khatushyam_stotras_catalog', kKhatuShyamStotrasCatalog),
  ('mahakal_stotras_catalog', kMahakalStotrasCatalog),
  ('gujarati_deities_catalog', kGujaratiDeitiesCatalog),
  ('rajasthani_deities_catalog', kRajasthaniDeitiesCatalog),
  ('uttarakhand_deities_catalog', kUttarakhandDeitiesCatalog),
  ('catalog', kDevotionalCatalog),
  ('bhajan_catalog', kBhajanCatalog),
];

final _songSources = <(String, List<DevotionalSongItem>)>[
  ('ganesha_songs_catalog', kGaneshaSongsCatalog),
  ('rama_songs_catalog', kRamaSongsCatalog),
  ('hanuman_songs_catalog', kHanumanSongsCatalog),
  ('shiva_songs_catalog', kShivaSongsCatalog),
  ('khatushyam_songs_catalog', kKhatuShyamSongsCatalog),
  ('durga_songs_catalog', kDurgaSongsCatalog),
  ('krishna_songs_catalog', kKrishnaSongsCatalog),
  ('vitthal_songs_catalog', kVitthalSongsCatalog),
  ('lakshmi_songs_catalog', kLakshmiSongsCatalog),
  ('mahakal_songs_catalog', kMahakalSongsCatalog),
  ('datta_songs_catalog', kDattaSongsCatalog),
  ('swami_samarth_songs_catalog', kSwamiSamarthSongsCatalog),
  ('khandoba_songs_catalog', kKhandobaSongsCatalog),
  ('gondavalekar_maharaj_songs_catalog', kGondavalekarMaharajSongsCatalog),
  ('balumama_songs_catalog', kBalumamaSongsCatalog),
  ('venkatesh_songs_catalog', kVenkateshSongsCatalog),
  ('vishnu_songs_catalog', kVishnuSongsCatalog),
  ('radha_songs_catalog', kRadhaSongsCatalog),
  ('gayatri_songs_catalog', kGayatriSongsCatalog),
  ('narmada_songs_catalog', kNarmadaSongsCatalog),
  ('renuka_songs_catalog', kRenukaSongsCatalog),
  ('siddhanath_songs_catalog', kSiddhanathSongsCatalog),
  ('chandra_songs_catalog', kChandraSongsCatalog),
];

Map<String, Object?> _text(
  String role,
  String language,
  List<String> stanzas, {
  String? linkedTo,
}) => {
  'role': role,
  'language': language,
  'stanzas': stanzas,
  if (linkedTo != null) 'linkedTo': linkedTo,
};

List<Map<String, Object?>> _songTexts(AartiItem item) {
  final original = [for (final s in item.lyrics) s.devanagari];
  if (original.every((s) => s.trim().isEmpty)) return const [];
  final roman = [for (final s in item.lyrics) s.transliteration];
  return [
    _text('original', item.language, original),
    if (roman.any((s) => s.trim().isNotEmpty))
      _text('roman', 'latn', roman, linkedTo: 'original'),
  ];
}

bool _usesRegionalLyrics(AartiItem item) {
  final regional = kRegionalLyricsByVideo[item.youtubeVideoId];
  return regional != null && _sameStanzas(regional, item.lyrics);
}

bool _sameStanzas(List<LyricStanza> a, List<LyricStanza> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].devanagari != b[i].devanagari) return false;
  }
  return true;
}

void main(List<String> args) {
  var outPath = 'exports/private/rights/bundled_lyric_pages.json';
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--out' && i + 1 < args.length) outPath = args[++i];
  }

  final catalogOf = <String, String>{};
  for (final (name, items) in _aartiSources) {
    for (final item in items) {
      catalogOf.putIfAbsent(item.id, () => name);
    }
  }

  final pages = <Map<String, Object?>>[];
  final seenIds = <String, int>{};

  for (final item in bundledAartiCatalog) {
    final n = seenIds.update(item.id, (v) => v + 1, ifAbsent: () => 1);
    final catalog = catalogOf[item.id] ?? 'bundled_song_discovery_catalog';
    pages.add({
      'pageId': n == 1 ? 'song:${item.id}' : 'song:${item.id}#$n',
      'songId': item.id,
      'surface': 'app',
      'pageType': 'song',
      'title': item.title,
      'titleHi': item.titleHi,
      'titleMr': item.titleMr,
      'deity': item.deity,
      'language': item.language,
      'tags': item.tags,
      'singer': item.singer,
      'sourceCatalog': catalog,
      'sourceFile': _usesRegionalLyrics(item)
          ? '$_ds/regional_lyrics_catalog.dart'
          : '$_ds/$catalog.dart',
      'youtubeVideoId': item.youtubeVideoId,
      'backupVideoIds': item.backupVideoIds,
      'texts': _songTexts(item),
    });
  }

  for (final (name, songs) in _songSources) {
    for (final song in songs) {
      final n = seenIds.update('video-song:${song.id}', (v) => v + 1, ifAbsent: () => 1);
      pages.add({
        'pageId': n == 1 ? 'video-song:${song.id}' : 'video-song:${song.id}#$n',
        'songId': song.id,
        'surface': 'app',
        'pageType': 'video_song',
        'title': song.song,
        'deity': '',
        'language': '',
        'sourceCatalog': name,
        'sourceFile': '$_ds/$name.dart',
        'youtubeVideoId': song.videoId,
        'backupVideoIds': const <String>[],
        'texts': const <Object>[],
      });
    }
  }

  for (final entry in pujaBookCatalog) {
    final hi = entry.bodyHi;
    pages.add({
      'pageId': 'puja-book:${entry.id}',
      'songId': entry.id,
      'surface': 'app',
      'pageType': 'puja_book_${entry.kind.name}',
      'title': entry.titleEn,
      'titleHi': entry.titleHi,
      'titleMr': entry.titleMr,
      'deity': '',
      'language': 'hi',
      'sourceCatalog': 'puja_book',
      'sourceFile': '$_ds/puja_book/',
      'youtubeVideoId': '',
      'backupVideoIds': const <String>[],
      'texts': [
        _text('original', 'hi', hi.split(RegExp(r'\n\s*\n'))),
        if (entry.bodyMr.isNotEmpty && entry.bodyMr != hi)
          _text('translation', 'mr', entry.bodyMr.split(RegExp(r'\n\s*\n')), linkedTo: 'original'),
        if (entry.bodyEn.isNotEmpty && entry.bodyEn != hi)
          _text('translation', 'en', entry.bodyEn.split(RegExp(r'\n\s*\n')), linkedTo: 'original'),
      ],
    });
  }

  for (final mantra in JaapMantraCatalog.all) {
    pages.add({
      'pageId': 'jaap:${mantra.id}',
      'songId': mantra.id,
      'surface': 'app',
      'pageType': 'jaap_mantra',
      'title': mantra.name['en'] ?? mantra.transliteration,
      'titleHi': mantra.name['hi'] ?? '',
      'deity': mantra.deity,
      'language': 'sa',
      'sourceCatalog': 'jaap_mantra_catalog',
      'sourceFile': '$_ds/jaap_mantra_catalog.dart',
      'youtubeVideoId': '',
      'backupVideoIds': const <String>[],
      'texts': [
        _text('original', 'sa', [mantra.devanagari]),
        if (mantra.transliteration.trim().isNotEmpty)
          _text('roman', 'latn', [mantra.transliteration], linkedTo: 'original'),
      ],
    });
  }

  final out = File(outPath)..createSync(recursive: true);
  out.writeAsStringSync(
    const JsonEncoder.withIndent(' ').convert({
      'schema': 'bhaktidhara.lyric_pages.v1',
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'source': 'Bundled catalogs compiled from this checkout',
      'pages': pages,
    }),
  );
  stdout.writeln('Wrote ${pages.length} bundled pages to $outPath');
}
