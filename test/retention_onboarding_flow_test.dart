import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/features/mandir/screens/real_garbhagriha_screen.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/ads_provider.dart';
import 'package:nitya_aarti/presentation/providers/akhand_diya_provider.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/screens/dashboard_screen.dart';
import 'package:nitya_aarti/presentation/screens/ishta_devta_screen.dart';
import 'package:nitya_aarti/presentation/widgets/akhand_jyot_bar.dart';
import 'package:nitya_aarti/presentation/widgets/nitya_aarti_shelf.dart';
import 'package:nitya_aarti/services/aarti_reminder_service.dart';
import 'package:nitya_aarti/services/app_open_ad_service.dart';
import 'package:nitya_aarti/services/app_permission_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapOnboarding(
  ProviderContainer container, {
  Locale locale = const Locale('hi'),
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
      home: const IshtaDevtaScreen(),
    ),
  );
}

Future<void> _pumpFrames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _drainWidgetTree(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 60)),
  );
  await tester.pump();
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'app_language': 'hi'});
    AppOpenAdService.instance.resetForTest();
    await AppPermissionService.resetPromptCounts();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('bhaktidhara/location_permission'),
          (call) async => 'denied',
        );
  });

  tearDown(() {
    AppOpenAdService.instance.resetForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('bhaktidhara/location_permission'),
          null,
        );
  });

  group('Onboarding -> Mandir -> Contextual Reminder -> Home retention flow', () {
    testWidgets(
      'selecting Ishta opens the Mandir, and the first back returns Home without the reminder sheet',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(_wrapOnboarding(container));
        await tester.pumpAndSettle();

        // Nothing is asked on the Ishta screen: Home asks after the Mandir.
        expect(
          await AppPermissionService.wasContextualNotificationPrompted(),
          isFalse,
        );
        expect(await AppPermissionService.wasFirstMandirExitDone(), isFalse);

        // Tap Lord Hanuman as Ishta Devta.
        final hanumanTile = find.byKey(const Key('ishta-Lord Hanuman'));
        await tester.ensureVisible(hanumanTile);
        await tester.pumpAndSettle();
        await tester.tap(hanumanTile);
        await _pumpFrames(tester, 500);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        // Goes straight into RealGarbhagrihaScreen with Hanuman seated & diya lit.
        expect(find.byType(RealGarbhagrihaScreen), findsOneWidget);
        expect(find.byType(MandirDashboardScreen), findsNothing);
        expect(container.read(jyotDeityProvider).key, 'Lord Hanuman');
        expect(container.read(akhandDiyaProvider)?.everLit, isTrue);
        expect(AppOpenAdService.instance.isOnboardingPending, isTrue);

        // First back only leaves the Mandir. The reminder sheet waits until
        // the next Mandir visit.
        await tester.tap(find.byType(BackButton));
        await _pumpFrames(tester, 800);

        expect(find.byKey(const Key('mandir-reminder-confirm')), findsNothing);
        expect(find.byType(RealGarbhagrihaScreen), findsNothing);
        expect(find.byType(MandirDashboardScreen), findsOneWidget);
        expect(AppOpenAdService.instance.isOnboardingPending, isFalse);
        expect(
          await AppPermissionService.wasContextualNotificationPrompted(),
          isTrue,
        );
        expect(await AppPermissionService.wasFirstMandirExitDone(), isTrue);
        expect((await AartiReminderService.load()).evening, isFalse);

        // Home hides AkhandJyotBar and NityaAartiShelf, showing the Puja Vidhi card instead.
        expect(find.byKey(const Key('home-akhand-jyot-bar')), findsNothing);
        expect(find.byKey(const Key('home-nitya-aarti-shelf')), findsNothing);
        expect(find.byType(AkhandJyotBar), findsNothing);
        expect(find.byType(NityaAartiShelf), findsNothing);
        expect(find.byKey(const Key('home-puja-vidhi-card')), findsOneWidget);

        await _drainWidgetTree(tester);
      },
    );

    testWidgets(
      'first Mandir back skips the reminder sheet and still returns Home',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(_wrapOnboarding(container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('ishta-Lord Ganesha')));
        await _pumpFrames(tester, 500);
        expect(find.byType(RealGarbhagrihaScreen), findsOneWidget);

        await tester.tap(find.byType(BackButton));
        await _pumpFrames(tester, 800);

        expect(find.byKey(const Key('mandir-reminder-dismiss')), findsNothing);
        expect(find.byType(MandirDashboardScreen), findsOneWidget);
        expect(find.byType(RealGarbhagrihaScreen), findsNothing);
        expect(
          await AppPermissionService.wasContextualNotificationPrompted(),
          isTrue,
        );
        expect(await AppPermissionService.wasFirstMandirExitDone(), isTrue);
        expect((await AartiReminderService.load()).any, isFalse);

        await _drainWidgetTree(tester);
      },
    );

    testWidgets(
      'the next Mandir visit shows the reminder sheet when leaving',
      (tester) async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(AppPermissionService.firstMandirExitKey, true);

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: const Locale('hi'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const RealGarbhagrihaScreen(),
                        ),
                      );
                    },
                    child: const Text('open mandir'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open mandir'));
        await _pumpFrames(tester, 400);

        await tester.tap(find.byType(BackButton));
        await _pumpFrames(tester, 500);

        expect(find.byKey(const Key('mandir-reminder-dismiss')), findsOneWidget);
        expect(find.byType(RealGarbhagrihaScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('mandir-reminder-dismiss')));
        await _pumpFrames(tester, 1200);

        expect(find.byType(RealGarbhagrihaScreen), findsNothing);
        expect(
          await AppPermissionService.wasReturnReminderSheetShown(),
          isTrue,
        );

        await _drainWidgetTree(tester);
      },
    );

    testWidgets(
      'skipping Ishta opens MandirDashboardScreen and clears onboarding pending',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(_wrapOnboarding(container));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('ishta-skip')));
        await _pumpFrames(tester, 500);

        expect(find.byType(MandirDashboardScreen), findsOneWidget);
        expect(find.byType(RealGarbhagrihaScreen), findsNothing);
        expect(AppOpenAdService.instance.isOnboardingPending, isFalse);

        await _drainWidgetTree(tester);
      },
    );
  });

  group('AppOpenAdService Session-2 & 12-hour cooldown', () {
    test('enforces 12-hour cooldown instead of 24 hours', () async {
      expect(AppOpenAdService.cooldown, const Duration(hours: 12));

      var fakeNow = DateTime(2026, 12, 6, 8, 0);
      final service = AppOpenAdService.instance..resetForTest(now: () => fakeNow);

      expect(await service.hasShownWithinCooldownForTest(), isFalse);
      await service.markShownAtForTest(fakeNow);

      fakeNow = fakeNow.add(const Duration(hours: 11, minutes: 59));
      expect(await service.hasShownWithinCooldownForTest(), isTrue);

      fakeNow = fakeNow.add(const Duration(minutes: 2));
      expect(await service.hasShownWithinCooldownForTest(), isFalse);
    });

    test('suppresses resume ad during onboarding and permission/share flows', () async {
      var fakeNow = DateTime(2026, 12, 6, 8, 0);
      final service = AppOpenAdService.instance..resetForTest(now: () => fakeNow);

      // Onboarding pending: background/resume never triggers an ad.
      service.setOnboardingPending(true);
      service.onAppPaused();
      expect(await service.onAppResumed(adsEnabled: true), isFalse);

      // Permission/share flow: pause/resume caused by an OS dialog is suppressed.
      service.setOnboardingPending(false);
      await service.runSuppressingResume(() async {
        service.onAppPaused();
      });
      expect(await service.onAppResumed(adsEnabled: true), isFalse);

      // Even 500ms after the OS dialog closes, grace window still protects resume.
      fakeNow = fakeNow.add(const Duration(milliseconds: 500));
      service.onAppPaused();
      expect(await service.onAppResumed(adsEnabled: true), isFalse);
    });
  });

  group('Permission prompt flag survives only within one install', () {
    void mockInstallTime(DateTime installTime) {
      PackageInfo.setMockInitialValues(
        appName: 'BhaktiDhara',
        packageName: 'com.kaldhone.bhaktidhara',
        version: '0.0.0',
        buildNumber: '0',
        buildSignature: '',
        installTime: installTime,
      );
    }

    tearDown(() {
      PackageInfo.setMockInitialValues(
        appName: 'BhaktiDhara',
        packageName: 'com.kaldhone.bhaktidhara',
        version: '0.0.0',
        buildNumber: '0',
        buildSignature: '',
      );
    });

    test('a flag restored by Auto Backup from an older install is ignored',
        () async {
      mockInstallTime(DateTime.utc(2026, 1, 1));
      await AppPermissionService.markContextualNotificationPrompted();
      expect(
        await AppPermissionService.wasContextualNotificationPrompted(),
        isTrue,
      );

      // Reinstall: prefs come back from the backup, the install time is new.
      mockInstallTime(DateTime.utc(2026, 12, 13));
      expect(
        await AppPermissionService.wasContextualNotificationPrompted(),
        isFalse,
      );
    });

    test('a bare flag from before install tracking is ignored after reinstall',
        () async {
      SharedPreferences.setMockInitialValues({
        'pref_contextual_notif_prompted': true,
      });
      mockInstallTime(DateTime.utc(2026, 12, 13));
      expect(
        await AppPermissionService.wasContextualNotificationPrompted(),
        isFalse,
      );
    });
  });
}
