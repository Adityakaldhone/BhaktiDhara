import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/panchang_city.dart';

/// Persists the active Panchang city so background/resumed reminder
/// calculations agree with the location displayed on PanchangScreen.
class PanchangCityStorage {
  PanchangCityStorage._();

  static const _manualCityKey = 'panchang_selected_city_v1';
  static const _autoCityKey = 'panchang_auto_city_v1';

  /// Returns the user's manually chosen city, or null if auto-detect is active.
  static Future<PanchangCity?> loadManual() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return _decode(prefs.getString(_manualCityKey));
    } catch (_) {
      return null;
    }
  }

  /// Loads the effective saved city: manual choice > last reliable auto-detect > [kDefaultCity].
  static Future<PanchangCity> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final manual = _decode(prefs.getString(_manualCityKey));
      if (manual != null) return manual;
      final auto = _decode(prefs.getString(_autoCityKey));
      if (auto != null) return auto;
    } catch (_) {}
    return kDefaultCity;
  }

  /// Saves an explicitly chosen city so auto-detection will not override it.
  static Future<void> saveManual(PanchangCity city) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_manualCityKey, jsonEncode(city.toJson()));
    } catch (_) {}
  }

  /// Saves a reliably GPS/IP-detected city without overriding manual mode.
  static Future<void> saveAuto(PanchangCity city) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_autoCityKey, jsonEncode(city.toJson()));
    } catch (_) {}
  }

  /// Clears manual city lock (used when switching back to GPS detection).
  static Future<void> clearManual() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_manualCityKey);
    } catch (_) {}
  }

  static PanchangCity? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        return PanchangCity.fromJson(map);
      }
    } catch (_) {}
    return null;
  }
}
