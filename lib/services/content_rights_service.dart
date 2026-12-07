import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/rights/content_rights_policy.dart';
import 'backend_service.dart';

/// Fetches and caches `/api/v1/content-policy` (what the app must withhold).
class ContentRightsService {
  static const cacheKey = 'content_rights_policy_v1';
  static const etagKey = 'content_rights_policy_etag_v1';

  static Future<ContentRightsPolicy> loadCached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(cacheKey);
      if (raw == null || raw.isEmpty) return ContentRightsPolicy.empty;
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return ContentRightsPolicy.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return ContentRightsPolicy.empty;
  }

  /// Latest policy, or null when the server could not be reached (the caller
  /// keeps the cached copy and retries).
  static Future<ContentRightsPolicy?> fetch({http.Client? client}) async {
    if (BackendService.networkCallsDisabled && client == null) return null;
    final c = client ?? http.Client();
    try {
      final prefs = await SharedPreferences.getInstance();
      final etag = prefs.getString(etagKey) ?? '';
      final response = await c
          .get(
            Uri.parse(
              '${BackendService.backendUrl.trim()}/api/v1/content-policy?surface=app',
            ),
            headers: {if (etag.isNotEmpty) 'If-None-Match': etag},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 304) return await loadCached();
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) return null;
      final policy = ContentRightsPolicy.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      await prefs.setString(cacheKey, jsonEncode(policy.toJson()));
      final newEtag = response.headers['etag'];
      if (newEtag != null && newEtag.isNotEmpty) {
        await prefs.setString(etagKey, newEtag);
      }
      return policy;
    } catch (_) {
      return null;
    } finally {
      if (client == null) c.close();
    }
  }
}
