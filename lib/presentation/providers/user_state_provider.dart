import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/logic/indian_states.dart';
import 'panchang_provider.dart';

const kPreferredStatePrefsKey = 'preferred_user_state_v1';

/// Persists explicit manual state choice (`MH`, `GJ`, ...) without inferring
/// geography from UI language or falling back to Panchang's default city.
class PreferredStateNotifier extends StateNotifier<String?> {
  PreferredStateNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = normalizeIndianStateCode(
        prefs.getString(kPreferredStatePrefsKey),
      );
      if (mounted && saved != null) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> setStateCode(String? code) async {
    final normalized = normalizeIndianStateCode(code);
    state = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (normalized == null) {
        await prefs.remove(kPreferredStatePrefsKey);
      } else {
        await prefs.setString(kPreferredStatePrefsKey, normalized);
      }
    } catch (_) {}
  }
}

final preferredStateOverrideProvider =
    StateNotifierProvider<PreferredStateNotifier, String?>(
      (ref) => PreferredStateNotifier(),
    );

/// Reliably detected two-letter Indian state code (`null` when location could
/// not be verified via granted GPS or IP lookup). Never requests GPS permission
/// and never treats Panchang's default city fallback as user location.
final detectedUserStateProvider = FutureProvider<String?>((ref) async {
  final service = ref.watch(locationServiceProvider);
  return service.detectReliableStateCode();
});

/// Effective state preference in strict priority order:
/// 1. Explicit user override
/// 2. Reliably detected state
/// 3. `null` (unknown)
final effectiveUserStateProvider = Provider<String?>((ref) {
  final override = ref.watch(preferredStateOverrideProvider);
  if (override != null) return override;
  return ref.watch(detectedUserStateProvider).valueOrNull;
});
