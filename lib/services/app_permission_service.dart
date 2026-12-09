import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_open_ad_service.dart';
import 'push_notification_service.dart';

/// Coordinates application permissions cleanly:
/// - Notification and location are asked once, on the onboarding Ishta screen.
/// - Never prompts blindly for GPS location at startup (Panchang uses IP fallback
///   or explicit user-triggered GPS).
/// - Prompts for notifications at most once on startup only for returning users
///   who have not yet seen the onboarding permission prompts.
class AppPermissionService {
  static const String _keyNotificationPromptCount = 'pref_notification_permission_ask_count';
  static const String _keyContextualNotifPrompted = 'pref_contextual_notif_prompted';

  /// Set after the devotee leaves the onboarding Mandir the first time.
  /// The next Mandir exit offers the daily-reminder sheet.
  static const String firstMandirExitKey = 'mandir_first_exit_permissions_done';

  static Future<void>? _onboardingPermissionFlight;

  /// Set after the daily-reminder sheet has been offered on a later Mandir exit.
  static const String returnReminderSheetKey = 'mandir_return_reminder_shown';

  /// Maximum number of times the app will automatically prompt for notifications.
  static const int maxPromptAttempts = 2;

  /// Guard to ensure we only run the startup sequence once per app lifecycle session.
  static bool _hasRunThisSession = false;

  static const _locationPermissionChannel =
      MethodChannel('bhaktidhara/location_permission');
  static Future<LocationPermission>? _inFlightLocationPermission;

  /// Records that the contextual onboarding notification prompt was presented
  /// (so startup does not double-prompt immediately afterward).
  static Future<void> markContextualNotificationPrompted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyContextualNotifPrompted, true);
    } catch (_) {}
  }

  /// Whether the user has already seen the contextual onboarding notification prompt.
  static Future<bool> wasContextualNotificationPrompted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyContextualNotifPrompted) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Requests location permission safely, serializing concurrent callers and
  /// bypassing `geolocator_android`'s `PermissionManager` (which leaves its
  /// `resultCallback` non-null and crashes with `Reply already submitted`).
  static Future<LocationPermission> requestLocationPermissionSafely() {
    final existing = _inFlightLocationPermission;
    if (existing != null) return existing;

    final future = AppOpenAdService.instance.runSuppressingResume(
      _requestLocationPermissionInternal,
    );
    _inFlightLocationPermission = future;
    future.whenComplete(() {
      if (identical(_inFlightLocationPermission, future)) {
        _inFlightLocationPermission = null;
      }
    });
    return future;
  }

  static Future<LocationPermission> _requestLocationPermissionInternal() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final raw = await _locationPermissionChannel
            .invokeMethod<String>('requestLocationPermission');
        switch (raw) {
          case 'whileInUse':
            return LocationPermission.whileInUse;
          case 'always':
            return LocationPermission.always;
          case 'deniedForever':
            return LocationPermission.deniedForever;
          default:
            return LocationPermission.denied;
        }
      } on MissingPluginException {
        // The Android host channel is absent in widget tests. Don't fall
        // through to Geolocator, which waits on a plugin that never answers.
        return LocationPermission.denied;
      }
    }
    return Geolocator.requestPermission();
  }

  /// Runs the non-intrusive startup notification check for returning users who
  /// bypassed contextual onboarding prompts. Never prompts blindly for location.
  static Future<void> checkAndRequestStartupPermissions(WidgetRef ref) async {
    if (kIsWeb ||
        _hasRunThisSession ||
        AppOpenAdService.instance.isOnboardingPending) {
      return;
    }
    _hasRunThisSession = true;

    try {
      // Give the UI breathing room on launch so initial render is smooth
      await Future<void>.delayed(const Duration(milliseconds: 700));

      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_keyContextualNotifPrompted) ?? false) {
        return;
      }

      // ── Notifications only (no blind GPS popup) ─────────────────────────
      final notifGranted = await PushNotificationService.checkPermissionGranted();
      final notifPromptCount = prefs.getInt(_keyNotificationPromptCount) ?? 0;

      if (!notifGranted && _mayPrompt(notifPromptCount)) {
        debugPrint(
          '[AppPermissionService] Prompting notification permission '
          '(Attempt ${notifPromptCount + 1}/$maxPromptAttempts)...',
        );
        await prefs.setInt(_keyNotificationPromptCount, notifPromptCount + 1);
        await PushNotificationService.requestNotificationPermission();
      }
    } catch (e) {
      debugPrint('[AppPermissionService] Error during permission sequence: $e');
    }
  }

  /// Android itself stops showing a permission dialog after the user denies it twice,
  /// and Auto Backup restores this app's prefs on reinstall, so a stored count would
  /// block the prompt on a fresh install. The count is only enforced on iOS.
  static bool _mayPrompt(int promptCount) =>
      (!kIsWeb && Platform.isAndroid) || promptCount < maxPromptAttempts;

  /// Onboarding Ishta screen: notification prompt, then location prompt.
  /// Does not record the Mandir visit; that happens when they leave the Mandir.
  static Future<void> requestOnboardingPermissions() {
    final existing = _onboardingPermissionFlight;
    if (existing != null) return existing;
    final future = _requestOnboardingPermissions();
    _onboardingPermissionFlight = future;
    return future;
  }

  static Future<void> _requestOnboardingPermissions() async {
    if (await wasContextualNotificationPrompted()) return;
    try {
      await PushNotificationService.requestNotificationPermission();
    } catch (e) {
      debugPrint('[AppPermissionService] Notification prompt failed: $e');
    }
    try {
      await requestLocationPermissionSafely().timeout(
        const Duration(seconds: 8),
        onTimeout: () => LocationPermission.denied,
      );
    } catch (e) {
      debugPrint('[AppPermissionService] Location prompt failed: $e');
    }
    await markContextualNotificationPrompted();
  }

  /// Records that the devotee has left the onboarding Mandir once.
  static Future<void> markFirstMandirExit() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(firstMandirExitKey, true);
    } catch (_) {}
  }

  static Future<bool> wasFirstMandirExitDone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(firstMandirExitKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> wasReturnReminderSheetShown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(returnReminderSheetKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markReturnReminderSheetShown() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(returnReminderSheetKey, true);
    } catch (_) {}
  }

  /// Resets prompt counts (useful for testing or debugging).
  static Future<void> resetPromptCounts() async {
    _hasRunThisSession = false;
    _onboardingPermissionFlight = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyNotificationPromptCount);
    await prefs.remove(_keyContextualNotifPrompted);
    await prefs.remove(firstMandirExitKey);
    await prefs.remove(returnReminderSheetKey);
  }
}
