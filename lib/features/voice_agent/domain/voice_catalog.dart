import '../../../data/datasources/resolved_deity_catalog.dart';
import '../../../domain/logic/ishta_devta.dart';
import '../../../services/backend_service.dart';
import '../../../domain/entities/aarti_item.dart';
import '../../../data/datasources/bundled_song_catalog.dart';
import '../../../domain/entities/bhakti_deity.dart';
import '../data/voice_agent_service.dart';

/// Matches voice titles against items the app can actually open.
class VoiceCatalog {
  static final _play = RegExp(
    r'(^|\s)(play|listen|hear|start|वाजवा|लावा|ऐका|चलाओ|सुनाओ|सुना|सुनना|सुननी|ऐकायचं|ऐकायचे|ऐकायचंय|sunna|sunni|aikaycha|aikaychay|chalao|sunao)(?=\s|$)',
  );
  static final _requestWords = RegExp(
    r'^(?:(?:please|could you|can you|could we|can we|i would like to|i d like to|i want to|please let me|mujhe|mala|मला|मुझे|कृपया|जरा|play|open|ओपन|ओपेन|प्ले|शो|show|read|listen to|hear|lyrics of|the) )+|'
    r'(?: (?:please|for me|sunna hai|sunni hai|aikaycha aahe|aikaychay|सुनना है|सुननी है|ऐकायचं आहे|ऐकायचे आहे|ऐकायचंय|वाचायचं आहे|पढ़ना है|lyrics|वाजवा|लावा|ऐका|उघडा|दाखवा|चलाओ|सुनाओ|खोलो|दिखाओ|करो|करा|do|chalao|sunao|kholo|dikhao|opan|open))+$',
  );
  static const _aliases = {
    'pasaydan': 'pasayadan',
    'pasaydaan': 'pasayadan',
    'pasay adan': 'pasayadan',
    'पसायदान': 'pasayadan',
    'ata vishwatmake deve': 'pasayadan',
    'आता विश्वात्मके देवे': 'pasayadan',
    'shani aarti': 'shani_aarti',
    'shani dev aarti': 'shani_aarti',
    'shani dev ki aarti': 'shani_aarti',
    'shanidev aarti': 'shani_aarti',
    'shani deva aarti': 'shani_aarti',
    'शनि देव आरती': 'shani_aarti',
    'शनिदेव आरती': 'shani_aarti',
    'शनी देव आरती': 'shani_aarti',
    'शनीची आरती': 'shani_aarti',
    'शनिदेवाची आरती': 'shani_aarti',
    'शनि देव की आरती': 'shani_aarti',
    'ashtavinayak': 'ganesh_ashtavinayak_aarti',
    'ashtavinayak aarti': 'ganesh_ashtavinayak_aarti',
    'ashtavinayakachi aarti': 'ganesh_ashtavinayak_aarti',
    'ashtavinayak ki aarti': 'ganesh_ashtavinayak_aarti',
    'अष्टविनायक': 'ganesh_ashtavinayak_aarti',
    'अष्टविनायक aarti': 'ganesh_ashtavinayak_aarti',
    'अष्टविनायक आरती': 'ganesh_ashtavinayak_aarti',
    'अष्टविनायकाची आरती': 'ganesh_ashtavinayak_aarti',
    'अष्टविनायक की आरती': 'ganesh_ashtavinayak_aarti',
    'aarti ovaloo ya': 'ganesh_ashtavinayak_aarti',
    'aarti ovalu ya': 'ganesh_ashtavinayak_aarti',
    'आरती ओंवाळू या': 'ganesh_ashtavinayak_aarti',
    'आरती ओवाळू या': 'ganesh_ashtavinayak_aarti',
    'ashtavinayaka tujha mahima': 'ganesha_yt_13',
    'ashtavinayaka tujha mahima kasa': 'ganesha_yt_13',
    'ashtavinayak tuza mahima': 'ganesha_yt_13',
    'ashtavinayak tuza mahima kasa': 'ganesha_yt_13',
    'ashtvinayaka tujha mahima': 'ganesha_yt_13',
    'अष्टविनायका तुझा महिमा': 'ganesha_yt_13',
    'अष्टविनायका तुझा महिमा कसा': 'ganesha_yt_13',
  };
  static const _genericNames = {
    'aarti',
    'आरती',
    'भजन',
    'bhajan',
    'stotra',
    'स्तोत्र',
    'song',
    'chalisa',
    'चालीसा',
    'mantra',
    'मंत्र',
    'lyrics',
    'music',
  };

  /// STT often yields Hindi “ओपन” or glued “shivarti” instead of “open shiv aarti”.
  static String _spoken(String text) {
    var query = normalizeVoiceTitle(text)
        .replaceAll('ओपन', 'open')
        .replaceAll('ओपेन', 'open')
        .replaceAll('प्ले', 'play')
        .replaceAll('शो', 'show');
    for (final alias in const [
      'shiva',
      'shiv',
      'ganesha',
      'ganesh',
      'ganpati',
      'ashtavinayak',
      'hanuman',
      'krishna',
      'rama',
      'ram',
      'durga',
      'lakshmi',
      'vitthal',
      'datta',
    ]) {
      query = query.replaceAllMapped(
        RegExp(
          '(?<=^|\\s)$alias(?:a+r+t[iy]|aarati|arrti)(?=\\s|\$)',
          caseSensitive: false,
        ),
        (_) => '$alias aarti',
      );
    }
    return query.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _title(String text) =>
      _spoken(text).replaceAll(_requestWords, '').trim();

  static bool wantsLyrics(String text) =>
      RegExp(r'lyrics|read |वाचा|वाचाय|पढ़|शब्द').hasMatch(text.toLowerCase());

  static bool wantsPlayback(String text) =>
      _play.hasMatch(normalizeVoiceTitle(text));

  static CatalogVideo? video(String text) {
    final query = _title(text);
    if (query.isEmpty || _genericNames.contains(query)) return null;
    return catalogVideosByTitle[query];
  }

  static final _aartiWord = RegExp(
    r'(?:a+r+t[iy]|aarati|आरती|आरत्या|आरतियाँ|आरतिया)',
    caseSensitive: false,
  );

  /// Extra spoken aliases so mixed “shiv aarti” resolves to Lord Shiva.
  static const _deityExtras = <String, List<String>>{
    'Lord Shiva': [
      'shiv',
      'shiva',
      'mahadev',
      'bholenath',
      'शिव',
      'महादेव',
      'भोलेनाथ',
    ],
    'Lord Ganesha': ['ganesh', 'ganesha', 'ganpati', 'गणेश', 'गणपति', 'गणपती'],
    'Lord Hanuman': [
      'hanuman',
      'maruti',
      'bajrangbali',
      'हनुमान',
      'मारुती',
      'बजरंगबली',
    ],
    'Lord Krishna': ['krishna', 'kanha', 'कृष्ण', 'कान्हा'],
    'Lord Rama': ['ram', 'rama', 'shri ram', 'राम', 'श्री राम', 'श्रीराम'],
    'Goddess Durga': ['durga', 'दुर्गा'],
    'Goddess Lakshmi': ['lakshmi', 'laxmi', 'लक्ष्मी'],
    'Lord Vitthal': ['vitthal', 'vithoba', 'विठ्ठल', 'विट्ठल'],
    'Lord Datta': ['datta', 'dattatreya', 'दत्त'],
    'Swami Samarth': ['swami samarth', 'स्वामी समर्थ'],
  };

  static BhaktiDeity? matchDeity(String text, {List<BhaktiDeity>? deities}) {
    final query = _spoken(text);
    final pool = deities ?? BackendService.remoteCatalog.allDeities;
    BhaktiDeity? best;
    var bestLen = 0;
    for (final deity in pool) {
      final names = <String>{
        deity.key,
        deity.nameEn,
        deity.nameHi,
        deity.nameMr,
        if (deity.shrineEn.isNotEmpty) deity.shrineEn,
        if (deity.shrineHi.isNotEmpty) deity.shrineHi,
        if (deity.shrineMr.isNotEmpty) deity.shrineMr,
        ...deity.aliases,
        ...deity.searchTerms,
        ...?_deityExtras[deity.key],
      };
      for (final name in names) {
        final normalized = normalizeVoiceTitle(name);
        if (normalized.isEmpty) continue;
        if (RegExp(
              '(?:^|\\s)${RegExp.escape(normalized)}(?:\\s|\$)',
            ).hasMatch(query) &&
            normalized.length > bestLen) {
          best = deity;
          bestLen = normalized.length;
        }
      }
    }
    return best;
  }

  /// Searches all [deities] matching [text] across canonical keys, localized
  /// names, aliases, shrines, and villages — useful for picker voice search and
  /// disambiguating forms like Balaji.
  static List<BhaktiDeity> searchDeities(
    String text, {
    List<BhaktiDeity>? deities,
  }) {
    final query = _spoken(text).replaceAll(_requestWords, '').trim();
    if (query.isEmpty || _genericNames.contains(query)) return const [];
    final pool = deities ?? BackendService.remoteCatalog.allDeities;
    final scored = <(BhaktiDeity deity, int score)>[];
    for (final deity in pool) {
      final names = <String>{
        deity.key,
        deity.nameEn,
        deity.nameHi,
        deity.nameMr,
        if (deity.shrineEn.isNotEmpty) deity.shrineEn,
        if (deity.shrineHi.isNotEmpty) deity.shrineHi,
        if (deity.shrineMr.isNotEmpty) deity.shrineMr,
        ...deity.aliases,
        ...deity.searchTerms,
        ...?_deityExtras[deity.key],
      };
      var best = 0;
      for (final name in names) {
        final normalized = normalizeVoiceTitle(name);
        if (normalized.isEmpty) continue;
        if (normalized == query) {
          best = 3;
          break;
        }
        if (RegExp(
              '(?:^|\\s)${RegExp.escape(query)}(?:\\s|\$)',
            ).hasMatch(normalized) ||
            RegExp(
              '(?:^|\\s)${RegExp.escape(normalized)}(?:\\s|\$)',
            ).hasMatch(query)) {
          if (best < 2) best = 2;
        } else if (normalized.contains(query)) {
          if (best < 1) best = 1;
        }
      }
      if (best > 0) scored.add((deity, best));
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final s in scored) s.$1];
  }

  static bool isGenericDeityAarti(String text, BhaktiDeity deity) {
    if (_aliases.containsKey(_title(text))) return false;
    final spoken = _spoken(text);
    if (!_aartiWord.hasMatch(spoken)) return false;
    var leftover = _title(spoken);
    leftover = leftover.replaceAll(_aartiWord, ' ');
    final names = <String>{
      deity.key,
      deity.nameEn,
      deity.nameHi,
      deity.nameMr,
      if (deity.shrineEn.isNotEmpty) deity.shrineEn,
      if (deity.shrineHi.isNotEmpty) deity.shrineHi,
      if (deity.shrineMr.isNotEmpty) deity.shrineMr,
      ...deity.aliases,
      ...deity.searchTerms,
      ...?_deityExtras[deity.key],
    };
    final sorted =
        names.map(normalizeVoiceTitle).where((n) => n.isNotEmpty).toList()
          ..sort((a, b) => b.length.compareTo(a.length));
    for (final name in sorted) {
      leftover = leftover.replaceAll(
        RegExp('(?:^|\\s)${RegExp.escape(name)}(?:\\s|\$)'),
        ' ',
      );
    }
    leftover = leftover
        .replaceAll(
          RegExp(
            r'(?:^|\s)(?:all|list|collection|of|for|the|a|an|my|me|please|saari|saare|sabhi|sare|sari|सारी|सारे|सभी|सर्व|सगळ्या|ki|ka|ke|chi|cha|che|की|का|के|ची|चा|चे|जी|ji|dev|devta|lord|goddess|mata|show|open|ओपन|ओपेन|प्ले|शो|play|browse|see|find|get|give|do|karo|kara|करो|करा|kholo|dikhao|sunao|सुनाओ|सुना|सुनना|सुननी|ऐका|ऐकायची)(?=\s|$)',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return leftover.isEmpty;
  }

  static List<AartiItem> forDeity(BhaktiDeity deity, List<AartiItem> catalog) {
    return catalog.where((item) => deity.matches(item.deity)).toList();
  }

  /// True for generic deity selection queries such as "open shiv aarti" or
  /// speaking a deity name alone (e.g. "बजरंगबली").
  static bool isDeitySelectionQuery(String text, BhaktiDeity deity) {
    if (_aliases.containsKey(_title(text))) return false;
    if (isGenericDeityAarti(text, deity)) return true;
    var leftover = _title(_spoken(text));
    final names = <String>{
      deity.key,
      deity.nameEn,
      deity.nameHi,
      deity.nameMr,
      if (deity.shrineEn.isNotEmpty) deity.shrineEn,
      if (deity.shrineHi.isNotEmpty) deity.shrineHi,
      if (deity.shrineMr.isNotEmpty) deity.shrineMr,
      ...deity.aliases,
      ...deity.searchTerms,
      ...?_deityExtras[deity.key],
    };
    final sorted =
        names.map(normalizeVoiceTitle).where((n) => n.isNotEmpty).toList()
          ..sort((a, b) => b.length.compareTo(a.length));
    for (final name in sorted) {
      leftover = leftover.replaceAll(
        RegExp('(?:^|\\s)${RegExp.escape(name)}(?:\\s|\$)'),
        ' ',
      );
    }
    leftover = leftover
        .replaceAll(
          RegExp(
            r'(?:^|\s)(?:the|a|an|my|me|please|ki|ka|ke|chi|cha|che|की|का|के|ची|चा|चे|जी|ji|dev|devta|lord|goddess|mata|show|open|ओपन|ओपेन|प्ले|शो|play|find|get|give|karo|kara|करो|करा|kholo|dikhao|sunao|सुनाओ|सुना|सुनना|सुननी|ऐका|ऐकायची)(?=\s|$)',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return leftover.isEmpty;
  }

  /// Language-aware deity prayer resolution:
  /// 1. Keeps any explicitly saved prayer in [savedPrayerIds] ahead of defaults.
  /// 2. Picks a verified aarti matching the spoken [locale]'s language
  ///    (e.g. Hindi -> "आरती कीजै हनुमान लला की", Marathi -> "सत्राणे उड्डाणे").
  /// 3. When no verified preferred-language aarti exists, returns available
  ///    choices with their known languages and offers the request action via
  ///    the deity list screen instead of guessing a wrong/unverified prayer.
  static VoiceAgentResult? deityAartiList(
    String text,
    List<AartiItem> catalog,
    String locale, {
    List<BhaktiDeity>? deities,
    List<String> savedPrayerIds = const [],
  }) {
    if (_aliases.containsKey(_title(text))) return null;
    final deity = matchDeity(text, deities: deities);
    if (deity == null || !isDeitySelectionQuery(text, deity)) return null;
    final language = locale.split('-').first.trim().toLowerCase();
    final resolution = resolveDefaultPrayerFor(
      deity,
      catalog,
      preferredLanguage: language.isEmpty ? null : language,
      savedPrayerIds: savedPrayerIds,
    );
    final resolved = resolution.resolvedPrayer;
    if (resolved != null) {
      return result(resolved, text, locale);
    }

    final matches = resolution.availableChoices;
    final name = deity.localizedName(language);
    if (matches.isEmpty) {
      return VoiceAgentResult(
        status: 'action_ready',
        transcript: text,
        locale: locale,
        responseText: switch (language) {
          'hi' =>
            '$name की प्रार्थना अभी उपलब्ध नहीं है। आप अनुरोध भेज सकते हैं।',
          'mr' =>
            '$name ची प्रार्थना अजून उपलब्ध नाही. तुम्ही विनंती पाठवू शकता.',
          _ =>
            'No published prayers yet for $name. Opening page to request one.',
        },
        action: VoiceAction(
          type: 'open_deity_aarti_list',
          deityKey: deity.key,
          featureKey: 'catalog',
        ),
        choices: const [],
      );
    }
    final choiceMaps = <Map<String, dynamic>>[
      for (final item in matches)
        {
          'id': item.id,
          'title': item.localizedTitle(language),
          'type': item.primaryTypeLabel(language),
          'language': item.language,
          'language_label': item.languageLabelOrUnspecified(language),
          'has_media': item.hasPlayableMedia,
        },
    ];
    final knownLangSummary = matches
        .map(
          (m) =>
              '${m.localizedTitle(language)} (${m.languageLabelOrUnspecified(language)})',
        )
        .take(3)
        .join(', ');
    final prefName = switch (language) {
      'hi' => 'हिंदी',
      'mr' => 'मराठी',
      _ => 'English',
    };
    return VoiceAgentResult(
      status: 'action_ready',
      transcript: text,
      locale: locale,
      responseText: switch (language) {
        'hi' =>
          '$name की सत्यापित $prefName आरती अभी उपलब्ध नहीं है। उपलब्ध विकल्प: $knownLangSummary — आप नई आरती का अनुरोध भी कर सकते हैं।',
        'mr' =>
          '$name ची प्रमाणित $prefName आरती अजून उपलब्ध नाही. उपलब्ध पर्याय: $knownLangSummary — तुम्ही नवीन आरतीची विनंतीही करू शकता.',
        _ =>
          'No verified $prefName aarti for $name yet. Available choices: $knownLangSummary — you can also request one.',
      },
      action: VoiceAction(
        type: 'open_deity_aarti_list',
        deityKey: deity.key,
        featureKey: 'catalog',
      ),
      choices: choiceMaps,
    );
  }

  static AartiItem? find(
    String text,
    List<AartiItem> catalog, {
    String locale = 'mr-IN',
  }) {
    final query = _title(text);
    if (query.isEmpty || _genericNames.contains(query)) return null;

    for (final item in catalog) {
      if (normalizeVoiceTitle(item.localizedTitle(locale.split('-').first)) ==
          query) {
        return item;
      }
    }
    final alias = _aliases[query] ?? query;
    for (final item in catalog) {
      if (item.id == alias ||
          [item.title, item.titleMr, item.titleHi].any((title) {
            final normalized = normalizeVoiceTitle(title);
            return normalized == query ||
                (alias != query && normalized == alias);
          })) {
        return item;
      }
    }
    return null;
  }

  static VoiceAgentResult videoResult(
    CatalogVideo video,
    String text,
    String locale,
  ) {
    final title = video.song.song;
    return VoiceAgentResult(
      status: 'action_ready',
      transcript: text,
      locale: locale,
      responseText: switch (locale) {
        'hi-IN' => '$title का वीडियो खोल रहे हैं।',
        'mr-IN' => '$title चा व्हिडिओ उघडत आहे.',
        _ => 'Opening the video for $title.',
      },
      action: VoiceAction(
        type: 'open_song_video',
        songId: video.song.id,
        title: title,
      ),
      choices: const [],
    );
  }

  static VoiceAgentResult result(AartiItem item, String text, String locale) {
    final language = locale.split('-').first;
    final title = item.localizedTitle(language);
    var command = normalizeVoiceTitle(text);
    for (final name in [item.title, item.titleMr, item.titleHi]) {
      if (name.isNotEmpty)
        command = command.replaceAll(normalizeVoiceTitle(name), ' ');
    }
    final play = item.hasPlayableMedia && _play.hasMatch(command);
    return VoiceAgentResult(
      status: 'action_ready',
      transcript: text,
      locale: locale,
      responseText: switch (language) {
        'mr' => '$title उघडत आहे.',
        'hi' => '$title खोल रहे हैं।',
        _ => 'Opening $title.',
      },
      action: VoiceAction(
        type: play ? 'play_aarti' : 'open_aarti',
        aartiId: item.id,
        title: title,
      ),
      choices: const [],
    );
  }
}
