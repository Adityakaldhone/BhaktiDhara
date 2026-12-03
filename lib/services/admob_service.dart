import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Coordinates a single [MobileAds.instance.initialize] call across the app so
/// banners on pushed screens never race ahead of SDK initialization.
class AdMobService {
  AdMobService._();
  static final AdMobService instance = AdMobService._();

  static final bool _isFlutterTest = () {
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }();

  Future<void>? _initFuture;
  bool _initialized = false;

  bool get isInitialized => _initialized;

  /// Ensures the Google Mobile Ads SDK is initialized exactly once.
  /// Safe no-op on web and in `flutter test` environments.
  Future<void> ensureInitialized() {
    if (kIsWeb || _isFlutterTest) return Future.value();
    if (_initialized) return Future.value();
    final existing = _initFuture;
    if (existing != null) return existing;

    final future = _initializeInternal();
    _initFuture = future;
    return future;
  }

  Future<void> _initializeInternal() async {
    try {
      await MobileAds.instance.initialize().timeout(const Duration(seconds: 15));
      _initialized = true;
    } catch (e) {
      debugPrint('MobileAds.initialize failed: $e');
      _initFuture = null;
    }
  }
}
