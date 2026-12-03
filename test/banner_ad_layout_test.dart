import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/domain/entities/granth.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/screens/dashboard_screen.dart';
import 'package:nitya_aarti/presentation/screens/deity_aarti_list_screen.dart';
import 'package:nitya_aarti/presentation/screens/granth_chapter_list_screen.dart';
import 'package:nitya_aarti/presentation/widgets/app_banner_ad.dart';
import 'package:nitya_aarti/services/ad_units.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget wrap(Widget home) => ProviderScope(
    overrides: [localeProvider.overrideWith((ref) => const Locale('en'))],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
      locale: const Locale('en'),
      home: home,
    ),
  );

  testWidgets(
    'Dashboard pins homeBanner under compact AppBar above RemoveAdsCard and stays fixed on scroll',
    (tester) async {
      await tester.pumpWidget(wrap(const MandirDashboardScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump();

      final removeAdsFinder = find.byKey(const Key('home-remove-ads'));
      final bannerFinder = find.byType(AppBannerAd);
      expect(find.byType(SliverAppBar), findsNothing);
      expect(removeAdsFinder, findsOneWidget);
      expect(bannerFinder, findsOneWidget);

      final bannerWidget = tester.widget<AppBannerAd>(bannerFinder);
      expect(bannerWidget.adUnitId, AdUnits.homeBanner);
      expect(bannerWidget.adaptive, isTrue);
      expect(bannerWidget.safeArea, isFalse);

      // Top banner sits directly beneath the AppBar and strictly ABOVE RemoveAdsCard.
      final titleBottom = tester.getBottomLeft(find.text('BhaktiDhara')).dy;
      final bannerTopBeforeScroll = tester.getTopLeft(bannerFinder).dy;
      expect(bannerTopBeforeScroll, greaterThanOrEqualTo(titleBottom));
      expect(
        tester.getBottomLeft(bannerFinder).dy,
        lessThanOrEqualTo(tester.getTopLeft(removeAdsFinder).dy),
      );
      expect(
        tester.getBottomLeft(bannerFinder).dy,
        lessThan(tester.getTopLeft(find.byType(BottomNavigationBar)).dy),
      );

      // Banner stays sticked under AppBar when scrolling the list.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getTopLeft(bannerFinder).dy, bannerTopBeforeScroll);
    },
  );

  testWidgets(
    'Aarti list and Granth chapter list mount adaptive contentBanner',
    (tester) async {
      await tester.pumpWidget(
        wrap(const DeityAartiListScreen(deity: 'Lord Ganesha')),
      );
      await tester.pump();

      var banner = tester.widget<AppBannerAd>(find.byType(AppBannerAd));
      expect(banner.adUnitId, AdUnits.contentBanner);
      expect(banner.adaptive, isTrue);

      const book = GranthBook(
        id: 1,
        slug: 'shiva-purana',
        title: {'en': 'Shiva Purana', 'hi': 'शिव पुराण', 'mr': 'शिव पुराण'},
        subtitle: {'en': 'Mahapurana', 'hi': 'महापुराण', 'mr': 'महापुराण'},
        description: {'en': '', 'hi': '', 'mr': ''},
        totalChapters: 0,
        totalVerses: 0,
        freeChapters: 0,
        isActive: true,
        isUnlocked: true,
      );
      await tester.pumpWidget(wrap(const GranthChapterListScreen(book: book)));
      await tester.pump();

      banner = tester.widget<AppBannerAd>(find.byType(AppBannerAd));
      expect(banner.adUnitId, AdUnits.contentBanner);
      expect(banner.adaptive, isTrue);
    },
  );
}
