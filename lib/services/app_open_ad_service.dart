import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analytics/analytics_service.dart';
import 'ad_units.dart';
import 'admob_service.dart';

/// Manages the App Open ad (`AdUnits.appOpen`):
/// - Session 1 (first install onboarding): never shown.
/// - Session 2 onward (cold start or genuine return from background after onboarding):
///   shown at most once every 12 hours.
class AppOpenAdService {
  AppOpenAdService._();
  static final AppOpenAdService instance = AppOpenAdService._();

  static const _lastShownKey = 'app_open_ad_last_shown_ms';
  static const Duration cooldown = Duration(hours: 12);
  static const _maxCacheDuration = Duration(hours: 4);
  static const _loadWait = Duration(seconds: 5);
  static const _internalFlowGrace = Duration(milliseconds: 1500);

  AppOpenAd? _ad;
  DateTime? _loadedAt;
  bool _isLoading = false;
  bool _isShowing = false;
  bool _onboardingPending = false;
  bool _checkingExistingShow = false;
  bool _pausedExternally = false;
  int _internalFlowDepth = 0;
  DateTime? _internalFlowEndedAt;
  Completer<void>? _loadCompleter;
  DateTime Function() _now = DateTime.now;

  /// Notifies listeners (e.g. banners) when a full-screen App Open ad is visible.
  final ValueNotifier<bool> isShowingNotifier = ValueNotifier<bool>(false);

  bool get isShowing => _isShowing;
  bool get isOnboardingPending => _onboardingPending;

  void _setShowing(bool showing) {
    _isShowing = showing;
    if (isShowingNotifier.value != showing) {
      isShowingNotifier.value = showing;
    }
  }

  void setOnboardingPending(bool pending) {
    _onboardingPending = pending;
    if (pending) {
      _pausedExternally = false;
    }
  }

  /// Marks an in-app OS overlay/flow (permission dialog, share sheet, picker)
  /// so returning from it does not count as reopening the app.
  Future<T> runSuppressingResume<T>(Future<T> Function() action) async {
    _internalFlowDepth += 1;
    _pausedExternally = false;
    try {
      return await action();
    } finally {
      _internalFlowDepth = (_internalFlowDepth - 1).clamp(0, 1 << 20);
      if (_internalFlowDepth == 0) {
        _internalFlowEndedAt = _now();
      }
    }
  }

  bool get _isInternalFlowSuppressed {
    if (_internalFlowDepth > 0) return true;
    final endedAt = _internalFlowEndedAt;
    if (endedAt == null) return false;
    return _now().difference(endedAt) < _internalFlowGrace;
  }

  /// Records that the user genuinely backgrounded the app (not just an in-app
  /// permission dialog) so returning can trigger a Session-2+ App Open ad.
  void onAppPaused() {
    if (_onboardingPending || _isInternalFlowSuppressed) {
      _pausedExternally = false;
      return;
    }
    _pausedExternally = true;
  }

  /// Attempts to show an App Open ad when returning from a genuine background
  /// pause after Session-1 onboarding has completed.
  Future<bool> onAppResumed({required bool adsEnabled}) async {
    final shouldCheck =
        _pausedExternally && !_onboardingPending && !_isInternalFlowSuppressed;
    _pausedExternally = false;
    if (!shouldCheck) return false;
    return showForExistingUserIfEligible(adsEnabled: adsEnabled);
  }

  /// Whether an App Open ad is currently cached and ready to show immediately.
  bool canShowNow({required bool adsEnabled}) {
    return !kIsWeb && adsEnabled && !_isShowing && _isAdAvailable;
  }

  bool get _isAdAvailable {
    final ad = _ad;
    final loadedAt = _loadedAt;
    if (ad == null || loadedAt == null) return false;
    if (_now().difference(loadedAt) >= _maxCacheDuration) {
      ad.dispose();
      _ad = null;
      _loadedAt = null;
      return false;
    }
    return true;
  }

  /// Preloads an App Open ad if ads are enabled and none is currently cached.
  Future<void> preload({required bool adsEnabled}) async {
    if (kIsWeb || !adsEnabled || _isLoading || _isShowing || _isAdAvailable) {
      return;
    }
    _isLoading = true;
    _loadCompleter = Completer<void>();

    try {
      await AdMobService.instance.ensureInitialized();
      if (!adsEnabled || _isShowing || _isAdAvailable) {
        _isLoading = false;
        _completeLoad();
        return;
      }
      await AppOpenAd.load(
        adUnitId: AdUnits.appOpen,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            ad.onPaidEvent = AnalyticsService.onPaidEvent('app_open');
            _ad = ad;
            _loadedAt = _now();
            _isLoading = false;
            _completeLoad();
          },
          onAdFailedToLoad: (error) {
            debugPrint('AppOpenAd failed to load: ${error.message}');
            _ad = null;
            _loadedAt = null;
            _isLoading = false;
            _completeLoad();
          },
        ),
      );
    } catch (e) {
      debugPrint('AppOpenAd.load threw: $e');
      _isLoading = false;
      _completeLoad();
    }
  }

  void _completeLoad() {
    final c = _loadCompleter;
    if (c != null && !c.isCompleted) c.complete();
    _loadCompleter = null;
  }

  Future<bool> _hasShownWithinCooldown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastMs = prefs.getInt(_lastShownKey);
      if (lastMs == null) return false;
      final lastShown = DateTime.fromMillisecondsSinceEpoch(lastMs);
      return _now().difference(lastShown) < cooldown;
    } catch (_) {
      return false;
    }
  }

  Future<void> _markShownNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_lastShownKey, _now().millisecondsSinceEpoch);
    } catch (_) {
      // Best effort; ignore storage failures.
    }
  }

  /// Shows the App Open ad for a Session-2+ user if 12 hours have passed since
  /// the last App Open ad impression. Returns whether an ad presentation started.
  Future<bool> showForExistingUserIfEligible({
    required bool adsEnabled,
    bool waitForLoad = false,
  }) async {
    if (kIsWeb ||
        !adsEnabled ||
        _isShowing ||
        _onboardingPending ||
        _checkingExistingShow ||
        _isInternalFlowSuppressed) {
      return false;
    }
    _checkingExistingShow = true;
    try {
      if (await _hasShownWithinCooldown()) return false;

      if (!_isAdAvailable) {
        final loadFuture = preload(adsEnabled: adsEnabled);
        if (waitForLoad) {
          final pending = _loadCompleter?.future ?? loadFuture;
          try {
            await pending.timeout(_loadWait);
          } on TimeoutException {
            return false;
          }
        }
      }

      if (!_isAdAvailable || _isShowing || _onboardingPending) return false;
      if (await _hasShownWithinCooldown()) return false;

      await _present(adsEnabled: adsEnabled);
      return true;
    } finally {
      _checkingExistingShow = false;
    }
  }

  @visibleForTesting
  Future<bool> hasShownWithinCooldownForTest() => _hasShownWithinCooldown();

  @visibleForTesting
  Future<void> markShownAtForTest(DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastShownKey, at.millisecondsSinceEpoch);
  }

  @visibleForTesting
  void resetForTest({DateTime Function()? now}) {
    _ad?.dispose();
    _ad = null;
    _loadedAt = null;
    _isLoading = false;
    _isShowing = false;
    isShowingNotifier.value = false;
    _onboardingPending = false;
    _checkingExistingShow = false;
    _pausedExternally = false;
    _internalFlowDepth = 0;
    _internalFlowEndedAt = null;
    _loadCompleter = null;
    _now = now ?? DateTime.now;
  }

  Future<void> _present({required bool adsEnabled}) async {
    final ad = _ad;
    if (ad == null) return;

    _ad = null;
    _loadedAt = null;
    _setShowing(true);
    await _markShownNow();

    final dismissed = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (shown) {
        _setShowing(false);
        shown.dispose();
        preload(adsEnabled: adsEnabled);
        if (!dismissed.isCompleted) dismissed.complete();
      },
      onAdFailedToShowFullScreenContent: (shown, error) {
        debugPrint('AppOpenAd failed to show: ${error.message}');
        _setShowing(false);
        shown.dispose();
        preload(adsEnabled: adsEnabled);
        if (!dismissed.isCompleted) dismissed.complete();
      },
    );

    try {
      await ad.show();
    } catch (e) {
      debugPrint('AppOpenAd show threw: $e');
      _setShowing(false);
      ad.dispose();
      preload(adsEnabled: adsEnabled);
      if (!dismissed.isCompleted) dismissed.complete();
      return;
    }

    try {
      await dismissed.future.timeout(const Duration(minutes: 2));
    } on TimeoutException {
      _setShowing(false);
    }
  }
}
