import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../domain/entities/panchang_city.dart';
import '../domain/logic/indian_states.dart';
import 'app_permission_service.dart';

/// Service for detecting user's current city via Device GPS or IP fallback.
class LocationService {
  LocationService({http.Client? client}) : _client = client;

  final http.Client? _client;

  static bool get _isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// In-memory cached detected city to avoid repeated battery/network hits.
  static PanchangCity? _cachedCity;
  static bool _cachedCityIsReliable = false;

  /// Clears in-memory location cache (useful in tests).
  @visibleForTesting
  static void resetCacheForTest() {
    _cachedCity = null;
    _cachedCityIsReliable = false;
  }

  /// Detects only from a real GPS fix (if permission already granted) or IP
  /// geolocation, returning `null` if detection fails so callers never confuse
  /// Panchang's default city fallback ([kDefaultCity]) with the user's real location.
  Future<PanchangCity?> detectReliableCity({
    bool requestPermission = false,
    bool forceGps = false,
  }) async {
    if (!forceGps && _cachedCity != null && _cachedCityIsReliable) {
      return _cachedCity;
    }

    try {
      final gpsCity = await _detectViaGps(requestPermission: requestPermission);
      if (gpsCity != null) {
        _cachedCity = gpsCity;
        _cachedCityIsReliable = true;
        return gpsCity;
      }
    } catch (_) {
      // Continue to IP fallback
    }

    try {
      final ipCity = await _detectViaIp();
      if (ipCity != null) {
        _cachedCity = ipCity;
        _cachedCityIsReliable = true;
        return ipCity;
      }
    } catch (_) {
      // Unknown location
    }
    return null;
  }

  /// Reliably detected two-letter Indian state code (`MH`, `GJ`, ...), or
  /// `null` when location could not be reliably determined or is outside mapped states.
  /// Never prompts for GPS permission and never falls back to [kDefaultCity].
  Future<String?> detectReliableStateCode({bool forceRefresh = false}) async {
    final city = await detectReliableCity(
      requestPermission: false,
      forceGps: forceRefresh,
    );
    if (city == null) return null;
    return normalizeIndianStateCode(city.stateOrCountry);
  }

  /// Detects the user's current location city (with [kDefaultCity] fallback for Panchang).
  ///
  /// - If [requestPermission] is false (default), it will only use GPS if already
  ///   granted by the user; otherwise it falls back to instant IP Geolocation (zero permissions).
  /// - If [forceGps] is true, it ignores any cached city and re-queries the device GPS.
  Future<PanchangCity> detectCurrentCity({
    bool requestPermission = false,
    bool forceGps = false,
  }) async {
    if (!forceGps && _cachedCity != null) {
      return _cachedCity!;
    }

    final reliable = await detectReliableCity(
      requestPermission: requestPermission,
      forceGps: forceGps,
    );
    if (reliable != null) return reliable;

    // 3. Graceful fallback (marked unreliable so state ranking treats it as unknown)
    _cachedCity = kDefaultCity;
    _cachedCityIsReliable = false;
    return kDefaultCity;
  }

  Future<PanchangCity?> _detectViaGps({bool requestPermission = false}) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return null;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      if (!requestPermission) {
        // Do NOT pop up a dialog during background auto-detection!
        return null;
      }
      permission = await AppPermissionService.requestLocationPermissionSafely();
      if (permission == LocationPermission.denied) {
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return null;
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        timeLimit: Duration(seconds: 4),
        accuracy: LocationAccuracy.low,
      ),
    );

    return findClosestCity(position.latitude, position.longitude);
  }

  Future<PanchangCity?> _detectViaIp() async {
    if (kIsWeb || (_isFlutterTest && _client == null)) {
      // Avoid network calls in web mixed-content mode or headless Flutter tests unless a mock client is provided.
      return null;
    }
    final client = _client ?? http.Client();
    try {
      final response = await client
          .get(Uri.parse('http://ip-api.com/json'))
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['status'] == 'success') {
          final lat = (data['lat'] as num).toDouble();
          final lon = (data['lon'] as num).toDouble();
          final cityName = data['city']?.toString() ?? '';
          final region = data['regionName']?.toString() ?? '';

          // Check if there is an exact or close match in our curated list
          final matched = kPopularPanchangCities.firstWhere(
            (c) =>
                c.nameEn.toLowerCase() == cityName.toLowerCase() ||
                c.id.toLowerCase() == cityName.toLowerCase(),
            orElse: () => findClosestCity(
              lat,
              lon,
              fallbackName: cityName,
              fallbackRegion: region,
            ),
          );
          return matched;
        }
      }
    } finally {
      if (_client == null) client.close();
    }
    return null;
  }

  /// Finds the geographically closest city from our curated list.
  PanchangCity findClosestCity(
    double lat,
    double lon, {
    String? fallbackName,
    String? fallbackRegion,
  }) {
    PanchangCity closest = kDefaultCity;
    double minDistance = double.infinity;

    for (final city in kPopularPanchangCities) {
      final dLat = city.latitude - lat;
      final dLon = city.longitude - lon;
      final dist = sqrt(dLat * dLat + dLon * dLon);
      if (dist < minDistance) {
        minDistance = dist;
        closest = city;
      }
    }

    // If within ~1.2 degrees (~130 km), return the matched curated city
    if (minDistance < 1.2) {
      return closest;
    }

    // Otherwise, construct a custom city with user's detected coordinates
    if (fallbackName != null && fallbackName.isNotEmpty) {
      return PanchangCity(
        id: fallbackName.toLowerCase().replaceAll(' ', '_'),
        nameMr: fallbackName,
        nameHi: fallbackName,
        nameEn: fallbackName,
        stateOrCountry: fallbackRegion ?? 'भारत',
        latitude: lat,
        longitude: lon,
      );
    }

    return closest;
  }
}
