import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/domain/logic/sacred_collection_order.dart';

void main() {
  final tuesday = DateTime(2026, 12, 8, 7);

  List<String> arranged(int weekday, String? ishta, List<String> keys) {
    return SacredCollectionOrder.arrange(
      keys,
      SacredCollectionOrder(weekday: weekday, ishtaKey: ishta ?? ''),
      (key) => key,
    );
  }

  test(
    'Tuesday leads with Hanuman and Durga, then Ishta, Ganesh, Kartikeya, Ashtavinayak',
    () {
      expect(tuesday.weekday, DateTime.tuesday);
      final order = arranged(DateTime.tuesday, 'Lord Shiva', const [
        'Lord Vitthal',
        'Mahaganapati (Ranjangaon)',
        'Lord Ganesha',
        'Kartik Swami',
        'Mayureshwar (Morgaon)',
        'Goddess Durga',
        'Sai Baba',
        'Lord Hanuman',
        'Lord Shiva',
        'Ballaleshwar (Pali)',
      ]);
      expect(order, [
        'Lord Hanuman',
        'Goddess Durga',
        'Lord Shiva',
        'Lord Ganesha',
        'Kartik Swami',
        'Mayureshwar (Morgaon)',
        'Ballaleshwar (Pali)',
        'Mahaganapati (Ranjangaon)',
        'Lord Vitthal',
        'Sai Baba',
      ]);
    },
  );

  test('a Tuesday Ishta that is already Hanuman is not shown twice', () {
    expect(
      arranged(DateTime.tuesday, 'Lord Hanuman', const [
        'Lord Ganesha',
        'Lord Hanuman',
        'Goddess Durga',
        'Sai Baba',
      ]),
      ['Lord Hanuman', 'Goddess Durga', 'Lord Ganesha', 'Sai Baba'],
    );
  });

  test('Monday puts Shiva first and still keeps Ganesh ahead of the rest', () {
    expect(
      arranged(DateTime.monday, null, const [
        'Sai Baba',
        'Lord Ganesha',
        'Lord Shiva',
        'Lord Hanuman',
      ]),
      ['Lord Shiva', 'Lord Ganesha', 'Lord Hanuman', 'Sai Baba'],
    );
  });

  test(
    'admin-featured Datta sits second, right after the Ishta, on Thursday',
    () {
      final order = SacredCollectionOrder.arrange(
        const [
          'Lord Datta',
          'Sai Baba',
          'Lord Ganesha',
          'Lord Shiva',
          'Lord Vitthal',
        ],
        const SacredCollectionOrder(
          weekday: DateTime.thursday,
          ishtaKey: 'Lord Shiva',
          featuredKeys: {'Lord Datta'},
        ),
        (key) => key,
      );
      expect(order.take(3), ['Lord Shiva', 'Lord Datta', 'Sai Baba']);
    },
  );

  test('featured deity is first without an Ishta and beats Friday deities', () {
    final order = SacredCollectionOrder.arrange(
      const ['Goddess Lakshmi', 'Goddess Durga', 'Lord Ganesha', 'Shukra Dev'],
      const SacredCollectionOrder(
        weekday: DateTime.friday,
        featuredKeys: {'Shukra Dev'},
      ),
      (key) => key,
    );
    expect(order, [
      'Shukra Dev',
      'Goddess Lakshmi',
      'Goddess Durga',
      'Lord Ganesha',
    ]);
  });
}
