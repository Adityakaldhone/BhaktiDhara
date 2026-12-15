import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/data/repositories/media_feed_repository.dart';
import 'package:nitya_aarti/domain/entities/media_feed.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/media_feed_providers.dart';
import 'package:nitya_aarti/presentation/screens/today/today_view.dart';
import 'package:nitya_aarti/presentation/screens/wallpapers_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Wallpaper _w(int id, {DateTime? created}) => Wallpaper(
  id: id,
  thumbUrl: 'https://example.test/t$id.webp',
  hdUrl: 'https://example.test/h$id.jpg',
  width: 1600,
  height: 3200,
  createdAt: created,
);

const _hanuman = WallpaperCategory(
  id: 1,
  slug: 'hanuman',
  deityKey: 'Lord Hanuman',
  names: {'mr': 'हनुमान', 'hi': 'हनुमान', 'en': 'Hanuman'},
  count: 40,
);
const _ganesh = WallpaperCategory(
  id: 2,
  slug: 'ganesha',
  names: {'mr': 'गणपती', 'en': 'Ganesha'},
  count: 1,
);

class _FakeRepo extends MediaFeedRepository {
  _FakeRepo() : super(baseUrl: 'https://example.test');

  final requested = <(String, int)>[];

  @override
  Future<WallpaperCatalog> fetchWallpaperCatalog() async =>
      WallpaperCatalog(categories: const [_hanuman, _ganesh], latest: [_w(1)], total: 41);

  @override
  Future<FeedPage<Wallpaper>> fetchWallpapers({String category = '', int offset = 0}) async {
    requested.add((category, offset));
    // Two pages of 30 and 10.
    final count = offset == 0 ? 30 : 10;
    return FeedPage(
      items: [for (var i = 0; i < count; i++) _w(offset + i + 1, created: offset + i == 0 ? DateTime.now() : DateTime(2020))],
      hasMore: offset == 0,
      nextOffset: offset + count,
    );
  }
}

Widget _app(_FakeRepo repo, {String lang = 'mr'}) => ProviderScope(
  overrides: [
    mediaFeedRepositoryProvider.overrideWithValue(repo),
    localeProvider.overrideWith((ref) => Locale(lang)),
  ],
  child: const MaterialApp(home: WallpaperCategoriesScreen()),
);

void main() {
  cardFacesTests();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('deity grid opens a deity, its wallpapers, and the viewer', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_app(repo));
    await tester.pump();
    await tester.pump();

    expect(find.text('देवता निवडा'), findsOneWidget);
    expect(find.text('हनुमान'), findsOneWidget);
    expect(find.text('40 वॉलपेपर'), findsOneWidget);
    expect(find.text('गणपती'), findsOneWidget);

    await tester.tap(find.byKey(const Key('wallpaper-category-hanuman')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wallpaper-category-screen-hanuman')), findsOneWidget);
    expect(repo.requested.first, ('hanuman', 0));
    expect(find.byKey(const Key('wallpaper-tile-1')), findsOneWidget);
    // Only the wallpaper added this week is marked new.
    expect(find.text('नवीन'), findsOneWidget);

    await tester.tap(find.byKey(const Key('wallpaper-tile-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wallpaper-viewer')), findsOneWidget);
    expect(find.text('2 / 40'), findsOneWidget);
    expect(find.byKey(const Key('wallpaper-save')), findsOneWidget);
    expect(find.byKey(const Key('wallpaper-share')), findsOneWidget);
  });

  testWidgets('scrolling the grid or swiping the viewer loads the next page', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mediaFeedRepositoryProvider.overrideWithValue(repo),
          localeProvider.overrideWith((ref) => const Locale('en')),
        ],
        child: const MaterialApp(home: WallpaperCategoryScreen(category: _hanuman)),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(find.byKey(const Key('wallpaper-tile-27')), 300);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wallpaper-tile-27')));
    await tester.pumpAndSettle();
    expect(find.text('27 / 40'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1500);
    await tester.pumpAndSettle();
    expect(find.text('28 / 40'), findsOneWidget);
    expect(repo.requested, contains(('hanuman', 30)));
  });

  testWidgets('English names and counts; one wallpaper is singular', (tester) async {
    await tester.pumpWidget(_app(_FakeRepo(), lang: 'en'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Choose a deity'), findsOneWidget);
    expect(find.text('Ganesha'), findsOneWidget);
    expect(find.text('1 wallpaper'), findsOneWidget);
  });

  test('catalog parsing skips broken entries and keeps names per language', () {
    final catalog = WallpaperCatalog.fromJson({
      'categories': [
        {
          'id': 3,
          'slug': 'vitthal',
          'names': {'mr': 'विठ्ठल', 'en': 'Vitthal'},
          'count': 4,
          'cover': {'id': 9, 'thumbUrl': '/api/v1/greetings/media/a.webp', 'hdUrl': '/api/v1/greetings/media/a.jpg'},
        },
        {'id': 'x'},
        {'id': 4, 'slug': ''},
      ],
      'latest': [
        {'id': 9, 'thumbUrl': '/t.webp', 'hdUrl': '/h.jpg', 'createdAt': '2026-12-15T10:00:00+00:00'},
      ],
      'total': 4,
    }, baseUrl: 'https://bhaktidharaapp.in');
    expect(catalog.categories.single.name('hi'), 'Vitthal');
    expect(catalog.categories.single.name('mr'), 'विठ्ठल');
    expect(catalog.categories.single.cover!.thumbUrl, 'https://bhaktidharaapp.in/api/v1/greetings/media/a.webp');
    expect(catalog.latest.single.createdAt, DateTime.utc(2026, 12, 15, 10));
    final again = WallpaperCatalog.fromJson(catalog.toJson(), baseUrl: 'https://bhaktidharaapp.in');
    expect(again.categories.single.slug, 'vitthal');
    expect(again.latest.single.createdAt, catalog.latest.single.createdAt);
  });
}

WallpaperCategory _cat(int id, String key, {bool cover = true}) => WallpaperCategory(
  id: id,
  slug: 'c$id',
  deityKey: key,
  names: {'en': key},
  count: 5,
  cover: cover ? _w(id) : null,
);

void cardFacesTests() {
  group("Today wallpaper card", () {
    test('shows Radha, Shiva and Krishna with Krishna in front', () {
      final catalog = WallpaperCatalog(
        categories: [
          _cat(1, 'Lord Rama'),
          _cat(2, 'Lord Krishna'),
          _cat(3, 'Lord Shiva'),
          _cat(4, 'Radha'),
        ],
        latest: [_w(9)],
        total: 20,
      );
      expect([for (final c in wallpaperCardCategories(catalog)) c.deityKey], ['Radha', 'Lord Shiva', 'Lord Krishna']);
    });

    test('fills a missing deity from the other categories', () {
      final catalog = WallpaperCatalog(
        categories: [
          _cat(1, 'Lord Rama'),
          _cat(2, 'Lord Krishna'),
          _cat(3, 'Lord Shiva', cover: false),
        ],
        latest: [_w(9)],
        total: 10,
      );
      expect([for (final c in wallpaperCardCategories(catalog)) c.deityKey], ['Lord Rama', 'Lord Krishna']);
    });
  });
}
