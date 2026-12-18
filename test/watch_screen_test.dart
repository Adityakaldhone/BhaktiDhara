import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/data/repositories/media_feed_repository.dart';
import 'package:nitya_aarti/domain/entities/media_feed.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/media_feed_providers.dart';
import 'package:nitya_aarti/presentation/screens/watch_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = 'UCaayLD9i5x4MmIoVZxXSv_g';

WatchVideo _v(int id, {bool vertical = true, String deity = 'Lord Ganesha', String topic = 'aarti'}) => WatchVideo(
  id: id,
  isYoutube: true,
  youtubeId: 'A${id.toString().padLeft(10, '0')}',
  title: 'सुखकर्ता दुःखहर्ता $id',
  channel: 'भक्तिधारा',
  channelId: _channel,
  deity: deity,
  vertical: vertical,
  topic: topic,
  publishedAt: DateTime.now().toUtc().toIso8601String(),
);

class _FakeRepo extends MediaFeedRepository {
  _FakeRepo({this.pages = 1}) : super(baseUrl: 'https://example.test');

  final int pages;
  final requests = <({String format, String deity, String topic, String q, String channel, int offset})>[];
  final views = <int>[];

  @override
  Future<FeedPage<WatchVideo>> fetchVideos({
    required String lang,
    String deity = '',
    String format = '',
    String topic = '',
    String q = '',
    String channel = '',
    int offset = 0,
  }) async {
    requests.add((format: format, deity: deity, topic: topic, q: q, channel: channel, offset: offset));
    // Long videos get ids from 100, so the two rows never share one.
    final base = format == 'long' ? 100 : 0;
    return FeedPage(
      items: [for (var i = 0; i < 3; i++) _v(base + offset + i + 1, vertical: format != 'long')],
      hasMore: offset ~/ 3 + 1 < pages,
      nextOffset: offset + 3,
      deities: const [DeityCount('Lord Ganesha', 3), DeityCount('Lord Hanuman', 1)],
      topics: const [DeityCount('aarti', 2), DeityCount('katha', 1)],
    );
  }

  @override
  void recordView(int videoId) => views.add(videoId);

  final likes = <(int, bool)>[];

  @override
  Future<int?> setLike(int videoId, bool liked) async {
    likes.add((videoId, liked));
    return 41;
  }
}

Widget _app(_FakeRepo repo) => ProviderScope(
  overrides: [
    mediaFeedRepositoryProvider.overrideWithValue(repo),
    localeProvider.overrideWith((ref) => const Locale('mr')),
  ],
  child: const MaterialApp(home: Scaffold(body: WatchScreen(active: true))),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the home shows the newest short and long videos, kinds and deities', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _FakeRepo();
    await tester.pumpWidget(_app(repo));
    await _settle(tester);

    expect(repo.requests.map((r) => r.format).toSet(), {'short', 'long'});
    expect(find.text('पहा'), findsOneWidget);
    expect(find.byKey(const Key('watch-search')), findsOneWidget);
    expect(find.byKey(const Key('watch-menu')), findsOneWidget);
    expect(find.text('नवीन छोटे व्हिडिओ'), findsOneWidget);
    expect(find.text('नवीन मोठे व्हिडिओ'), findsOneWidget);
    expect(find.byKey(const Key('watch-card-1')), findsOneWidget);
    expect(find.byKey(const Key('watch-card-101')), findsOneWidget);
    expect(find.text('नवीन'), findsWidgets); // uploaded today
    // Kinds and deities add the short and long counts.
    expect(find.byKey(const Key('watch-topic-aarti')), findsOneWidget);
    expect(find.text('4 व्हिडिओ'), findsOneWidget);
    expect(find.byKey(const Key('watch-topic-mantra')), findsNothing);
    expect(find.byKey(const Key('watch-deity-Lord Hanuman')), findsOneWidget);
    // Nothing plays on the home.
    expect(find.byKey(const Key('watch-feed')), findsNothing);
  });

  testWidgets('a card opens the endless feed at that video, one at a time', (tester) async {
    final repo = _FakeRepo(pages: 3);
    await tester.binding.setSurfaceSize(const Size(400, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(repo));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('watch-card-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-feed')), findsOneWidget);
    expect(find.byKey(const Key('watch-feed-back')), findsOneWidget);
    expect(find.text('छोटे व्हिडिओ'), findsOneWidget); // the top bar says what is playing
    final frame = tester.getRect(find.byKey(const Key('watch-frame-2')));
    // A short takes nearly the whole screen, with the channel and actions under it.
    expect(frame.height, greaterThan(650));
    final channel = tester.getRect(find.byKey(const Key('watch-channel-2')));
    expect(channel.top, greaterThanOrEqualTo(frame.bottom));
    // No buttons under a short besides the channel.
    expect(find.byKey(const Key('watch-like-2')), findsNothing);
    expect(find.byKey(const Key('watch-subscribe-2')), findsNothing);
    // Only one video on screen: the next one does not peek in.
    expect(find.byKey(const Key('watch-frame-3')), findsNothing);
    expect(repo.views, [2]);

    // Swiping goes on into the next page from the server.
    for (var i = 0; i < 2; i++) {
      await tester.fling(find.byKey(const Key('watch-feed')), const Offset(0, -300), 1500);
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('watch-frame-4')), findsOneWidget);
    expect(repo.requests.where((r) => r.format == 'short').map((r) => r.offset), contains(3));
  });

  testWidgets('the endless feed shows each video once; its channel still has them all', (tester) async {
    final repo = _FakeRepo(pages: 3);
    await tester.binding.setSurfaceSize(const Size(400, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(repo));
    await _settle(tester);

    // 1 is watched, 2 only swiped past.
    await tester.tap(find.byKey(const Key('watch-card-1')));
    await tester.pumpAndSettle();
    await tester.fling(find.byKey(const Key('watch-feed')), const Offset(0, -300), 1500);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-frame-2')), findsOneWidget);
    // Going back up within the same visit still finds 1.
    await tester.fling(find.byKey(const Key('watch-feed')), const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-frame-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('watch-feed-back')));
    await tester.pumpAndSettle();

    // The home row drops them too, and the next in line move up.
    expect(find.byKey(const Key('watch-card-1')), findsNothing);
    expect(find.byKey(const Key('watch-card-2')), findsNothing);
    expect(find.byKey(const Key('watch-card-3')), findsOneWidget);
    expect(find.byKey(const Key('watch-card-4')), findsOneWidget);

    // "See all" starts at the first one not seen: 3.
    await tester.tap(
      find.descendant(of: find.byKey(const Key('watch-shelf-short')), matching: find.text('सर्व पाहा')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-frame-3')), findsOneWidget);
    await tester.tap(find.byKey(const Key('watch-feed-back')));
    await tester.pumpAndSettle();

    // 3 has now been seen as well. Next visit: 4 opens with nothing above it,
    // and below it comes 5.
    expect(find.byKey(const Key('watch-card-3')), findsNothing);
    await tester.tap(find.byKey(const Key('watch-card-4')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-frame-4')), findsOneWidget);
    await tester.fling(find.byKey(const Key('watch-feed')), const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-frame-4')), findsOneWidget);
    await tester.fling(find.byKey(const Key('watch-feed')), const Offset(0, -300), 1500);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-frame-5')), findsOneWidget);

    // The channel page shows every video, seen or not.
    await tester.tap(find.byKey(const Key('watch-channel-5')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('watch-channel-video-1')), findsOneWidget);
    expect(find.byKey(const Key('watch-channel-video-2')), findsOneWidget);

    // It is remembered on the phone.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('watch_seen_v1'), ['1', '2', '3', '4', '5']);
  });

  testWidgets('watched videos go to the history, kept on the phone', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_app(repo));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('watch-card-101')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('watch-feed-back')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('watch-menu')));
    await tester.pumpAndSettle();
    expect(find.text('पाहिलेले व्हिडिओ'), findsOneWidget);
    await tester.tap(find.byKey(const Key('watch-menu-history')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('watch-history-101')), findsOneWidget);
    expect(find.text('आज'), findsOneWidget);
    expect(find.text('हा इतिहास फक्त या फोनवर राहतो'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('watch_history_v1'), contains('A0000000101'));

    // Remove one, then undo.
    await tester.tap(find.byKey(const Key('watch-history-remove-101')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-history-101')), findsNothing);
    expect(find.text('अजून काही पाहिले नाही'), findsOneWidget);
    await tester.tap(find.text('परत आणा'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-history-101')), findsOneWidget);

    // Clear all asks first.
    await tester.tap(find.byKey(const Key('watch-history-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('watch-history-clear-yes')));
    await tester.pumpAndSettle();
    expect(find.text('अजून काही पाहिले नाही'), findsOneWidget);
  });

  testWidgets('a long video opens a watch page whose list scrolls on its own', (tester) async {
    final repo = _FakeRepo(pages: 3);
    await tester.binding.setSurfaceSize(const Size(400, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(repo));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('watch-card-101')));
    await tester.pumpAndSettle();
    await _settle(tester);
    expect(find.byKey(const Key('watch-page')), findsOneWidget);
    expect(find.byKey(const Key('watch-feed')), findsNothing);
    final player = tester.getRect(find.byKey(const Key('watch-frame-101')));
    expect(player.width, 400);
    // Scrolling the list leaves the player where it is.
    await tester.drag(find.byKey(const Key('watch-upnext-list')), const Offset(0, -200));
    await _settle(tester);
    expect(tester.getRect(find.byKey(const Key('watch-frame-101'))), player);
    // The list kept loading more as it scrolled.
    expect(repo.requests.where((r) => r.format == 'long').map((r) => r.offset), contains(3));
    // Tapping a video in the list plays it at the top.
    await tester.tap(find.byKey(const Key('watch-upnext-103')));
    await _settle(tester);
    expect(find.byKey(const Key('watch-frame-103')), findsOneWidget);
    expect(repo.views, [101, 103]);
  });

  testWidgets('the channel name opens all of that channel\'s videos in a grid', (tester) async {
    final repo = _FakeRepo();
    await tester.binding.setSurfaceSize(const Size(400, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(repo));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('watch-card-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('watch-channel-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-channel-grid')), findsOneWidget);
    expect(repo.requests.where((r) => r.channel == _channel).map((r) => r.format).toSet(), {'short', 'long'});
    expect(find.byKey(const Key('watch-channel-video-3')), findsOneWidget);
    // Shorts three to a row.
    final a = tester.getRect(find.byKey(const Key('watch-channel-video-1')));
    final c = tester.getRect(find.byKey(const Key('watch-channel-video-3')));
    expect(a.top, c.top);
    await tester.tap(find.byKey(const Key('watch-channel-tab-long')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('watch-channel-video-101')), findsOneWidget);
  });

  testWidgets('a kind opens a feed of that kind', (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = _FakeRepo();
    await tester.pumpWidget(_app(repo));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('watch-topic-katha')));
    await tester.pumpAndSettle();
    expect(repo.requests.last.topic, 'katha');
    expect(find.byKey(const Key('watch-feed')), findsOneWidget);
  });

  testWidgets('search asks the server for the words typed', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_app(repo));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('watch-search')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('watch-search-field')), 'गणपती');
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(repo.requests.last.q, 'गणपती');
    expect(find.byKey(const Key('watch-search-1')), findsOneWidget);
    // Words that are not a channel name show no channel.
    expect(find.byKey(const Key('watch-search-channel-$_channel')), findsNothing);

    // A channel's name shows the channel on top; it opens all its videos.
    await tester.enterText(find.byKey(const Key('watch-search-field')), 'भक्ति धारा');
    await tester.pump(const Duration(milliseconds: 500));
    await _settle(tester);
    expect(find.byKey(const Key('watch-search-channel-$_channel')), findsOneWidget);
    await tester.tap(find.byKey(const Key('watch-search-channel-$_channel')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('watch-channel-grid')), findsOneWidget);
  });

  test('history keeps progress and knows half-watched from finished', () async {
    final history = WatchHistoryNotifier();
    await history.opened(_v(1));
    await history.progress(1, 30, 300);
    expect(history.state.single.resumable, isTrue);
    await history.progress(1, 290, 300);
    expect(history.state.single.finished, isTrue);
    // A looping short starting over stays finished.
    await history.progress(1, 4, 300);
    expect(history.state.single.finished, isTrue);
    await history.opened(_v(2));
    expect(history.state.map((e) => e.video.id), [2, 1]);
    final again = WatchHistoryNotifier();
    await again.opened(_v(3));
    expect(again.state.map((e) => e.video.id), [3, 2, 1]);
  });

  test('the player HTML reports errors and progress, and can resume', () {
    final html = watchPlayerHtml(_v(1), startAt: 42);
    expect(html, contains('WatchPlayer.postMessage'));
    expect(html, contains('onError'));
    expect(html, contains("videoId:'A0000000001'"));
    expect(html, contains('start=42'));
    expect(html, contains("'time:'"));
    // On screen it plays straight away.
    expect(html, contains('active=true'));
  });

  test('a player waiting off screen loads paused and silent, ready to start', () {
    final html = watchPlayerHtml(_v(1), active: false);
    expect(html, contains('active=false'));
    expect(html, contains('autoplay:0'));
    expect(html, contains('player.mute()'));
    expect(html, contains('window.wpActivate'));
    expect(html, contains('window.wpDeactivate'));
    // It tells the app when it really plays, so the picture can go.
    expect(html, contains("report('playing')"));
  });

  test('video JSON carries the kind and upload time', () {
    final parsed = WatchVideo.fromJson({
      'id': 3, 'kind': 'youtube', 'youtubeId': 'A0000000003', 'channelId': _channel,
      'channelAvatar': 'http://insecure.test/a.jpg', 'topic': 'katha', 'publishedAt': '2026-12-10T10:00:00+00:00',
    }, baseUrl: 'https://example.test');
    expect(parsed!.channelAvatar, isNull);
    expect(parsed.topic, 'katha');
    expect(WatchVideo.fromJson(parsed.toJson(), baseUrl: '')!.publishedAt, '2026-12-10T10:00:00+00:00');
  });
}
