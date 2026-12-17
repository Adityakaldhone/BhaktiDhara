import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/core/design/glass_tab_bar.dart';
import 'package:nitya_aarti/data/repositories/media_feed_repository.dart';
import 'package:nitya_aarti/domain/entities/media_feed.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/media_feed_providers.dart';
import 'package:nitya_aarti/presentation/screens/dashboard_screen.dart';
import 'package:nitya_aarti/presentation/screens/watch_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _EmptyRepo extends MediaFeedRepository {
  _EmptyRepo() : super(baseUrl: 'https://example.test');

  @override
  Future<FeedPage<WatchVideo>> fetchVideos({
    required String lang,
    String deity = '',
    String format = '',
    String topic = '',
    String q = '',
    String channel = '',
    int offset = 0,
  }) async => const FeedPage(items: [], hasMore: false, nextOffset: 0);
}

Widget _wrap({required bool watchOn}) {
  const locale = Locale('hi');
  return ProviderScope(
    overrides: [
      localeProvider.overrideWith((ref) => locale),
      watchTabEnabledProvider.overrideWithValue(watchOn),
      mediaFeedRepositoryProvider.overrideWithValue(_EmptyRepo()),
    ],
    child: const MaterialApp(
      locale: locale,
      localizationsDelegates: [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
      home: MandirDashboardScreen(),
    ),
  );
}

Future<void> _pumpFrames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<String> _labels(WidgetTester tester) =>
    tester.widget<GlassTabBar>(find.byType(GlassTabBar)).items.map((i) => i.label).toList();

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => SharedPreferences.setMockInitialValues({'app_language': 'hi'}));

  testWidgets('with the flag on, Watch takes Panchang\'s place in the tab bar', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(watchOn: true));
    await _pumpFrames(tester, 300);

    expect(_labels(tester), ['आज', 'आरती', 'मंदिर', 'देखें', 'ग्रंथ']);
    expect(find.byKey(const Key('nav-tab-panchang')), findsNothing);
    // Panchang is still one tap away on Today.
    expect(find.byKey(const Key('today-shortcut-panchang')), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav-tab-watch')));
    await _pumpFrames(tester, 600);
    final watch = tester.widget<WatchScreen>(find.byType(WatchScreen));
    expect(watch.active, isTrue);
    expect(watch.bottomInset, greaterThan(0));
  });

  testWidgets('with the flag off, the tab bar keeps Panchang', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_wrap(watchOn: false));
    await _pumpFrames(tester, 300);

    expect(_labels(tester), ['आज', 'आरती', 'मंदिर', 'पंचांग', 'ग्रंथ']);
    expect(find.byKey(const Key('nav-tab-watch')), findsNothing);
    expect(find.byType(WatchScreen), findsNothing);
  });
}
