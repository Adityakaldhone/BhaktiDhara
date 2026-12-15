import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/aarti_providers.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/remote_config_provider.dart';
import 'package:nitya_aarti/presentation/screens/dashboard_screen.dart';
import 'package:nitya_aarti/services/backend_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    BackendService.debugSearchTelemetryObserver = null;
  });

  tearDown(() {
    BackendService.debugSearchTelemetryObserver = null;
  });

  Widget wrapApp(ProviderContainer container) {
    return UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
        locale: Locale('en'),
        home: MandirDashboardScreen(),
      ),
    );
  }

  testWidgets(
    'Focusing Home search moves bar up so results stay visible above keyboard and logs debounced API search',
    (tester) async {
      // Simulate a standard mobile screen (390 x 844 logical pixels at 3x).
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          localeProvider.overrideWith((ref) => const Locale('en')),
          appVersionProvider.overrideWith((ref) async => '1.0.0'),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      });

      final loggedSearches = <Map<String, dynamic>>[];
      BackendService.debugSearchTelemetryObserver = loggedSearches.add;

      await tester.pumpWidget(wrapApp(container));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();

      // Today opens first; search lives on the Aarti tab.
      expect(find.byKey(const Key('today-shortcut-puja-vidhi')), findsOneWidget);
      await tester.tap(find.byKey(const Key('nav-tab-aarti')));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final searchField = find.byKey(const Key('home-search-textfield'));
      expect(searchField, findsOneWidget);
      expect(find.text('Aarti collection'), findsOneWidget);

      // Tap search field and simulate a ~300dp soft keyboard opening (900px @ 3x DPR).
      await tester.tap(searchField);
      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // The tab title collapses so search bar & results sit above the keyboard.
      expect(find.text('Aarti collection'), findsNothing);
      expect(find.byKey(const Key('home-request-section-card')), findsNothing);

      await tester.enterText(searchField, 'Umiya');
      await tester.pump(const Duration(milliseconds: 300));

      expect(container.read(searchQueryProvider), 'Umiya');

      const keyboardTopLogical =
          844.0 - 300.0; // 544dp visible height above keyboard
      final searchBarBottom = tester.getBottomLeft(searchField).dy;
      expect(searchBarBottom, lessThan(keyboardTopLogical));

      final firstResultCard = find.text('Umiya Maa Ni Aarti').first;
      expect(firstResultCard, findsOneWidget);
      expect(
        tester.getBottomLeft(firstResultCard).dy,
        lessThanOrEqualTo(keyboardTopLogical),
      );

      // Debounced search telemetry waits past typing (1.2s) and fires once.
      expect(loggedSearches, isEmpty);
      await tester.pump(const Duration(milliseconds: 1000));

      expect(loggedSearches, hasLength(1));
      expect(loggedSearches.single['query'], 'Umiya');
      expect(loggedSearches.single['source'], 'typed');
      expect(loggedSearches.single['locale'], 'en');
      expect(loggedSearches.single['resultsCount'], greaterThan(0));

      // Submitting a zero-result query logs immediately with resultsCount == 0
      // and keeps the Request CTA visible above the keyboard.
      await tester.enterText(searchField, 'zzzznotfound');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(loggedSearches, hasLength(2));
      expect(loggedSearches.last['query'], 'zzzznotfound');
      expect(loggedSearches.last['resultsCount'], 0);
      expect(loggedSearches.last['source'], 'submit');
      expect(
        tester.getBottomLeft(find.text('No Aarti found for "zzzznotfound"')).dy,
        lessThanOrEqualTo(keyboardTopLogical),
      );
    },
  );
}
