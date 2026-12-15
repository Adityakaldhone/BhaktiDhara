import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';
import 'package:android_id/android_id.dart';
import 'package:crypto/crypto.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analytics/analytics_service.dart';
import '../core/background_work.dart';
import '../domain/entities/app_remote_config.dart';
import '../domain/entities/horoscope.dart';
import '../domain/entities/panchang.dart';
import '../domain/entities/aarti_item.dart';
import '../domain/entities/remote_devotional_catalog.dart';
import '../domain/rights/content_rights_policy.dart';

/// Failed copyright report submission. [statusCode] 0 means no backend,
/// 429 means too many reports from this connection.
class CopyrightReportException implements Exception {
  final int statusCode;
  final String detail;
  const CopyrightReportException(this.statusCode, [this.detail = '']);

  @override
  String toString() => 'CopyrightReportException($statusCode, $detail)';
}

/// Client service that connects the Flutter app to your Hetzner Python FastAPI backend.
/// Automatically handles anonymous device telemetry, daily caching, and seamless offline fallbacks.
class BackendService {
  /// Configure this via `--dart-define=BACKEND_URL=https://api.yourdomain.com`
  /// or set it directly in code.
  static String backendUrl = const String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: 'https://bhaktidharaapp.in',
  );

  static Future<String>? _appVersionFuture;
  static Future<String>? _appDisplayVersionFuture;

  /// Installed version name with build number (e.g. "1.0.7+7"), read from platform.
  static Future<String> getAppVersion() => _appVersionFuture ??= () async {
    try {
      final info = await PackageInfo.fromPlatform();
      final build = info.buildNumber.trim();
      return build.isNotEmpty ? '${info.version}+$build' : info.version;
    } catch (_) {
      return '0.0.0';
    }
  }();

  /// Clean display version (e.g. "1.0.7") for UI display.
  static Future<String> getAppDisplayVersion() =>
      _appDisplayVersionFuture ??= () async {
        try {
          return (await PackageInfo.fromPlatform()).version;
        } catch (_) {
          return '1.0.0';
        }
      }();

  static Future<({String model, String osVersion})>? _deviceDetailsFuture;

  /// Phone model (e.g. "Samsung SM-A525F") and OS version (e.g. "Android 14 (SDK 34)").
  static Future<({String model, String osVersion})>
  getDeviceDetails() => _deviceDetailsFuture ??= () async {
    try {
      if (kIsWeb) return (model: '', osVersion: '');
      final plugin = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await plugin.androidInfo;
        final brand = a.manufacturer.isEmpty
            ? ''
            : '${a.manufacturer[0].toUpperCase()}${a.manufacturer.substring(1)}';
        final model = a.model.toLowerCase().startsWith(brand.toLowerCase())
            ? a.model
            : '$brand ${a.model}'.trim();
        return (
          model: model,
          osVersion: 'Android ${a.version.release} (SDK ${a.version.sdkInt})',
        );
      }
      if (Platform.isIOS) {
        final i = await plugin.iosInfo;
        return (model: i.utsname.machine, osVersion: 'iOS ${i.systemVersion}');
      }
    } catch (_) {}
    return (model: '', osVersion: '');
  }();

  static const _anonIdKey = 'anon_device_id';
  static const _premiumKey = 'is_bhaktidhara_premium_member';
  static const _adminGrantedVipKey = 'vip_granted_by_admin';

  static const _keychain = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static Future<String>? _deviceIdFuture;

  /// Persistent anonymous 128-bit device ID (32 hex chars).
  /// Collects ZERO personal information (no phone, no email, no name, no Google account).
  ///
  /// Android: SHA-256 of the system Android ID, so it survives reinstalls and
  /// "Clear data". iOS: random ID mirrored to the Keychain, which outlives an
  /// uninstall. Older Android installs that still hold a random ID are moved
  /// to the Android ID once the backend confirms their records were re-keyed.
  static Future<String> getAnonymousDeviceId() =>
      _deviceIdFuture ??= _resolveDeviceId();

  static Future<String> _resolveDeviceId() async {
    try {
      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
      } catch (_) {}
      final saved = prefs?.getString(_anonIdKey);
      final hasSaved = saved != null && saved.isNotEmpty;

      Future<void> persist(String id) async {
        try {
          await prefs?.setString(_anonIdKey, id);
        } catch (_) {}
      }

      if (!kIsWeb && Platform.isAndroid) {
        final androidDeviceId = await _hashedAndroidId();
        if (androidDeviceId != null) {
          if (hasSaved && saved != androidDeviceId) {
            if (!await _migrateDeviceIdOnServer(saved, androidDeviceId)) {
              return saved;
            }
          }
          if (saved != androidDeviceId) await persist(androidDeviceId);
          return androidDeviceId;
        }
      }

      if (!kIsWeb && Platform.isIOS) {
        var deviceId = hasSaved ? saved : null;
        try {
          final keychainId = await _keychain.read(key: _anonIdKey);
          deviceId ??= (keychainId != null && keychainId.isNotEmpty)
              ? keychainId
              : null;
          deviceId ??= _randomDeviceId();
          if (keychainId != deviceId) {
            await _keychain.write(key: _anonIdKey, value: deviceId);
          }
        } catch (_) {
          deviceId ??= _randomDeviceId();
        }
        if (!hasSaved) await persist(deviceId);
        return deviceId;
      }

      if (hasSaved) return saved;
      final deviceId = _randomDeviceId();
      await persist(deviceId);
      return deviceId;
    } catch (_) {
      return _randomDeviceId();
    }
  }

  static Future<String?> _hashedAndroidId() async {
    try {
      final androidId = await const AndroidId().getId();
      if (androidId == null || androidId.isEmpty) return null;
      // Hashed so the raw system identifier never leaves the device.
      final digest = sha256.convert(utf8.encode('bhaktidhara:$androidId'));
      return digest.toString().substring(0, 32);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _migrateDeviceIdOnServer(
    String oldId,
    String newId,
  ) async {
    if (backendUrl.trim().isEmpty) return false;
    try {
      final response = await http
          .post(
            Uri.parse('$backendUrl/api/v1/device/migrate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'oldDeviceId': oldId, 'newDeviceId': newId}),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static String _randomDeviceId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (i) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // UUID v4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static const _devoteeNameKey = 'devotee_user_name';
  static const _cachedCityKey = 'devotee_city';

  /// Saves or retrieves the devotee's optional chosen name.
  static Future<void> saveDevoteeName(String name) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_devoteeNameKey, name.trim());
    } catch (_) {}
  }

  static Future<String?> getDevoteeName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_devoteeNameKey);
    } catch (_) {
      return null;
    }
  }

  /// Saves the user's detected or chosen city for telemetry and offline panchang.
  static Future<void> saveUserCity(String cityName) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachedCityKey, cityName.trim());
    } catch (_) {}
  }

  static String get _platformName {
    if (kIsWeb) return 'web';
    try {
      if (Platform.isIOS) return 'ios';
    } catch (_) {}
    return 'android';
  }

  /// Sends a lightweight heartbeat to track downloads, DAU, and city analytics.
  /// When [isVip] is omitted, the locally stored premium status is reported.
  static Future<void> sendAnonymousPing({
    required String locale,
    bool? isVip,
    String? userName,
    String? city,
  }) async {
    if (backendUrl.trim().isEmpty) return;

    try {
      final deviceId = await getAnonymousDeviceId();
      final prefs = await SharedPreferences.getInstance();

      final effectiveName = (userName ?? prefs.getString(_devoteeNameKey) ?? '')
          .trim();
      final effectiveCity = (city ?? prefs.getString(_cachedCityKey) ?? '')
          .trim();

      if (city != null && city.isNotEmpty) {
        await prefs.setString(_cachedCityKey, city.trim());
      }

      final adminGranted = prefs.getBool(_adminGrantedVipKey) ?? false;
      final storedPremium = prefs.getBool(_premiumKey) ?? false;
      // Only report paid VIP; admin-granted VIP is tracked separately on the server.
      final effectiveVip = isVip ?? (storedPremium && !adminGranted);
      final device = await getDeviceDetails();

      final url = Uri.parse('${backendUrl.trim()}/api/v1/telemetry/ping');
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'deviceId': deviceId,
              'platform': _platformName,
              'appVersion': await getAppVersion(),
              'locale': locale,
              'isVip': effectiveVip,
              if (device.model.isNotEmpty) 'deviceModel': device.model,
              if (device.osVersion.isNotEmpty) 'osVersion': device.osVersion,
              if (effectiveName.isNotEmpty) 'userName': effectiveName,
              if (effectiveCity.isNotEmpty) 'city': effectiveCity,
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          await _applyAdminVipGrant(prefs, decoded['vipGranted'] == true);
        }
      }
    } catch (_) {
      // Non-blocking fire-and-forget
    }
  }

  /// Applies complimentary VIP granted from the admin dashboard.
  /// Revoking only removes premium that the admin granted, never a paid unlock.
  static Future<void> _applyAdminVipGrant(
    SharedPreferences prefs,
    bool granted,
  ) async {
    final wasGranted = prefs.getBool(_adminGrantedVipKey) ?? false;
    final hasPremium = prefs.getBool(_premiumKey) ?? false;
    if (granted && !hasPremium) {
      await prefs.setBool(_premiumKey, true);
      await prefs.setBool(_adminGrantedVipKey, true);
    } else if (!granted && wasGranted) {
      await prefs.setBool(_premiumKey, false);
      await prefs.setBool(_adminGrantedVipKey, false);
    }
  }

  /// Registers this device's FCM token so the admin dashboard can target it.
  static Future<void> registerPushToken(
    String token, {
    required bool enabled,
  }) async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return;
    try {
      final deviceId = await getAnonymousDeviceId();
      await http
          .post(
            Uri.parse('${backendUrl.trim()}/api/v1/telemetry/push-token'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'deviceId': deviceId,
              'token': token,
              'enabled': enabled,
              'platform': _platformName,
            }),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static final bool _isFlutterTest = () {
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }();

  static const _syncedAppInstanceKey = 'synced_app_instance_id';

  /// Sends this install's GA4 `app_instance_id` to the backend so the Play RTDN
  /// webhook can report renewals / trial conversions via Measurement Protocol.
  /// Skips the request when the same ID was already synced, unless [force].
  static Future<void> syncAppInstanceId({
    required String trigger,
    bool force = false,
  }) async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return;
    try {
      final appInstanceId = await AnalyticsService.appInstanceId();
      if (appInstanceId == null || appInstanceId.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      if (!force && prefs.getString(_syncedAppInstanceKey) == appInstanceId)
        return;

      final response = await http
          .post(
            Uri.parse('${backendUrl.trim()}/api/v1/analytics/app-instance'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'deviceId': await getAnonymousDeviceId(),
              'appInstanceId': appInstanceId,
              'platform': _platformName,
              'trigger': trigger,
            }),
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        await prefs.setString(_syncedAppInstanceKey, appInstanceId);
      }
    } catch (_) {}
  }

  static final List<Map<String, dynamic>> _pendingEvents = [];
  static Timer? _flushTimer;

  /// Submits a problem / suggestion / deity-add request from the More tab.
  /// Max 1000 characters (matches `/api/v1/feedback`).
  static Future<void> submitFeedback({
    required String message,
    required String lang,
  }) async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return;
    final text = message.trim();
    if (text.isEmpty) return;
    if (text.length > 1000) {
      throw Exception('feedback too long');
    }
    final deviceId = await getAnonymousDeviceId();
    final version = await getAppDisplayVersion();
    final response = await http
        .post(
          Uri.parse('${backendUrl.trim()}/api/v1/feedback'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'deviceId': deviceId,
            'message': text,
            'lang': lang,
            'appVersion': version,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('feedback failed: ${response.statusCode}');
    }
  }

  /// True when no request should leave the device (no backend or under test).
  static bool get networkCallsDisabled =>
      backendUrl.trim().isEmpty || _isFlutterTest;

  /// Sends a "Report a copyright concern" form. Returns the case number.
  /// The report only opens a private case; it never removes content.
  static Future<String> submitCopyrightReport(
    Map<String, dynamic> report, {
    http.Client? client,
  }) async {
    if (backendUrl.trim().isEmpty) throw const CopyrightReportException(0);
    final version = await getAppDisplayVersion();
    final c = client ?? http.Client();
    try {
      final response = await c
          .post(
            Uri.parse('${backendUrl.trim()}/api/v1/rights/reports'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({...report, 'surface': 'app', 'appVersion': version}),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 201 || response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final number = decoded is Map ? '${decoded['caseNumber'] ?? ''}' : '';
        if (number.isNotEmpty) return number;
      }
      String detail = '';
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map && decoded['detail'] is String) {
          detail = decoded['detail'] as String;
        }
      } catch (_) {}
      throw CopyrightReportException(response.statusCode, detail);
    } finally {
      if (client == null) c.close();
    }
  }

  /// Removes text the rights [policy] withholds (or does not clear for
  /// offline use) from the cached remote catalog on disk.
  static Future<void> scrubCachedRemoteCatalog(
    ContentRightsPolicy policy,
  ) async {
    if (policy.isNeutral) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_remoteCatalogKey);
      if (raw == null || raw.isEmpty) return;
      // Parsing and hashing every cached aarti stalls the UI thread at
      // launch, so the pure part runs on a background isolate.
      final scrubbed = await offUiThread(scrubCatalogJson, (raw, policy));
      if (scrubbed == null) return;
      await prefs.setString(_remoteCatalogKey, scrubbed);
      // Forces a full refetch instead of a 304 against the scrubbed copy.
      await prefs.remove(_remoteCatalogEtagKey);
    } catch (_) {}
  }

  /// Submits a deity request (optional image + YouTube) to the backend and
  /// records a `deity_requested` telemetry event for the admin panel.
  static Future<void> submitDeityRequest({
    required String deityName,
    required String lang,
    String source = '',
    String youtubeUrl = '',
    String? imagePath,
    Uint8List? imageBytes,
    String? imageFilename,
  }) async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return;
    final deviceId = await getAnonymousDeviceId();
    final name = deityName.trim();
    if (name.isEmpty) return;

    final uri = Uri.parse('${backendUrl.trim()}/api/v1/deity-request');
    final request = http.MultipartRequest('POST', uri)
      ..fields['deviceId'] = deviceId
      ..fields['deityName'] = name
      ..fields['lang'] = lang
      ..fields['source'] = source
      ..fields['youtubeUrl'] = youtubeUrl.trim();

    if (imageBytes != null && imageBytes.isNotEmpty) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: (imageFilename != null && imageFilename.trim().isNotEmpty)
              ? imageFilename.trim()
              : 'deity.jpg',
        ),
      );
    } else if (!kIsWeb && imagePath != null && imagePath.isNotEmpty) {
      request.files.add(await http.MultipartFile.fromPath('image', imagePath));
    }

    final streamed = await request.send().timeout(const Duration(seconds: 25));
    await streamed.stream.drain<void>();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception('deity-request failed: ${streamed.statusCode}');
    }
  }

  /// Records an anonymous feature-usage event (e.g. `aarti_open`) for the admin dashboard.
  /// Events are batched and sent a few seconds later; failures are silently dropped.
  static void trackEvent(
    String name, {
    String? item,
    Map<String, dynamic>? props,
  }) {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return;
    _pendingEvents.add({
      'name': name,
      'props': {...?props, if (item != null && item.isNotEmpty) 'item': item},
      'ts': DateTime.now().toUtc().toIso8601String(),
    });
    if (_pendingEvents.length >= 20) {
      _flushEvents();
    } else {
      _flushTimer ??= Timer(const Duration(seconds: 5), _flushEvents);
    }
  }

  static Future<void> _flushEvents() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_pendingEvents.isEmpty) return;
    final batch = List<Map<String, dynamic>>.from(_pendingEvents);
    _pendingEvents.clear();
    try {
      final deviceId = await getAnonymousDeviceId();
      await http
          .post(
            Uri.parse('${backendUrl.trim()}/api/v1/telemetry/event'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'deviceId': deviceId, 'events': batch}),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Analytics must never affect the devotee's experience.
    }
  }

  /// Optional test hook for asserting search telemetry payloads without network calls.
  @visibleForTesting
  static void Function(Map<String, dynamic> payload)? debugSearchTelemetryObserver;

  /// Sends a Home-tab search query immediately to `/api/v1/telemetry/search`
  /// so the admin dashboard tracks what devotees search for (including missing items).
  static void trackHomeSearch(
    String query, {
    required int resultsCount,
    int granthCount = 0,
    required String locale,
    String source = 'typed',
    String region = '',
  }) {
    final cleanQuery = query.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanQuery.isEmpty) return;

    final payload = <String, dynamic>{
      'query': cleanQuery.length > 200 ? cleanQuery.substring(0, 200) : cleanQuery,
      'resultsCount': resultsCount < 0 ? 0 : resultsCount,
      'granthCount': granthCount < 0 ? 0 : granthCount,
      'locale': locale.trim().isEmpty ? 'en' : locale.trim(),
      'source': source.trim().isEmpty ? 'typed' : source.trim(),
      'region': region.trim(),
    };
    debugSearchTelemetryObserver?.call(payload);

    if (backendUrl.trim().isEmpty || _isFlutterTest) return;
    unawaited(_postHomeSearch(payload));
  }

  static Future<void> _postHomeSearch(Map<String, dynamic> payload) async {
    try {
      final deviceId = await getAnonymousDeviceId();
      await http
          .post(
            Uri.parse('${backendUrl.trim()}/api/v1/telemetry/search'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'deviceId': deviceId, ...payload}),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Search telemetry must never affect search responsiveness or UX.
    }
  }

  static const _remoteConfigKey = 'remote_app_config_v2';

  /// Last config loaded from cache or server. Read by code without a
  /// Riverpod ref (push-tap routing, backend calls during maintenance).
  static AppRemoteConfig remoteConfig = const AppRemoteConfig();

  /// Config saved from the last successful fetch, or defaults (everything on).
  static Future<AppRemoteConfig> loadCachedRemoteConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_remoteConfigKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          remoteConfig = AppRemoteConfig.fromJson(decoded);
        }
      }
    } catch (_) {}
    return remoteConfig;
  }

  /// Fetches `/api/v1/config`; on failure returns the cached config.
  static Future<AppRemoteConfig> fetchRemoteConfig() async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return remoteConfig;
    try {
      final response = await http
          .get(Uri.parse('${backendUrl.trim()}/api/v1/config'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          remoteConfig = AppRemoteConfig.fromJson(decoded);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            _remoteConfigKey,
            jsonEncode(remoteConfig.toJson()),
          );
        }
      }
    } catch (_) {
      // Keep the cached config; features stay on by default.
    }
    return remoteConfig;
  }

  static const _remoteCatalogKey = 'remote_devotional_catalog_v1';
  static const _remoteCatalogEtagKey = 'remote_devotional_catalog_etag_v1';

  /// Last remote aarti/deity catalog (cache or empty).
  static RemoteDevotionalCatalog remoteCatalog = RemoteDevotionalCatalog.empty;

  static Future<RemoteDevotionalCatalog>? _catalogLoadInFlight;
  static Future<RemoteDevotionalCatalog>? _catalogFetchInFlight;

  static bool _hasCatalogContent(RemoteDevotionalCatalog catalog) =>
      catalog.version.isNotEmpty ||
      catalog.aartis.isNotEmpty ||
      catalog.deities.isNotEmpty ||
      catalog.aartiSort.isNotEmpty ||
      catalog.deitySort.isNotEmpty;

  /// Loads the last successful catalog fetch from disk, retaining any already
  /// valid in-memory snapshot on read/decode failure.
  static Future<RemoteDevotionalCatalog> loadCachedRemoteCatalog() {
    return _catalogLoadInFlight ??= () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_remoteCatalogKey);
        if (raw != null && raw.isNotEmpty) {
          // A large catalog takes tens of ms to parse on a fast phone and far
          // longer on old ones, so it is parsed off the UI thread.
          final Object? decoded = await offUiThread<String, Object?>(jsonDecode, raw);
          if (decoded is Map) {
            remoteCatalog = RemoteDevotionalCatalog.fromJson(
              Map<String, dynamic>.from(decoded),
              mediaBaseUrl: backendUrl,
            );
          }
        }
      } catch (_) {
        // Retain last valid in-memory remoteCatalog on malformed cache or error.
      } finally {
        _catalogLoadInFlight = null;
      }
      return remoteCatalog;
    }();
  }

  /// Fetches `/api/v1/catalog`; uses ETag when possible; coalesces overlapping
  /// refreshes and retains the last valid snapshot/cache on errors or bad payloads.
  static Future<RemoteDevotionalCatalog> fetchRemoteCatalog() {
    if (_catalogFetchInFlight != null) return _catalogFetchInFlight!;
    final future = _fetchRemoteCatalogInternal();
    _catalogFetchInFlight = future;
    return future.whenComplete(() {
      if (identical(_catalogFetchInFlight, future)) {
        _catalogFetchInFlight = null;
      }
    });
  }

  static Future<RemoteDevotionalCatalog> _fetchRemoteCatalogInternal() async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) {
      return _hasCatalogContent(remoteCatalog)
          ? remoteCatalog
          : loadCachedRemoteCatalog();
    }
    final client = http.Client();
    try {
      return await fetchRemoteCatalogWithClient(client);
    } finally {
      client.close();
    }
  }

  /// Executes a catalog fetch against [client], updating disk cache only on valid
  /// JSON object responses and preserving the last valid snapshot otherwise.
  @visibleForTesting
  static Future<RemoteDevotionalCatalog> fetchRemoteCatalogWithClient(
    http.Client client, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    // Ensure any cached disk snapshot is hydrated first so ETag / fallback works.
    if (!_hasCatalogContent(remoteCatalog)) {
      await loadCachedRemoteCatalog();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final etag = prefs.getString(_remoteCatalogEtagKey) ?? '';
      final headers = <String, String>{};
      if (etag.isNotEmpty) headers['If-None-Match'] = etag;

      final response = await client
          .get(
            Uri.parse('${backendUrl.trim()}/api/v1/catalog'),
            headers: headers,
          )
          .timeout(timeout);

      if (response.statusCode == 304) {
        return _hasCatalogContent(remoteCatalog)
            ? remoteCatalog
            : await loadCachedRemoteCatalog();
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map) {
          final catalog = RemoteDevotionalCatalog.fromJson(
            Map<String, dynamic>.from(decoded),
            mediaBaseUrl: backendUrl,
          );
          remoteCatalog = catalog;
          await prefs.setString(
            _remoteCatalogKey,
            jsonEncode(catalog.toJson()),
          );
          final newEtag = response.headers['etag'] ?? response.headers['ETag'];
          if (newEtag != null && newEtag.isNotEmpty) {
            await prefs.setString(_remoteCatalogEtagKey, newEtag);
          } else if (catalog.version.isNotEmpty) {
            await prefs.setString(
              _remoteCatalogEtagKey,
              '"${catalog.version}"',
            );
          }
          return catalog;
        }
      }
    } catch (_) {
      // Keep the last valid snapshot & cache; bundled local aartis still work offline.
    }
    return _hasCatalogContent(remoteCatalog)
        ? remoteCatalog
        : loadCachedRemoteCatalog();
  }

  /// Live announcements for [locale]; empty when offline.
  static Future<List<AppAnnouncement>> fetchAnnouncements(String locale) async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return const [];
    try {
      final uri = Uri.parse(
        '${backendUrl.trim()}/api/v1/announcements',
      ).replace(queryParameters: {'locale': locale});
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final list = decoded is Map ? decoded['announcements'] : null;
        if (list is List) {
          return list
              .map(AppAnnouncement.fromJson)
              .whereType<AppAnnouncement>()
              .toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  /// Per-device in-app inbox (visible even when push permission is denied).
  static Future<List<InAppNotification>> fetchInAppNotifications() async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return const [];
    try {
      final deviceId = await getAnonymousDeviceId();
      final uri = Uri.parse(
        '${backendUrl.trim()}/api/v1/notifications',
      ).replace(queryParameters: {'deviceId': deviceId});
      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final list = decoded is Map ? decoded['notifications'] : null;
        if (list is List) {
          return list
              .map(InAppNotification.fromJson)
              .whereType<InAppNotification>()
              .toList();
        }
      }
    } catch (_) {}
    return const [];
  }

  static Future<void> openInAppNotification(int id) async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return;
    try {
      final deviceId = await getAnonymousDeviceId();
      await http
          .post(
            Uri.parse('${backendUrl.trim()}/api/v1/notifications/$id/open'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'deviceId': deviceId}),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static Future<void> dismissInAppNotification(int id) async {
    if (backendUrl.trim().isEmpty || _isFlutterTest) return;
    try {
      final deviceId = await getAnonymousDeviceId();
      await http
          .post(
            Uri.parse('${backendUrl.trim()}/api/v1/notifications/$id/dismiss'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'deviceId': deviceId}),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  /// Fetches raw horoscope JSON payload from the backend.
  static Future<Map<String, dynamic>?> fetchHoroscopeJson({
    required String rashiId,
    required String period,
    required String langCode,
    String? cityName,
    double? latitude,
    double? longitude,
    bool forceRefresh = false,
  }) async {
    if (backendUrl.trim().isEmpty ||
        remoteConfig.maintenanceMode ||
        _isFlutterTest)
      return null;

    try {
      final queryParams = <String, String>{
        'rashi': rashiId,
        'period': period,
        'lang': langCode,
        if (forceRefresh) 'force_refresh': 'true',
        if (cityName != null && cityName.isNotEmpty) 'city': cityName,
        if (latitude != null) 'lat': latitude.toString(),
        if (longitude != null) 'lon': longitude.toString(),
      };

      final uri = Uri.parse(
        '${backendUrl.trim()}/api/v1/horoscope',
      ).replace(queryParameters: queryParams);

      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          if (decoded.containsKey('reading') &&
              decoded['reading'] is Map<String, dynamic>) {
            return decoded['reading'] as Map<String, dynamic>;
          }
          if (decoded.containsKey('data') &&
              decoded['data'] is Map<String, dynamic>) {
            return decoded['data'] as Map<String, dynamic>;
          }
          return decoded;
        }
      }
    } catch (_) {
      // Server error or timeout -> fall back to offline client calculation
    }
    return null;
  }

  /// Attempts to fetch cached horoscope reading from the Hetzner backend.
  static Future<HoroscopeReading?> fetchCachedHoroscope({
    required Rashi rashi,
    required String period,
    required String langCode,
  }) async {
    final raw = await fetchHoroscopeJson(
      rashiId: rashi.id,
      period: period,
      langCode: langCode,
    );
    if (raw != null) {
      final dateText =
          raw['cachedDate']?.toString() ?? raw['dateText']?.toString() ?? '';
      return HoroscopeReading.fromJson(
        raw,
        rashiId: rashi.id,
        period: period,
        dateText: dateText,
        isAiGenerated: true,
      );
    }
    return null;
  }

  /// Attempts to fetch cached Vedic Panchang from the Hetzner backend.
  static Future<PanchangData?> fetchCachedPanchang({
    required DateTime date,
    required String cityId,
    required String cityName,
    required String langCode,
  }) async {
    if (backendUrl.trim().isEmpty ||
        remoteConfig.maintenanceMode ||
        _isFlutterTest)
      return null;

    try {
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final uri = Uri.parse('${backendUrl.trim()}/api/v1/panchang').replace(
        queryParameters: {'city': cityId, 'date': dateStr, 'lang': langCode},
      );

      final response = await http.get(uri).timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> &&
            decoded.containsKey('panchang')) {
          final panchangMap = decoded['panchang'] as Map<String, dynamic>;
          return PanchangData.fromJson(
            panchangMap,
            date: date,
            cityName: cityName,
            isAiGenerated: true,
          );
        }
      }
    } catch (_) {
      // Server error or timeout -> fall back to local high-precision math
    }
    return null;
  }

  /// Consults the Hetzner Vedic AI backend for personalized answers to user's question.
  static Future<VedicAiConsultation?> consultVedicAi({
    required Rashi rashi,
    required String question,
    required String langCode,
    String? initial,
  }) async {
    if (backendUrl.trim().isEmpty ||
        remoteConfig.maintenanceMode ||
        _isFlutterTest)
      return null;

    try {
      final uri = Uri.parse('${backendUrl.trim()}/api/v1/vedic-ai/consult');
      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'rashi': rashi.id,
              'question': question,
              'lang': langCode,
              if (initial != null && initial.isNotEmpty) 'initial': initial,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded.containsKey('result')) {
          final resultMap = decoded['result'] as Map<String, dynamic>;
          return VedicAiConsultation.fromJson(resultMap);
        }
      }
    } catch (_) {
      // Backend error or timeout -> fall back to client AI or local engine
    }
    return null;
  }
}

/// The cached catalog JSON [args].$1 with text the rights policy [args].$2
/// withholds (or does not clear for offline use) removed, or null when
/// nothing changes. Pure, so it can run on a background isolate.
@visibleForTesting
String? scrubCatalogJson((String, ContentRightsPolicy) args) {
  final (raw, policy) = args;
  final decoded = jsonDecode(raw);
  if (decoded is! Map) return null;
  final map = Map<String, dynamic>.from(decoded);
  final aartis = map['aartis'];
  if (aartis is! List) return null;
  var changed = false;
  final kept = <Object?>[];
  for (final entry in aartis) {
    if (entry is! Map) {
      kept.add(entry);
      continue;
    }
    final item = AartiItem.fromJson(Map<String, dynamic>.from(entry));
    final verdict = policy.verdictForItem(item);
    if (!verdict.pageAvailable) {
      changed = true;
      continue;
    }
    var gated = policy.gateItem(item);
    if (!verdict.offlineAllowed && gated.lyrics.isNotEmpty) {
      gated = gated.copyWithRights(lyrics: const [], lyricsWithheld: true);
    }
    if (identical(gated, item)) {
      kept.add(entry);
    } else {
      changed = true;
      kept.add(gated.toJson());
    }
  }
  if (!changed) return null;
  map['aartis'] = kept;
  return jsonEncode(map);
}
