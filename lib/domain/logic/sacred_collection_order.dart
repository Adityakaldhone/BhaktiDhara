/// Deities commonly worshipped on each civil weekday.
///
/// Tuesday is Hanuman and Devi (Mangalagauri, filed under Goddess Durga).
/// Ganesh stays in the standing order after the devotee's Ishta, because
/// Tuesday morning still opens with the Mangalvar deities first.
List<String> weekdayWorshippedDeityKeys(int weekday) {
  switch (weekday) {
    case DateTime.monday:
      return const ['Lord Shiva'];
    case DateTime.tuesday:
      return const ['Lord Hanuman', 'Goddess Durga'];
    case DateTime.wednesday:
      return const ['Lord Vitthal', 'Lord Ganesha'];
    case DateTime.thursday:
      return const ['Lord Datta', 'Sai Baba'];
    case DateTime.friday:
      return const ['Goddess Lakshmi', 'Goddess Durga'];
    case DateTime.saturday:
      return const ['Lord Hanuman', 'Lord Shani'];
    case DateTime.sunday:
      return const ['Surya Dev', 'Lord Khandoba'];
    default:
      return const [];
  }
}

/// Ashtavinayak yatra order. Each group is one shrine, matched on the
/// canonical deity key.
const List<List<String>> ashtavinayakMatchGroups = [
  ['mayureshwar', 'moreshwar', 'morgaon'],
  ['siddhivinayak', 'siddhatek'],
  ['ballaleshwar'],
  ['varadvinayak'],
  ['chintamani'],
  ['girijatmaj', 'lenyadri'],
  ['vighneshwar', 'vighnahar'],
  ['mahaganapati', 'ranjangaon'],
];

bool isKartikeyaKey(String key) {
  final normalized = key.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  const needles = [
    'kartik swami',
    'kartikeya',
    'kartikey',
    'कार्तिकेय',
    'skanda',
    'murugan',
    'subramanya',
  ];
  return needles.any(normalized.contains);
}

bool _keysMatch(String key, String expected) {
  return key.trim().toLowerCase() == expected.trim().toLowerCase();
}

bool isAshtavinayakGroup(String key, List<String> group) {
  final normalized = key.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  return group.any(normalized.contains);
}

/// Standing Sacred Collection order for one civil day.
///
/// 1. Deities worshipped on [weekday]
/// 2. The devotee's Ishta, when it is not already in that day list
/// 3. Lord Ganesha
/// 4. Lord Hanuman
/// 5. Kartikeya
/// 6. The eight Ashtavinayak, in yatra order
///
/// Everything else keeps its previous order behind this block.
class SacredCollectionOrder {
  final int weekday;
  final String ishtaKey;

  const SacredCollectionOrder({required this.weekday, this.ishtaKey = ''});

  /// Slot index for [canonicalKey], or null when the deity is not promoted.
  int? rankOf(String canonicalKey) {
    final key = canonicalKey.trim();
    if (key.isEmpty) return null;

    var slot = 0;
    int? found;

    void take(bool matches) {
      if (matches && found == null) found = slot;
      slot++;
    }

    for (final dayKey in weekdayWorshippedDeityKeys(weekday)) {
      take(_keysMatch(key, dayKey));
    }
    final ishta = ishtaKey.trim();
    if (ishta.isNotEmpty) take(_keysMatch(key, ishta));
    take(_keysMatch(key, 'Lord Ganesha'));
    take(_keysMatch(key, 'Lord Hanuman'));
    take(isKartikeyaKey(key));
    for (final group in ashtavinayakMatchGroups) {
      take(isAshtavinayakGroup(key, group));
    }
    return found;
  }

  /// Pulls promoted deities to the front in [rankOf] order. Unpromoted items
  /// keep their relative order. A deity is never duplicated.
  static List<T> arrange<T>(
    List<T> items,
    SacredCollectionOrder order,
    String Function(T item) keyOf,
  ) {
    final promoted = <({T item, int rank, int index})>[];
    final rest = <T>[];
    for (var i = 0; i < items.length; i++) {
      final rank = order.rankOf(keyOf(items[i]));
      if (rank == null) {
        rest.add(items[i]);
      } else {
        promoted.add((item: items[i], rank: rank, index: i));
      }
    }
    promoted.sort((a, b) {
      final byRank = a.rank.compareTo(b.rank);
      return byRank != 0 ? byRank : a.index.compareTo(b.index);
    });
    return [...promoted.map((entry) => entry.item), ...rest];
  }
}
