import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/screens/bhandar_screen.dart';
import 'package:nitya_aarti/presentation/screens/calendar/calendar_screen.dart';
import 'package:nitya_aarti/presentation/screens/dashboard_screen.dart';
import 'package:nitya_aarti/presentation/screens/kundali_screen.dart';
import 'package:nitya_aarti/presentation/screens/panchang_screen.dart';
import 'package:nitya_aarti/presentation/screens/puja_book_screen.dart';
import 'package:nitya_aarti/presentation/widgets/akhand_jyot_bar.dart';
import 'package:nitya_aarti/presentation/widgets/nav_tab_icon.dart';
import 'package:nitya_aarti/presentation/widgets/app_banner_ad.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget home, {Locale locale = const Locale('en')}) {
  return ProviderScope(
    overrides: [localeProvider.overrideWith((ref) => locale)],
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
      home: home,
    ),
  );
}

Future<void> _pumpFrames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _drainFonts(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'app_language': 'en'});
  });

  group('Bhandar Tab & Spotlight Sacred Grid Hub', () {
    testWidgets(
      'Dashboard keeps Horoscope on 3rd tab, puts Bhandar on 4th tab without banner ad, and removes AkhandJyotBar from Home',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() async => await tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrap(const MandirDashboardScreen(), locale: const Locale('hi')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Home no longer shows AkhandJyotBar or NityaAartiShelf, and shows the Puja Vidhi card.
        expect(find.byType(AkhandJyotBar), findsNothing);
        expect(find.byKey(const Key('home-akhand-jyot-bar')), findsNothing);
        expect(find.byKey(const Key('home-nitya-aarti-shelf')), findsNothing);
        expect(find.byKey(const Key('home-puja-vidhi-card')), findsOneWidget);

        // Tapping Home's Puja Vidhi card opens PujaBookScreen.
        await tester.ensureVisible(
          find.byKey(const Key('home-puja-vidhi-card')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('home-puja-vidhi-card')));
        await tester.pumpAndSettle();
        expect(find.byType(PujaBookScreen), findsOneWidget);
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();

        final navBar = tester.widget<BottomNavigationBar>(
          find.byType(BottomNavigationBar),
        );
        expect((navBar.items[2].icon as NavTabIcon).label, 'राशिफल');
        expect((navBar.items[3].icon as NavTabIcon).label, 'भंडार');

        await tester.tap(find.text('भंडार'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byKey(const Key('bhandar-screen')), findsOneWidget);
        expect(find.text('भक्ति भंडार'), findsOneWidget);
        expect(find.text('पूजा विधि, व्रत व आरती'), findsOneWidget);
        expect(
          find.byKey(const Key('bhandar-card-pooja-book')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bhandar-card-panchang'), skipOffstage: false),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const Key('bhandar-card-panchang-calendar'),
            skipOffstage: false,
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bhandar-card-kundali'), skipOffstage: false),
          findsOneWidget,
        );

        // Home is offstage now (IndexedStack), and Bhandar mounts NO banner ad
        // inside Scaffold.bottomNavigationBar.
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        final bottomBarWidgets = find.descendant(
          of: find.byWidget(scaffold.bottomNavigationBar!),
          matching: find.byType(AppBannerAd),
        );
        expect(bottomBarWidgets, findsNothing);

        await _drainFonts(tester);
      },
    );

    testWidgets(
      'BhandarScreen spotlight & grid cards navigate cleanly and Puja Vidhi supports larger font',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 900));
        addTearDown(() async => await tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrap(const BhandarScreen(), locale: const Locale('en')),
        );
        await tester.pumpAndSettle();

        // 1. Renamed spotlight card: Puja Vidhi, Vrat & Aarti
        expect(find.text('Puja Vidhi, Vrat & Aarti'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('bhandar-card-pooja-book')),
        );
        await tester.tap(find.byKey(const Key('bhandar-card-pooja-book')));
        await tester.pumpAndSettle();
        expect(find.byType(PujaBookScreen), findsOneWidget);

        // Verify reader opens with larger text controls (A- / A+)
        await tester.tap(
          find.byKey(const Key('puja-book-item-vrat-nitya-puja')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PujaBookReaderScreen), findsOneWidget);
        expect(find.text('A+'), findsOneWidget);
        await tester.tap(find.text('A+'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();

        // 2. Panchang Calendar
        await tester.ensureVisible(
          find.byKey(const Key('bhandar-card-panchang-calendar')),
        );
        await tester.tap(
          find.byKey(const Key('bhandar-card-panchang-calendar')),
        );
        await _pumpFrames(tester, 600);
        expect(find.byType(CalendarScreen), findsOneWidget);
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();

        // 3. Janma Kundali
        await tester.ensureVisible(
          find.byKey(const Key('bhandar-card-kundali')),
        );
        await tester.tap(find.byKey(const Key('bhandar-card-kundali')));
        await tester.pumpAndSettle();
        expect(find.byType(KundaliScreen), findsOneWidget);
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        // 4. Daily Panchang
        await tester.dragUntilVisible(
          find.byKey(const Key('bhandar-card-panchang')),
          find.byType(ListView),
          const Offset(0, 300),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('bhandar-card-panchang')));
        await _pumpFrames(tester, 600);
        expect(find.byType(PanchangScreen), findsOneWidget);
        expect(find.byIcon(Icons.arrow_back_ios_new_rounded), findsOneWidget);

        await _drainFonts(tester);
      },
    );
  });
}
