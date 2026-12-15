import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/background_work.dart';

import '../../data/repositories/aarti_repository_impl.dart';
import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/bhakti_deity.dart';
import '../../domain/entities/remote_devotional_catalog.dart';
import '../../domain/logic/deity_affinity_ranker.dart';
import '../../domain/logic/sacred_collection_order.dart';
import '../../domain/repositories/aarti_repository.dart';
import '../../domain/rights/lyric_fingerprint.dart';
import 'bhakti_darshan_providers.dart';
import 'content_rights_provider.dart';
import 'deity_affinity_provider.dart';
import 'nitya_onboarding_providers.dart';
import 'remote_catalog_provider.dart';

/// Provider for the repository implementation backed by the live catalog snapshot.
final aartiRepositoryProvider = Provider<AartiRepository>((ref) {
  final remote = ref.watch(remoteCatalogProvider);
  return AartiRepositoryImpl(remoteCatalog: remote);
});

/// FutureProvider that fetches the catalog from the repository.
/// Rebuilds when [remoteCatalogProvider] publishes new server aartis.
/// Text withheld by the copyright policy is removed here, so lists, search
/// and previews never see it.
final aartiCatalogProvider = FutureProvider<List<AartiItem>>((ref) async {
  ref.watch(remoteCatalogProvider);
  final rights = ref.watch(contentRightsProvider);
  final repository = ref.watch(aartiRepositoryProvider);
  final items = await repository.fetchCatalog();
  if (!rights.isNeutral) {
    await warmLyricDigests(items.map((i) => i.lyrics), (fn, input) => offUiThread(fn, input));
  }
  return rights.applyToCatalog(items);
});

/// StateProvider for filtering the catalog by deity.
final selectedDeityFilterProvider = StateProvider<String?>((ref) => null);

/// StateProvider for the active search query.
final searchQueryProvider = StateProvider<String>((ref) => '');

/// States with their own regional deity catalog.
///
/// Matching uses both the historical item-id prefix (`guj_`, `rj_`, `uk_`,
/// `mh_`) and [BhaktiDeity.states] so remotely published deities tagged with a
/// state code also appear when that region chip is selected.
enum AartiRegion {
  maharashtra('MH', 'mh_', 'Maharashtra', 'महाराष्ट्र', 'महाराष्ट्र'),
  gujarat('GJ', 'guj_', 'Gujarat', 'गुजरात', 'गुजरात'),
  rajasthan('RJ', 'rj_', 'Rajasthan', 'राजस्थान', 'राजस्थान'),
  uttarakhand('UK', 'uk_', 'Uttarakhand', 'उत्तराखंड', 'उत्तराखंड');

  const AartiRegion(
    this.stateCode,
    this.idPrefix,
    this.nameEn,
    this.nameHi,
    this.nameMr,
  );

  final String stateCode;
  final String idPrefix;
  final String nameEn;
  final String nameHi;
  final String nameMr;

  bool contains(AartiItem item, {List<BhaktiDeity> deities = const []}) {
    if (item.id.startsWith(idPrefix)) return true;
    for (final d in deities) {
      if (!d.matches(item.deity)) continue;
      return d.states.any(
        (s) => s.trim().toUpperCase() == stateCode,
      );
    }
    return false;
  }

  String label(String localeCode) => switch (localeCode) {
    'hi' => nameHi,
    'mr' => nameMr,
    _ => nameEn,
  };
}

/// Sacred Collection state filter; null means All.
final selectedRegionProvider = StateProvider<AartiRegion?>((ref) => null);

/// Checks if an Aarti item matches the search query.
/// Supports multi-lingual search in English, Hindi, and Marathi,
/// matching titles, deities, singers, tags, lyrics (Devanagari and transliteration),
/// and popular devotional synonyms/aliases.
bool matchAartiSearch(AartiItem item, String rawQuery) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) return true;

  // Titles, deities, singer, tags and lyrics in every script.
  if (_searchText(item).contains(query)) return true;

  // Popular spiritual synonyms, colloquial names, and phonetic variations
  for (final syn in _searchSynonyms(item)) {
    if (syn.contains(query) || _containsWholeToken(query, syn)) {
      return true;
    }
  }

  return false;
}

bool _isTokenChar(int codeUnit) =>
    (codeUnit >= 0x30 && codeUnit <= 0x39) ||
    (codeUnit >= 0x41 && codeUnit <= 0x5A) ||
    (codeUnit >= 0x61 && codeUnit <= 0x7A) ||
    codeUnit == 0x5F ||
    (codeUnit >= 0x0900 && codeUnit <= 0x097F);

/// True when [token] appears in [text] bounded by non-word characters,
/// preventing substrings like "vinayak" from matching "ashtavinayak".
bool _containsWholeToken(String text, String token) {
  if (token.isEmpty || text.length < token.length) return false;
  var start = 0;
  while (true) {
    final idx = text.indexOf(token, start);
    if (idx < 0) return false;
    final leftOk = idx == 0 || !_isTokenChar(text.codeUnitAt(idx - 1));
    final end = idx + token.length;
    final rightOk = end == text.length || !_isTokenChar(text.codeUnitAt(end));
    if (leftOk && rightOk) return true;
    start = idx + 1;
  }
}

final _searchTextCache = Expando<String>();
final _searchSynonymsCache = Expando<List<String>>();

/// Lower-cased searchable fields of [item], built once per item. Fields are
/// separated by newlines so a query can't match across two fields.
String _searchText(AartiItem item) {
  return _searchTextCache[item] ??= [
    item.title,
    item.titleHi,
    item.titleMr,
    item.deity,
    item.deityHi,
    item.deityMr,
    item.singer,
    ...item.tags,
    // Localized type labels so Hindi/Marathi queries like "भजन" / "आरती"
    // match English catalogue tags on the deity list search path.
    item.primaryTypeLabel('en'),
    item.primaryTypeLabel('hi'),
    item.primaryTypeLabel('mr'),
    if (item.lyricsSearchable)
      for (final stanza in item.lyrics) ...[
        stanza.devanagari,
        stanza.transliteration,
      ],
  ].join('\n').toLowerCase();
}

List<String> _searchSynonyms(AartiItem item) {
  return _searchSynonymsCache[item] ??= _getSpiritualSynonyms(
    item.id,
  ).map((s) => s.toLowerCase()).toList(growable: false);
}

List<String> _getSpiritualSynonyms(String aartiId) {
  if (aartiId == 'ganesh_ashtavinayak_aarti' || aartiId == 'ganesha_yt_13') {
    return const [
      'ashtavinayak',
      'ashtvinayak',
      'ashtavinayaka',
      'ashtavinayak aarti',
      'ashtavinayakachi aarti',
      'ashtavinayak tuza mahima',
      'ashtavinayaka tujha mahima',
      'अष्टविनायक',
      'अष्टविनायका',
      'अष्टविनायक आरती',
      'अष्टविनायकाची आरती',
      'अष्टविनायका तुझा महिमा',
      'मोरगाव',
      'मोरेश्वर',
      'मयुरेश्वर',
      'सिद्धटेक',
      'सिद्धिविनायक',
      'पाली',
      'बल्लाळेश्वर',
      'महड',
      'महाड',
      'वरदविनायक',
      'थेऊर',
      'चिंतामणी',
      'लेण्याद्री',
      'गिरिजात्मज',
      'ओझर',
      'विघ्नेश्वर',
      'विघ्नहर',
      'रांजणगाव',
      'महागणपती',
      'morgaon',
      'moreshwar',
      'mayureshwar',
      'siddhatek',
      'siddhivinayak',
      'pali',
      'ballaleshwar',
      'mahad',
      'varadvinayak',
      'theur',
      'chintamani',
      'lenyadri',
      'girijatmaj',
      'ozar',
      'vighneshwar',
      'vighnahar',
      'ranjangaon',
      'mahaganapati',
      'ganesh',
      'ganesha',
      'ganpati',
      'ganapati',
      'vinayak',
      'vighnaharta',
      'bappa',
      'morya',
      'गणेश',
      'गणपति',
      'गणपती',
      'विनायक',
      'बाप्पा',
      'मोरया',
    ];
  }
  if (aartiId.startsWith('ganesh') ||
      aartiId.startsWith('marathi_ganesh') ||
      aartiId == 'chalisa_ganesh' ||
      aartiId.startsWith('stotra_gan') ||
      aartiId == 'stotra_sankat_nashan' ||
      aartiId.startsWith('mantra_gan') ||
      aartiId == 'bhajan_pratham_tula_vandito') {
    return const [
      'ganesh',
      'ganesha',
      'ganpati',
      'ganapati',
      'vinayak',
      'vighnaharta',
      'lambodar',
      'bappa',
      'morya',
      'modak',
      'गणेश',
      'गणपति',
      'गणपती',
      'विनायक',
      'विघ्नहर्ता',
      'लंबोदर',
      'बाप्पा',
      'मोरया',
      'मोदक',
      'गजानन',
      'भालचंद्र',
    ];
  }
  if (aartiId.startsWith('hanuman')) {
    return const [
      'hanuman',
      'hanumaan',
      'bajrangbali',
      'maruti',
      'anjaneya',
      'pawanputra',
      'sankatmochan',
      'chalisa',
      'doha',
      'chaupai',
      'ram',
      'shree ram',
      'sita',
      'हनुमान',
      'बजरंगबली',
      'मारुती',
      'अंजनेय',
      'पवनपुत्र',
      'संकटमोचन',
      'चालीसा',
      'दोहा',
      'चौपाई',
      'राम',
      'सीता',
      'महारुद्र',
    ];
  }
  if (aartiId.startsWith('shiv')) {
    return const [
      'shiv',
      'shiva',
      'mahadev',
      'bhole',
      'bholenath',
      'shankar',
      'omkara',
      'trinetra',
      'rudra',
      'kailash',
      'har har',
      'aarti',
      'arti',
      'gangadhar',
      'शिव',
      'महादेव',
      'भोले',
      'भोलेनाथ',
      'शंकर',
      'ओंकारा',
      'त्रिनेत्र',
      'रुद्र',
      'कैलाश',
      'हर हर',
      'आरती',
      'गंगाधर',
      'शिवशंकर',
    ];
  }
  if (aartiId.startsWith('durga') ||
      aartiId.startsWith('santoshi') ||
      aartiId.startsWith('tulja')) {
    return const [
      'durga',
      'ambe',
      'ambey',
      'mata',
      'sherawali',
      'bhavani',
      'goddess',
      'jagjanani',
      'gauri',
      'aarti',
      'arti',
      'navratri',
      'chandi',
      'mahakali',
      'santoshi',
      'tulja',
      'tuljabhavani',
      'tuljapur',
      'kuldevi',
      'दुर्गा',
      'अम्बे',
      'अंबे',
      'माता',
      'शेरावाली',
      'भवानी',
      'गौरी',
      'जगजननी',
      'आरती',
      'नवरात्रि',
      'चंडी',
      'महाकाली',
      'संतोषी',
      'तुळजाभवानी',
      'तुळजापूर',
      'आई भवानी',
      'कुलस्वामिनी',
      'उदो उदो',
    ];
  }
  if (aartiId.startsWith('radha')) {
    return const [
      'radha',
      'radharani',
      'radha rani',
      'barsana',
      'kishori',
      'vrishbhanu',
      'radhe',
      'राधा',
      'राधा रानी',
      'राधा राणी',
      'बरसाना',
      'किशोरी',
      'राधे',
      'वृषभानु',
    ];
  }
  if (aartiId.startsWith('banke')) {
    return const [
      'banke',
      'banke bihari',
      'bihari',
      'vrindavan',
      'thakur ji',
      'haridas',
      'kunj bihari',
      'बांके',
      'बांके बिहारी',
      'बांकेबिहारी',
      'वृंदावन',
      'ठाकुर जी',
      'कुंज बिहारी',
    ];
  }
  if (aartiId.startsWith('jyotiba')) {
    return const [
      'jyotiba',
      'jotiba',
      'kedarnath',
      'ratnagiri',
      'changbhala',
      'kolhapur',
      'जोतिबा',
      'चांगभलं',
      'केदारलिंग',
      'कोल्हापूर',
      'रत्नागिरी',
    ];
  }
  if (aartiId.startsWith('kalbhairav') || aartiId.startsWith('bhairav')) {
    return const [
      'kalbhairav',
      'bhairav',
      'batuk',
      'kashi',
      'kotwal',
      'bhairavnath',
      'काळभैरव',
      'कालभैरव',
      'भैरव',
      'काशी',
      'कोतवाल',
      'बटुक भैरव',
      'भैरवनाथ',
    ];
  }
  if (aartiId.startsWith('khandoba')) {
    return const [
      'khandoba',
      'malhari',
      'martand',
      'jejuri',
      'yelkot',
      'खंडोबा',
      'मल्हारी',
      'जेजुरी',
      'येळकोट',
    ];
  }
  if (aartiId.startsWith('swami')) {
    return const [
      'swami',
      'swami samarth',
      'akkalkot',
      'maharaj',
      'स्वामी',
      'स्वामी समर्थ',
      'अक्कलकोट',
    ];
  }
  if (aartiId.startsWith('gajanan')) {
    return const [
      'gajanan',
      'gajanan maharaj',
      'shegaon',
      'गजानन',
      'गजानन महाराज',
      'शेगाव',
    ];
  }
  if (aartiId.startsWith('vitthal') || aartiId.startsWith('pasayadan')) {
    return const [
      'vitthal',
      'vithoba',
      'pandurang',
      'pandhari',
      'wari',
      'namdev',
      'विठ्ठल',
      'विठोबा',
      'पांडुरंग',
      'पंढरी',
      'वारी',
      'नामदेव',
    ];
  }
  if (aartiId.startsWith('datta')) {
    return const [
      'datta',
      'dattatreya',
      'gurudatta',
      'eknath',
      'दत्त',
      'दत्तात्रेय',
      'गुरुदत्त',
      'एकनाथ',
    ];
  }
  if (aartiId.startsWith('krishna')) {
    return const [
      'krishna',
      'govinda',
      'gopal',
      'kunj',
      'bihari',
      'radha',
      'कृष्ण',
      'गोविंद',
      'गोपाल',
      'कुंज',
      'बिहारी',
      'राधा',
    ];
  }
  if (aartiId.startsWith('rama') ||
      aartiId == 'bhajan_shri_ram_chandra_kripalu' ||
      aartiId == 'bhajan_raghupati_raghav' ||
      aartiId == 'bhajan_mangal_bhavan' ||
      aartiId == 'stotra_ram_raksha') {
    return const [
      'ram',
      'rama',
      'shri ram',
      'raghu',
      'ayodhya',
      'sita',
      'राम',
      'श्री राम',
      'श्रीराम',
      'रघु',
      'अयोध्या',
      'सीता',
    ];
  }
  if (aartiId.startsWith('lakshmi')) {
    return const ['lakshmi', 'laxmi', 'mahalakshmi', 'लक्ष्मी', 'महालक्ष्मी'];
  }
  if (aartiId.startsWith('sai')) {
    return const ['sai', 'saibaba', 'shirdi', 'साई', 'शिर्डी'];
  }
  if (aartiId.startsWith('ganga')) {
    return const [
      'ganga',
      'gange',
      'ganga mata',
      'maa ganga',
      'bhagirathi',
      'jahnavi',
      'har har gange',
      'गंगा',
      'गंगे',
      'गंगा माता',
      'भागीरथी',
      'जाह्नवी',
      'हर हर गंगे',
    ];
  }
  if (aartiId.startsWith('khatushyam')) {
    return const [
      'khatushyam',
      'khatu',
      'shyam',
      'khatu shyam',
      'shyam baba',
      'lakhdatar',
      'sheesh ke dani',
      'teen baan',
      'खाटू',
      'श्याम',
      'खाटू श्याम',
      'श्याम बाबा',
      'लखदातार',
      'शीश के दानी',
      'तीन बाण',
    ];
  }
  if (aartiId.startsWith('mahakal')) {
    return const [
      'mahakal',
      'mahakaleshwar',
      'ujjain',
      'bhasma aarti',
      'avantika',
      'bhole',
      'shiv',
      'महाकाल',
      'महाकालेश्वर',
      'उज्जैन',
      'भस्म आरती',
      'अवंतिका',
      'भोले',
      'शिव',
    ];
  }
  return const [];
}

String _canonicalKeyInPool(String rawDeity, List<BhaktiDeity> deities) {
  final trimmed = rawDeity.trim();
  if (trimmed.isEmpty) return trimmed;
  for (final d in deities) {
    if (d.key == trimmed) return d.key;
  }
  for (final d in deities) {
    if (d.matches(trimmed)) return d.key;
  }
  return canonicalDeityKey(trimmed);
}

/// Derived provider that applies both the search query and the deity filter.
final filteredCatalogProvider = Provider<AsyncValue<List<AartiItem>>>((ref) {
  final catalogAsync = ref.watch(aartiCatalogProvider);
  final filter = ref.watch(selectedDeityFilterProvider);
  final query = ref.watch(searchQueryProvider).trim();
  final region = ref.watch(selectedRegionProvider);
  final ishtaKey = ref.watch(ishtaDevtaProvider);
  final allDeities = ref.watch(allBhaktiDeitiesProvider);
  final deitySort = ref.watch(remoteCatalogProvider).deitySort;

  return catalogAsync.whenData((fullCatalog) {
    final regionFiltered = region == null
        ? fullCatalog
        : fullCatalog
              .where((item) => region.contains(item, deities: allDeities))
              .toList();

    if (query.isNotEmpty) {
      // 1. Search across the complete inventory (aartis, bhajans, chalisas, mantras, stotras)
      final searched = regionFiltered
          .where((item) => matchAartiSearch(item, query))
          .toList();

      // If a deity filter is also active, narrow down within search results if there's a match
      if (filter != null && filter != 'All') {
        final filteredByDeity = searched
            .where((item) => item.deity == filter)
            .toList();
        if (filteredByDeity.isNotEmpty) {
          return filteredByDeity;
        }
      }
      return searched;
    }

    // No search query: explicit deity filter
    if (filter != null && filter != 'All') {
      return regionFiltered.where((item) => item.deity == filter).toList();
    }

    // Sacred Collection browse (Aarti screen): one card per deity. The day's
    // worshipped deities lead, then Ishta, Ganesh, Hanuman, Kartikeya, and
    // the Ashtavinayak. Admin pins and the affinity band order everyone else.
    final aartisOnly = regionFiltered.where((item) => item.isAarti).toList();
    final seenDeities = <String>{};
    final distinct = aartisOnly
        .where(
          (item) =>
              seenDeities.add(_canonicalKeyInPool(item.deity, allDeities)),
        )
        .toList();
    final split = splitAdminPinnedDeities(
      distinct,
      deitySort,
      (item) => _canonicalKeyInPool(item.deity, allDeities),
    );
    String keyOf(AartiItem item) =>
        _canonicalKeyInPool(item.deity, allDeities);
    final rankedRest = DeityAffinityRanker.applyTopBand(
      split.rest,
      ref.watch(sacredTopDeitiesProvider),
      keyOf,
    );
    final trimmedIshta = ishtaKey?.trim() ?? '';
    final order = SacredCollectionOrder(
      weekday: ref.watch(deityAffinityClockProvider)().weekday,
      ishtaKey: trimmedIshta.isEmpty
          ? ''
          : _canonicalKeyInPool(trimmedIshta, allDeities),
      featuredKeys: {
        for (final entry in deitySort.entries)
          if (entry.value <= kFeaturedDeitySortMax)
            _canonicalKeyInPool(entry.key, allDeities),
      },
    );
    return SacredCollectionOrder.arrange(
      [...split.pinned, ...rankedRest],
      order,
      keyOf,
    );
  });
});
