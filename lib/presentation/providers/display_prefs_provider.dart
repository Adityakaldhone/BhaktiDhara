import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/device_tier.dart';

/// "साधे दिसणे" (simple display): glass surfaces become solid and clearer.
const kPlainGlassKey = 'display_plain_glass';

/// App-wide text size multiplier chosen in Settings.
const kTextScaleKey = 'display_text_scale';

/// The text sizes Settings steps through with − and +.
const kTextScaleSteps = [0.9, 1.0, 1.1, 1.2];

class _PrefNotifier<T> extends StateNotifier<T> {
  _PrefNotifier(this._key, super.initial, this._read, this._write) {
    _load();
  }

  final String _key;
  final T? Function(SharedPreferences, String) _read;
  final Future<bool> Function(SharedPreferences, String, T) _write;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = _read(prefs, _key);
      if (saved != null && mounted) state = saved;
    } catch (_) {}
  }

  Future<void> set(T value) async {
    state = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await _write(prefs, _key, value);
    } catch (_) {}
  }
}

typedef PlainGlassNotifier = _PrefNotifier<bool>;
typedef TextScaleNotifier = _PrefNotifier<double>;

/// Older, smaller and 32-bit phones start with plain glass: live blur through
/// many backdrop layers is the costliest thing they draw. People can still
/// switch it either way in Settings, and their choice is kept.
final plainGlassProvider = StateNotifierProvider<PlainGlassNotifier, bool>(
  (ref) => _PrefNotifier<bool>(
    kPlainGlassKey,
    DeviceTier.current.isLowEnd,
    (p, k) => p.getBool(k),
    (p, k, v) => p.setBool(k, v),
  ),
);

final textScaleProvider = StateNotifierProvider<TextScaleNotifier, double>(
  (ref) => _PrefNotifier<double>(kTextScaleKey, 1.0, (p, k) {
    return p
        .getDouble(k)
        ?.clamp(kTextScaleSteps.first, kTextScaleSteps.last)
        .toDouble();
  }, (p, k, v) => p.setDouble(k, v)),
);
