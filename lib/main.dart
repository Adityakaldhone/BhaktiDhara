import 'core/analytics/analytics_service.dart';
import 'features/voice_agent/domain/home_voice_commands.dart';
import 'features/voice_agent/presentation/widgets/bhakti_wake_host.dart';
import 'core/analytics/clarity_service.dart';
import 'core/device_tier.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';

import 'core/theme/theme.dart';
import 'domain/entities/app_remote_config.dart';
import 'domain/entities/panchang_city.dart';
import 'presentation/providers/display_prefs_provider.dart';
import 'presentation/providers/ads_provider.dart';
import 'presentation/providers/locale_provider.dart';
import 'presentation/providers/panchang_provider.dart';
import 'presentation/providers/premium_provider.dart';
import 'presentation/providers/remote_catalog_provider.dart';
import 'presentation/providers/remote_config_provider.dart';
import 'presentation/providers/subscription_provider.dart';
import 'presentation/providers/horoscope_provider.dart';
import 'presentation/screens/deferred_screens.dart';
import 'presentation/screens/language_selection_screen.dart';
import 'presentation/widgets/remote_notices.dart';
import 'services/aarti_reminder_service.dart';
import 'services/admob_service.dart';
import 'services/akhand_diya_service.dart';
import 'services/app_open_ad_service.dart';
import 'services/app_update_service.dart';
import 'services/backend_service.dart';
import 'services/panchang_city_storage.dart';
import 'services/panchang_reminder_service.dart';
import 'services/push_notification_service.dart';

void main([List<String> args = const []]) {
  WidgetsFlutterBinding.ensureInitialized();
  DeviceTier.init(args);
  // Keep decoded image memory bounded on Android 11 and lower-RAM devices.
  PaintingBinding.instance.imageCache
    ..maximumSize = DeviceTier.current.isLowEnd ? 80 : 120
    ..maximumSizeBytes = (DeviceTier.current.isLowEnd ? 28 : 40) << 20;
  AnalyticsService.init();

  // Instant launch: Render widget tree immediately on frame 0 without blocking on disk/network I/O
  runApp(
    const bool.fromEnvironment('PERF_NO_CLARITY')
        ? const ProviderScope(child: NityaAartiApp())
        : ClarityService.wrapWithClarity(
            projectId: _clarityProjectId,
            child: const ProviderScope(child: NityaAartiApp()),
          ),
  );
}

const _clarityProjectId = 'yrz6tdkktv';

class NityaAartiApp extends ConsumerStatefulWidget {
  const NityaAartiApp({super.key});

  @override
  ConsumerState<NityaAartiApp> createState() => _NityaAartiAppState();
}

class _NityaAartiAppState extends ConsumerState<NityaAartiApp>
    with WidgetsBindingObserver {
  static const _resumeRefreshCooldown = Duration(seconds: 60);
  DateTime? _lastResumeRefreshAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // 1. Asynchronously restore user-selected language if previously saved
      final isNewUser = await shouldShowLanguageSelection();
      AppOpenAdService.instance.setOnboardingPending(isNewUser);
      final savedLang = await loadUserLanguageCode();
      if (savedLang != null && mounted) {
        ref.read(localeProvider.notifier).state = Locale(savedLang);
      }

      // 2. Pre-warm remote config + catalog caches in background
      BackendService.loadCachedRemoteConfig();
      BackendService.loadCachedRemoteCatalog();
      ref.read(remoteCatalogProvider); // starts network refresh

      // 3. Initialize AdMob after frame 0 settles so Dynamite classloading &
      // Chromium WebView don't stall Android <= 11 cold startup.
      if (!kIsWeb) {
        Future.delayed(const Duration(milliseconds: 1200), () async {
          await AdMobService.instance.ensureInitialized();
          if (!mounted) return;
          final adsEnabled = ref.read(showAdsProvider);
          // Load the App Open ad only when it can be shown. A new user's first
          // session never shows one, and the rewarded interstitial is loaded
          // later, on the Horoscope or Panchang screen, after its cooldown.
          if (!isNewUser) {
            AppOpenAdService.instance.showForExistingUserIfEligible(
              adsEnabled: adsEnabled,
              waitForLoad: true,
            );
          }
        });
      }

      // 4. Background analytics ping & Clarity session tagging
      final userLang = ref.read(userLanguageCodeProvider);
      BackendService.sendAnonymousPing(
        locale: resolveStartupLocale(userLang).languageCode,
      );
      BackendService.getAnonymousDeviceId().then(ClarityService.setUserId);
      ClarityService.setRemoteEnabled(
        ref.read(remoteConfigProvider).isEnabled(AppRemoteConfig.sessionReplay),
      );
      ref.listenManual<bool>(
        remoteConfigProvider.select((c) => c.isEnabled(AppRemoteConfig.sessionReplay)),
        (_, on) => ClarityService.setRemoteEnabled(on),
      );
      AnalyticsService.logAppLaunch();
      BackendService.syncAppInstanceId(trigger: 'app_launch');

      // 5. Eagerly initialize subscription & 7-day free trial state
      ref.read(subscriptionProvider);
      final savedCity = await PanchangCityStorage.load();
      if (mounted && ref.read(selectedPanchangCityProvider) == kDefaultCity) {
        ref.read(selectedPanchangCityProvider.notifier).state = savedCity;
      }
      await PushNotificationService.init();
      if (!mounted) return;
      _syncPushTopics();
      // Each reminder call runs on Android's main thread, so the upkeep waits
      // until the first screen has settled and the user can scroll freely.
      Future.delayed(DeviceTier.current.startupUpkeepDelay, () {
        if (!mounted) return;
        final lang = ref.read(localeProvider).languageCode;
        AartiReminderService.reapply(lang);
        AkhandDiyaService.reapply(lang);
        // Reschedules only when the date, language, city, permission or
        // setting changed: at most once a day instead of ~50 plugin calls at
        // every launch.
        PanchangReminderService.reapplyIfChanged(
          lang: lang,
          city: ref.read(selectedPanchangCityProvider),
        );
      });
      PushNotificationService.onPermissionGranted = () {
        if (!mounted) return;
        PanchangReminderService.reapply(
          lang: ref.read(localeProvider).languageCode,
          city: ref.read(selectedPanchangCityProvider),
        );
      };
      PushNotificationService.handlePendingTap();

      // 6. Google Play in-app update (staggered by 4s to prevent startup GMS Binder lock contention)
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted) {
          AppUpdateService.checkForUpdateAutomatically();
        }
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      AppOpenAdService.instance.onAppPaused();
      return;
    }
    if (state == AppLifecycleState.resumed) {
      if (mounted) {
        AppOpenAdService.instance.onAppResumed(
          adsEnabled: ref.read(showAdsProvider),
        );
        PanchangReminderService.reapplyIfChanged(
          lang: ref.read(localeProvider).languageCode,
          city: ref.read(selectedPanchangCityProvider),
        );
      }
      final now = DateTime.now();
      if (_lastResumeRefreshAt != null &&
          now.difference(_lastResumeRefreshAt!) < _resumeRefreshCooldown) {
        return;
      }
      _lastResumeRefreshAt = now;
      ref.read(remoteConfigProvider.notifier).refresh();
      ref.read(remoteCatalogProvider.notifier).refresh();
      ref.invalidate(appVersionProvider);
      ref.invalidate(announcementsProvider);
      ref.invalidate(inAppNotificationsProvider);
      AppUpdateService.checkForUpdateAutomatically();
    }
  }

  void _syncPushTopics() {
    final rashi = ref.read(selectedRashiProvider);
    final isMorningOn = ref.read(morningReminderEnabledProvider);
    PushNotificationService.syncTopics(
      locale: ref.read(localeProvider).languageCode,
      isVip: ref.read(isPremiumProvider),
      rashiId: rashi.id,
      morningReminderEnabled: isMorningOn,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLocale = ref.watch(localeProvider);
    ref.listen(localeProvider, (_, next) {
      _syncPushTopics();
      // Admin panel language comes from telemetry pings. Without this, a
      // mid-session language switch (e.g. Hindi → English) leaves devices.locale
      // stale until the next cold start.
      BackendService.sendAnonymousPing(locale: next.languageCode);
      AartiReminderService.reapply(next.languageCode);
      AkhandDiyaService.reapply(next.languageCode);
      PanchangReminderService.reapply(
        lang: next.languageCode,
        city: ref.read(selectedPanchangCityProvider),
      );
    });
    ref.listen(selectedPanchangCityProvider, (_, next) {
      PanchangReminderService.reapply(
        lang: ref.read(localeProvider).languageCode,
        city: next,
      );
    });
    ref.listen(isPremiumProvider, (_, _) => _syncPushTopics());
    ref.listen(selectedRashiProvider, (_, _) => _syncPushTopics());
    ref.listen(morningReminderEnabledProvider, (_, _) => _syncPushTopics());

    final textScale = ref.watch(textScaleProvider);

    return MaterialApp(
      title: 'BhaktiDhara: Aarti & Chalisa',
      debugShowCheckedModeBanner: false,
      navigatorKey: PushNotificationService.navigatorKey,
      scaffoldMessengerKey: AppUpdateService.scaffoldMessengerKey,
      theme: MandirTheme.lightTheme,
      locale: currentLocale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'), // English
        Locale('hi'), // Hindi
        Locale('mr'), // Marathi
      ],
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // The text size chosen in Settings multiplies the phone's own size.
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(
              media.textScaler.scale(1) * textScale,
            ),
          ),
          child: ForceUpdateGate(
            child: kEnableBhaktiAi
                ? BhaktiWakeHost(
                    navigator: PushNotificationService.navigatorKey,
                    child: child!,
                  )
                : child!,
          ),
        );
      },
      home: const _StartupGate(),
    );
  }
}

/// Shows the language picker on first launch, the dashboard afterwards.
class _StartupGate extends StatefulWidget {
  const _StartupGate();

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  final Future<bool> _showLanguageSelection = () async {
    final show = await shouldShowLanguageSelection();
    if (!show) {
      await DeferredScreens.loadDashboard();
    }
    return show;
  }();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _showLanguageSelection,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(backgroundColor: MandirTheme.backgroundCream);
        }
        return snapshot.data!
            ? const LanguageSelectionScreen()
            : DeferredScreens.buildDashboard();
      },
    );
  }
}
