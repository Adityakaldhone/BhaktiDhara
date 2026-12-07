import 'aarti_item.dart';
import 'bhakti_deity.dart';

/// Payload from `GET /api/v1/catalog`.
class RemoteDevotionalCatalog {
  final String version;
  final List<AartiItem> aartis;
  final List<BhaktiDeity> deities;

  /// Explicit admin pins: aarti id → sort order (lower = first).
  final Map<String, int> aartiSort;

  /// Explicit admin pins: deity key → sort order (lower = first).
  final Map<String, int> deitySort;

  const RemoteDevotionalCatalog({
    this.version = '',
    this.aartis = const [],
    this.deities = const [],
    this.aartiSort = const {},
    this.deitySort = const {},
  });

  static const empty = RemoteDevotionalCatalog();

  factory RemoteDevotionalCatalog.fromJson(
    Map<String, dynamic> json, {
    String mediaBaseUrl = '',
  }) {
    final aartis = <AartiItem>[];
    final aartisRaw = json['aartis'];
    if (aartisRaw is List) {
      for (final item in aartisRaw) {
        if (item is! Map) continue;
        final aarti = AartiItem.fromJson(Map<String, dynamic>.from(item));
        if (aarti.isValidRemote) aartis.add(aarti);
      }
    }

    final deities = <BhaktiDeity>[];
    final deitiesRaw = json['deities'];
    if (deitiesRaw is List) {
      for (final item in deitiesRaw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final rawUrl = (map['imageUrl'] as String?)?.trim() ?? '';
        if (rawUrl.isNotEmpty &&
            rawUrl.startsWith('/') &&
            mediaBaseUrl.trim().isNotEmpty) {
          map['imageUrl'] = '${mediaBaseUrl.trim().replaceAll(RegExp(r'/$'), '')}$rawUrl';
        }
        final deity = BhaktiDeity.fromJson(map);
        if (deity.isValidRemote) deities.add(deity);
      }
    }

    Map<String, int> parseSortMap(Object? raw) {
      if (raw is! Map) return const {};
      final out = <String, int>{};
      raw.forEach((key, value) {
        final id = key.toString().trim();
        if (id.isEmpty) return;
        final order = value is num ? value.toInt() : int.tryParse('$value');
        if (order != null) out[id] = order;
      });
      return out;
    }

    final sortRaw = json['sort'];
    final sortMap = sortRaw is Map ? Map<String, dynamic>.from(sortRaw) : const <String, dynamic>{};

    return RemoteDevotionalCatalog(
      version: (json['version'] as String?)?.trim() ?? '',
      aartis: aartis,
      deities: deities,
      aartiSort: parseSortMap(sortMap['aartis']),
      deitySort: parseSortMap(sortMap['deities']),
    );
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'aartis': aartis.map((a) => a.toJson()).toList(),
        'deities': deities.map((d) => d.toJson()).toList(),
        'sort': {'aartis': aartiSort, 'deities': deitySort},
      };
}

/// Local ids win on conflict; remotes append. [sort] pins then order the list.
///
/// A remote item that the server has withheld overrides the bundled copy of
/// the same id. Otherwise reopening the song would put the bundled Hindi and
/// Roman text back after `GET /api/v1/catalog` had removed it.
List<AartiItem> mergeAartiCatalogs(
  List<AartiItem> local,
  List<AartiItem> remote, {
  Map<String, int> aartiSort = const {},
}) {
  final remoteById = <String, AartiItem>{for (final item in remote) item.id: item};
  final localIds = <String>{};
  final merged = <AartiItem>[
    for (final item in local)
      if (localIds.add(item.id))
        remoteById.containsKey(item.id)
            ? applyRemoteRightsHold(item, remoteById[item.id]!)
            : item,
    for (final item in remote)
      if (localIds.add(item.id)) item,
  ];
  return applyAartiSortOrder(merged, aartiSort);
}

/// Keeps the bundled page, but copies a server hold onto it.
AartiItem applyRemoteRightsHold(AartiItem bundled, AartiItem remote) {
  if (!remote.lyricsWithheld && !remote.videoWithheld) return bundled;
  return bundled.copyWithRights(
    lyrics: remote.lyricsWithheld ? const [] : null,
    lyricsWithheld: remote.lyricsWithheld ? true : null,
    youtubeVideoId: remote.videoWithheld
        ? ''
        : (remote.youtubeVideoId.trim().isNotEmpty
              ? remote.youtubeVideoId
              : null),
    backupVideoIds: remote.videoWithheld
        ? const []
        : (remote.backupVideoIds.isNotEmpty ? remote.backupVideoIds : null),
    videoWithheld: remote.videoWithheld ? true : null,
  );
}

List<BhaktiDeity> mergeDeityCatalogs(
  List<BhaktiDeity> local,
  List<BhaktiDeity> remote, {
  Map<String, int> deitySort = const {},
}) {
  final remoteByKey = <String, BhaktiDeity>{
    for (final item in remote) item.key: item,
  };
  final seen = <String>{};
  final merged = <BhaktiDeity>[
    for (final item in local)
      if (seen.add(item.key))
        remoteByKey.containsKey(item.key)
            ? _mergeLocalWithRemoteDeity(item, remoteByKey[item.key]!)
            : item,
    for (final item in remote)
      if (seen.add(item.key)) item,
  ];
  return applyDeitySortOrder(merged, deitySort);
}

BhaktiDeity _mergeLocalWithRemoteDeity(BhaktiDeity local, BhaktiDeity remote) {
  List<String> union(List<String> a, List<String> b) {
    final out = <String>[];
    final seen = <String>{};
    for (final v in [...a, ...b]) {
      final t = v.trim();
      if (t.isNotEmpty && seen.add(t)) out.add(t);
    }
    return out;
  }

  return BhaktiDeity(
    key: local.key,
    aliases: union(local.aliases, remote.aliases),
    nameEn: remote.nameEn.trim().isNotEmpty ? remote.nameEn : local.nameEn,
    nameHi: remote.nameHi.trim().isNotEmpty ? remote.nameHi : local.nameHi,
    nameMr: remote.nameMr.trim().isNotEmpty ? remote.nameMr : local.nameMr,
    imageAsset: local.imageAsset,
    imageUrl: remote.imageUrl.trim().isNotEmpty ? remote.imageUrl : local.imageUrl,
    sortOrder: local.sortOrder,
    states: union(local.states, remote.states),
    searchTerms: union(local.searchTerms, remote.searchTerms),
    devotionalCategories: local.devotionalCategories.isNotEmpty
        ? local.devotionalCategories
        : remote.devotionalCategories,
    commonAcrossIndia: local.commonAcrossIndia || remote.commonAcrossIndia,
    shrineEn: remote.shrineEn.trim().isNotEmpty ? remote.shrineEn : local.shrineEn,
    shrineHi: remote.shrineHi.trim().isNotEmpty ? remote.shrineHi : local.shrineHi,
    shrineMr: remote.shrineMr.trim().isNotEmpty ? remote.shrineMr : local.shrineMr,
  );
}

/// Language priority inside each deity's devotional list:
/// Hindi (`hi`) -> Marathi (`mr`) -> unspecified (`''`) -> other languages.
int defaultAartiLanguageRank(AartiItem item) =>
    switch (item.language.trim().toLowerCase()) {
      'hi' => 0,
      'mr' => 1,
      '' => 2,
      _ => 3,
    };

/// Applies admin sort pins and sorts ascending, falling back to language priority
/// (`hi` -> `mr` -> unspecified -> other) then aarti-first order for ties.
List<AartiItem> applyAartiSortOrder(
  List<AartiItem> items,
  Map<String, int> aartiSort,
) {
  if (items.isEmpty) return items;
  final withOrder = <AartiItem>[
    for (final item in items)
      aartiSort.containsKey(item.id)
          ? item.copyWithSortOrder(aartiSort[item.id]!)
          : item,
  ];
  final indexed = [
    for (var i = 0; i < withOrder.length; i++) (i, withOrder[i]),
  ];
  indexed.sort((a, b) {
    final byOrder = a.$2.sortOrder.compareTo(b.$2.sortOrder);
    if (byOrder != 0) return byOrder;
    final byLang = defaultAartiLanguageRank(
      a.$2,
    ).compareTo(defaultAartiLanguageRank(b.$2));
    if (byLang != 0) return byLang;
    final byType = (a.$2.isAarti ? 0 : 1).compareTo(b.$2.isAarti ? 0 : 1);
    if (byType != 0) return byType;
    return a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

List<BhaktiDeity> applyDeitySortOrder(
  List<BhaktiDeity> items,
  Map<String, int> deitySort,
) {
  if (items.isEmpty) return items;
  final withOrder = <BhaktiDeity>[
    for (final item in items)
      deitySort.containsKey(item.key)
          ? item.copyWithSortOrder(deitySort[item.key]!)
          : item,
  ];
  final indexed = [
    for (var i = 0; i < withOrder.length; i++) (i, withOrder[i]),
  ];
  indexed.sort((a, b) {
    final byOrder = a.$2.sortOrder.compareTo(b.$2.sortOrder);
    return byOrder != 0 ? byOrder : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// Splits Sacred Collection cards into admin-pinned (sorted) + unpinned rest.
({List<AartiItem> pinned, List<AartiItem> rest}) splitAdminPinnedDeities(
  List<AartiItem> distinctByDeity,
  Map<String, int> deitySort,
  String Function(AartiItem item) deityKeyOf,
) {
  if (distinctByDeity.isEmpty) {
    return (pinned: const <AartiItem>[], rest: const <AartiItem>[]);
  }

  final pinned = <AartiItem>[];
  final rest = <AartiItem>[];
  for (final item in distinctByDeity) {
    final key = deityKeyOf(item);
    if (deitySort.containsKey(key) || deitySort.containsKey(item.deity)) {
      pinned.add(item);
    } else {
      rest.add(item);
    }
  }

  int orderOf(AartiItem item) {
    final key = deityKeyOf(item);
    return deitySort[key] ?? deitySort[item.deity] ?? AartiItem.unsetSortOrder;
  }

  pinned.sort((a, b) {
    final byOrder = orderOf(a).compareTo(orderOf(b));
    return byOrder != 0 ? byOrder : a.deity.compareTo(b.deity);
  });

  return (pinned: pinned, rest: rest);
}
