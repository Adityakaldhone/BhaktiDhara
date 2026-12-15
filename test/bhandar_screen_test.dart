import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/core/design/glass_tab_bar.dart';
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
      'Dashboard moves Bhandar into the Panchang and Granth tabs, with no ad in the tab bar',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() async => await tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrap(const MandirDashboardScreen(), locale: const Locale('hi')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Home is the Today screen: no AkhandJyotBar or NityaAartiShelf, and
        // the Today shortcuts are there.
        expect(find.byType(AkhandJyotBar), findsNothing);
        expect(find.byKey(const Key('home-akhand-jyot-bar')), findsNothing);
        expect(find.byKey(const Key('home-nitya-aarti-shelf')), findsNothing);
        expect(find.byKey(const Key('today-shortcut-puja-vidhi')), findsOneWidget);
        expect(find.byKey(const Key('today-shortcut-panchang')), findsOneWidget);
        // The horoscope card never names a rashi the devotee hasn't picked.
        expect(
          find.descendant(
            of: find.byKey(const Key('today-shortcut-rashi')),
            matching: find.textContaining('मेष'),
          ),
          findsNothing,
        );

        // The Aarti shortcut opens the Aarti tab directly.
        final aarti = find.byKey(const Key('today-shortcut-aarti'));
        await tester.ensureVisible(aarti);
        await tester.pump();
        await tester.tap(aarti);
        await _pumpFrames(tester, 600);
        expect(find.byKey(const Key('home-search-textfield')), findsOneWidget);

        final bar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
        expect(bar.items.map((i) => i.label), [
          'आज',
          'आरती',
          'मंदिर',
          'पंचांग',
          'ग्रंथ',
        ]);

        // पंचांग: the almanac half of Bhandar.
        await tester.tap(find.byKey(const Key('nav-tab-panchang')));
        await _pumpFrames(tester, 600);
        expect(find.byKey(const Key('panchang-tab')), findsOneWidget);
        expect(find.byKey(const Key('hub-panchang-today')), findsOneWidget);
        expect(find.byKey(const Key('hub-panchang-calendar')), findsOneWidget);
        expect(
          find.byKey(const Key('hub-panchang-kundali'), skipOffstage: false),
          findsOneWidget,
        );

        // ग्रंथ: granths and puja vidhi; Puja Vidhi opens the Puja Book.
        await tester.tap(find.byKey(const Key('nav-tab-granth')));
        await _pumpFrames(tester, 600);
        expect(find.byKey(const Key('granth-tab')), findsOneWidget);
        await tester.tap(find.byKey(const Key('hub-granth-puja-vidhi')));
        await tester.pumpAndSettle();
        expect(find.byType(PujaBookScreen), findsOneWidget);
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
        await tester.pumpAndSettle();

        // The floating tab bar never carries a banner ad.
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(
          find.descendant(
            of: find.byWidget(scaffold.bottomNavigationBar!),
            matching: find.byType(AppBannerAd),
          ),
          findsNothing,
        );

        // Unmount, then let delayed timers run out: the analytics flush the
        // hub tap started (5 s, then a 5 s request timeout).
        await tester.pumpWidget(const SizedBox.shrink());
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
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
