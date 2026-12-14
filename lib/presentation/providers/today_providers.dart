import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tithi_engine/tithi_engine.dart';

import '../../domain/logic/nitya_puja.dart';
import '../../domain/logic/today_summary.dart';
import '../../services/tithi_engine_service.dart';
import 'panchang_provider.dart';

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// Wall-clock time at the city as a plain local DateTime, so it compares
/// correctly with [DateTime.now] on the device.
DateTime _wallClock(DateTime cityTime) => DateTime(
  cityTime.year,
  cityTime.month,
  cityTime.day,
  cityTime.hour,
  cityTime.minute,
  cityTime.second,
);

/// Today's sunrise, sunset, shubh muhurat, Rahu Kaal and weekday deity for the
/// devotee's city. Always today, whatever date the Panchang screen is showing.
final todaySummaryProvider = FutureProvider.autoDispose<TodaySummary?>((
  ref,
) async {
  final engine = ref.watch(tithiEngineServiceProvider);
  final city = ref.watch(selectedPanchangCityProvider);
  final date = _today();
  try {
    await engine.preloadYear(city, date.year);
    final snap = engine.day(date, city, now: DateTime.now());
    return TodaySummary.compute(
      date: date,
      sunrise: _wallClock(snap.local(snap.sunriseUtc)),
      sunset: _wallClock(snap.local(snap.sunsetUtc)),
    );
  } catch (_) {
    return null;
  }
});

/// The next few festivals and vrats from today, soonest first.
final todayUpcomingFestivalsProvider =
    FutureProvider.autoDispose<List<FestivalDate>>((ref) async {
      final engine = ref.watch(tithiEngineServiceProvider);
      final city = ref.watch(selectedPanchangCityProvider);
      final date = _today();
      try {
        await Future.wait([
          engine.preloadYear(city, date.year),
          engine.preloadYear(city, date.year + 1),
        ]);
        return engine.upcoming(city, from: date, count: 3);
      } catch (_) {
        return const [];
      }
    });

/// Whole days from today until [festival], counted on calendar dates.
int daysUntil(FestivalDate festival) {
  final today = _today();
  final day = DateTime(
    festival.date.year,
    festival.date.month,
    festival.date.day,
  );
  // Rounded hours, so a daylight-saving shift never loses a day.
  return (day.difference(today).inHours / 24).round();
}

/// Today's tithi snapshot for the devotee's city, whatever date the Panchang
/// screen is showing.
final todaySnapshotProvider = FutureProvider.autoDispose<TithiDaySnapshot?>((
  ref,
) async {
  final engine = ref.watch(tithiEngineServiceProvider);
  final city = ref.watch(selectedPanchangCityProvider);
  final date = _today();
  try {
    await engine.preloadYear(city, date.year);
    return engine.day(date, city, now: DateTime.now());
  } catch (_) {
    return null;
  }
});

/// Sevas offered in the Mandir today (null while loading). The Mandir calls
/// [NityaPujaNotifier.set] whenever it saves, so the Today screen stays in step.
class NityaPujaNotifier extends StateNotifier<Set<String>?> {
  NityaPujaNotifier({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(null) {
    reload();
  }

  final DateTime Function() _clock;

  Future<void> reload() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final today = nityaDayKey(_clock());
      final saved = prefs.getString(kNityaSevasDateKey) == today
          ? prefs.getStringList(kNityaSevasListKey) ?? const <String>[]
          : const <String>[];
      if (mounted) state = saved.toSet();
    } catch (_) {
      if (mounted) state = <String>{};
    }
  }

  void set(Iterable<String> sevas) => state = sevas.toSet();
}

final nityaPujaProvider =
    StateNotifierProvider<NityaPujaNotifier, Set<String>?>(
      (ref) => NityaPujaNotifier(),
    );
