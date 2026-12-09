import '../../core/theme/theme.dart';

/// High-level devotional & cultural categories for deities and saints.
enum BhaktiDeityCategory {
  sadguruMaharaj('sadguru_maharaj'),
  varkariSaints('varkari_saints'),
  otherSaintsNath('other_saints_nath'),
  prominentRegional('prominent_regional'),
  localVillageFamily('local_village_family');

  const BhaktiDeityCategory(this.wireKey);

  final String wireKey;

  static BhaktiDeityCategory? fromWire(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final cat in values) {
      if (cat.wireKey == normalized || cat.name.toLowerCase() == normalized) {
        return cat;
      }
    }
    return null;
  }

  String label(String localeCode) => switch (this) {
    BhaktiDeityCategory.sadguruMaharaj => switch (localeCode) {
      'hi' => 'सद्गुरु व महाराज परंपरा',
      'mr' => 'सद्गुरू व महाराज परंपरा',
      _ => 'Sadgurus & Maharaj',
    },
    BhaktiDeityCategory.varkariSaints => switch (localeCode) {
      'hi' => 'वारकरी संत',
      'mr' => 'वारकरी संत',
      _ => 'Varkari Saints',
    },
    BhaktiDeityCategory.otherSaintsNath => switch (localeCode) {
      'hi' => 'संत व नाथ परंपरा',
      'mr' => 'संत व नाथ परंपरा',
      _ => 'Saints & Nath Tradition',
    },
    BhaktiDeityCategory.prominentRegional => switch (localeCode) {
      'hi' => 'प्रमुख क्षेत्रीय देवस्थान',
      'mr' => 'प्रमुख प्रादेशिक दैवते',
      _ => 'Regional Deities',
    },
    BhaktiDeityCategory.localVillageFamily => switch (localeCode) {
      'hi' => 'ग्राम व कुलदैवत',
      'mr' => 'ग्राम व कुलदैवत',
      _ => 'Local & Family Deities',
    },
  };
}

/// A deity or saint profile shown in the Bhakti darshan, Ishta picker, and Sacred Collection.
class BhaktiDeity {
  /// Canonical deity key, matching [AartiItem.deity] in the catalogs.
  final String key;

  /// Extra [AartiItem.deity] values that belong to this deity profile.
  final List<String> aliases;

  final String nameEn;
  final String nameHi;
  final String nameMr;

  /// Realistic transparent cut-out shown inside the mandap frame.
  final String imageAsset;

  /// Optional network image for remotely published deities.
  final String imageUrl;

  /// Admin / remote catalog display order for Sacred Collection. Lower = earlier.
  final int sortOrder;

  /// Indian state/UT codes where this deity or shrine is especially revered (e.g. `MH`, `GJ`).
  final List<String> states;

  /// Extra shrine, village, and colloquial search names (kept separate from [aliases]
  /// so distinct shrine forms never collide on prayer matching).
  final List<String> searchTerms;

  /// Cultural / devotional categories this profile belongs to (can belong to multiple).
  final List<BhaktiDeityCategory> devotionalCategories;

  /// True when the deity is commonly worshipped across all of India.
  final bool commonAcrossIndia;

  /// Optional short shrine/place qualifier to disambiguate distinct forms (e.g. `Tirupati` vs `Salasar`).
  final String shrineEn;
  final String shrineHi;
  final String shrineMr;

  static const int unsetSortOrder = 1000000;

  const BhaktiDeity({
    required this.key,
    this.aliases = const [],
    required this.nameEn,
    required this.nameHi,
    required this.nameMr,
    required this.imageAsset,
    this.imageUrl = '',
    this.sortOrder = unsetSortOrder,
    this.states = const [],
    this.searchTerms = const [],
    this.devotionalCategories = const [],
    this.commonAcrossIndia = false,
    this.shrineEn = '',
    this.shrineHi = '',
    this.shrineMr = '',
  });

  factory BhaktiDeity.fromJson(Map<String, dynamic> json) {
    List<String> stringList(Object? raw) {
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }

    final nameEn = (json['nameEn'] as String?)?.trim() ?? '';
    final rawOrder = json['sortOrder'];
    final parsedOrder = rawOrder is num
        ? rawOrder.toInt()
        : int.tryParse('$rawOrder') ?? unsetSortOrder;
    final states = stringList(
      json['states'],
    ).map((s) => s.toUpperCase()).toList();
    final categoriesRaw = json['devotionalCategories'] ?? json['categories'];
    final categories = <BhaktiDeityCategory>[
      for (final raw in stringList(categoriesRaw))
        if (BhaktiDeityCategory.fromWire(raw) case final cat?) cat,
    ];
    final commonRaw = json['commonAcrossIndia'];
    final common = commonRaw is bool
        ? commonRaw
        : '$commonRaw'.toLowerCase() == 'true';

    return BhaktiDeity(
      key: (json['key'] as String?)?.trim() ?? '',
      aliases: stringList(json['aliases']),
      nameEn: nameEn,
      nameHi: (json['nameHi'] as String?)?.trim() ?? nameEn,
      nameMr: (json['nameMr'] as String?)?.trim() ?? nameEn,
      imageAsset: (json['imageAsset'] as String?)?.trim().isNotEmpty == true
          ? MandirTheme.resolveBundledAssetPath((json['imageAsset'] as String).trim())
          : 'assets/bhakti/durga.webp',
      imageUrl: (json['imageUrl'] as String?)?.trim() ?? '',
      sortOrder: parsedOrder,
      states: states,
      searchTerms: stringList(json['searchTerms']),
      devotionalCategories: categories,
      commonAcrossIndia: common,
      shrineEn: (json['shrineEn'] as String?)?.trim() ?? '',
      shrineHi: (json['shrineHi'] as String?)?.trim() ?? '',
      shrineMr: (json['shrineMr'] as String?)?.trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'aliases': aliases,
    'nameEn': nameEn,
    'nameHi': nameHi,
    'nameMr': nameMr,
    'imageAsset': imageAsset,
    'imageUrl': imageUrl,
    'sortOrder': sortOrder,
    if (states.isNotEmpty) 'states': states,
    if (searchTerms.isNotEmpty) 'searchTerms': searchTerms,
    if (devotionalCategories.isNotEmpty)
      'devotionalCategories': devotionalCategories
          .map((c) => c.wireKey)
          .toList(),
    if (commonAcrossIndia) 'commonAcrossIndia': commonAcrossIndia,
    if (shrineEn.isNotEmpty) 'shrineEn': shrineEn,
    if (shrineHi.isNotEmpty) 'shrineHi': shrineHi,
    if (shrineMr.isNotEmpty) 'shrineMr': shrineMr,
  };

  BhaktiDeity copyWithSortOrder(int order) => BhaktiDeity(
    key: key,
    aliases: aliases,
    nameEn: nameEn,
    nameHi: nameHi,
    nameMr: nameMr,
    imageAsset: imageAsset,
    imageUrl: imageUrl,
    sortOrder: order,
    states: states,
    searchTerms: searchTerms,
    devotionalCategories: devotionalCategories,
    commonAcrossIndia: commonAcrossIndia,
    shrineEn: shrineEn,
    shrineHi: shrineHi,
    shrineMr: shrineMr,
  );

  bool get isValidRemote => key.isNotEmpty && nameEn.isNotEmpty;

  bool matches(String deity) => deity == key || aliases.contains(deity);

  String localizedName(String localeCode) {
    switch (localeCode) {
      case 'hi':
        return nameHi;
      case 'mr':
        return nameMr;
      default:
        return nameEn;
    }
  }

  String localizedShrine(String localeCode) {
    switch (localeCode) {
      case 'hi':
        return shrineHi.isNotEmpty ? shrineHi : shrineEn;
      case 'mr':
        return shrineMr.isNotEmpty ? shrineMr : shrineEn;
      default:
        return shrineEn;
    }
  }

  /// Screen title, e.g. "श्री गणेश दर्शन" / "Shri Ganesh Darshan".
  String darshanTitle(String localeCode) {
    final name = localizedName(localeCode);
    return localeCode == 'en' ? '$name Darshan' : '$name दर्शन';
  }
}

/// Content categories rendered as round buttons under the shrine.
enum BhaktiCategory {
  aarti(['aarti', 'kakadaarti', 'karpuraarti']),
  chalisa(['chalisa']),
  mantra(['mantra', 'shloka', 'namavani']),
  bhajan(['bhajan', 'kirtan', 'dhun', 'bhaktigeet']),
  stotra(['stotra', 'stuti', 'prarthana', 'pushpanjali']),
  song(['song', 'songs', 'geet', 'bhaktigeet']);

  /// Lower-cased [AartiItem.tags] values that place an item in this category.
  final List<String> tags;

  const BhaktiCategory(this.tags);

  bool matchesTags(List<String> itemTags) =>
      itemTags.any((t) => tags.contains(t.toLowerCase()));

  String label(String localeCode) {
    switch (this) {
      case BhaktiCategory.aarti:
        return localeCode == 'en' ? 'Aarti' : 'आरती';
      case BhaktiCategory.chalisa:
        return localeCode == 'en' ? 'Chalisa' : 'चालीसा';
      case BhaktiCategory.mantra:
        return localeCode == 'en' ? 'Mantra' : 'मंत्र';
      case BhaktiCategory.bhajan:
        if (localeCode == 'en') return 'Bhajan';
        return localeCode == 'mr' ? 'भजने' : 'भजन';
      case BhaktiCategory.stotra:
        return localeCode == 'en' ? 'Stotra' : 'स्तोत्र';
      case BhaktiCategory.song:
        if (localeCode == 'en') return 'Songs';
        return localeCode == 'mr' ? 'गाणी' : 'गाने';
    }
  }
}
