import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_open_ad_service.dart';
import 'push_notification_service.dart';

/// Coordinates application permissions cleanly:
/// - Notification and location are asked once per install, on the Home screen
///   reached after the Ishta screen (straight away when Ishta is skipped, on
///   returning from the Mandir when an Ishta is selected).
/// - Never asked on the language or Ishta screens.
class AppPermissionService {
  /// Legacy prompt counter; only cleared by [resetPromptCounts].
  static const String _keyNotificationPromptCount = 'pref_notification_permission_ask_count';
  static const String _keyContextualNotifPrompted = 'pref_contextual_notif_prompted';

  /// Install time the prompted flag above belongs to. Android Auto Backup
  /// restores SharedPreferences on reinstall, so a bare flag would skip the
  /// permission popups on a fresh install where nothing has been granted.
  static const String _keyContextualNotifPromptedInstall =
      'pref_contextual_notif_prompted_install_ms';

  /// Set after the devotee leaves the onboarding Mandir the first time.
  /// The next Mandir exit offers the daily-reminder sheet.
  static const String firstMandirExitKey = 'mandir_first_exit_permissions_done';

  static Future<void>? _onboardingPermissionFlight;

  /// Set after the daily-reminder sheet has been offered on a later Mandir exit.
  static const String returnReminderSheetKey = 'mandir_return_reminder_shown';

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
      final installMs = await _currentInstallMs();
      if (installMs != null) {
        await prefs.setInt(_keyContextualNotifPromptedInstall, installMs);
      }
    } catch (_) {}
  }

  /// Whether the user has already seen the contextual onboarding notification prompt.
  /// Only counts prompts made on this install: a flag restored from a backup
  /// of an earlier install is ignored.
  static Future<bool> wasContextualNotificationPrompted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(_keyContextualNotifPrompted) ?? false)) return false;
      final installMs = await _currentInstallMs();
      if (installMs == null) return true;
      return prefs.getInt(_keyContextualNotifPromptedInstall) == installMs;
    } catch (_) {
      return false;
    }
  }

  static Future<int?> _currentInstallMs() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.installTime?.millisecondsSinceEpoch;
    } catch (_) {
      return null;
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

  /// Home screen: asks for notification, then location, the first time Home
  /// opens on this install (after the Ishta screen is completed or skipped).
  /// Does nothing once they have been asked on this install.
  static Future<void> checkAndRequestStartupPermissions() async {
    if (kIsWeb ||
        _hasRunThisSession ||
        AppOpenAdService.instance.isOnboardingPending) {
      return;
    }
    _hasRunThisSession = true;

    try {
      // Give the UI breathing room on launch so initial render is smooth
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await requestOnboardingPermissions();
    } catch (e) {
      debugPrint('[AppPermissionService] Error during permission sequence: $e');
    }
  }

  /// Notification prompt, then location prompt, once per install.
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
    await prefs.remove(_keyContextualNotifPromptedInstall);
    await prefs.remove(firstMandirExitKey);
    await prefs.remove(returnReminderSheetKey);
  }
}
