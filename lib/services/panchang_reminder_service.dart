import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/app_remote_config.dart';
import '../domain/entities/panchang_city.dart';
import 'backend_service.dart';
import 'panchang_city_storage.dart';
import 'push_notification_service.dart';
import 'tithi_engine_names.dart';
import 'tithi_engine_service.dart';

/// A single upcoming next-day Panchang observance reminder to schedule at
/// [fireAtLocal] (7:00 PM device local time) for [observanceDate] (`D + 1`).
class PanchangScheduledReminder {
  const PanchangScheduledReminder({
    required this.id,
    required this.fireAtLocal,
    required this.observanceDate,
    required this.observanceIds,
    required this.observanceNames,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;
  final DateTime fireAtLocal;
  final DateTime observanceDate;
  final List<String> observanceIds;
  final List<String> observanceNames;
  final String title;
  final String body;
  final Map<String, dynamic> payload;

  DateTime get fireAtUtc => fireAtLocal.toUtc();
}

/// Platform scheduling hooks so [PanchangReminderService] can run deterministically
/// in unit tests as well as against [PushNotificationService] on Android/iOS.
class PanchangReminderBackend {
  const PanchangReminderBackend({
    required this.canSchedule,
    required this.checkPermissionGranted,
    required this.schedule,
    required this.cancel,
  });

  final bool Function() canSchedule;
  final Future<bool> Function() checkPermissionGranted;
  final Future<bool> Function({
    required int id,
    required DateTime atUtc,
    required String title,
    required String body,
    required Map<String, dynamic> payload,
  }) schedule;
  final Future<void> Function(int id) cancel;

  static final live = PanchangReminderBackend(
    canSchedule: () => PushNotificationService.canScheduleReminders,
    checkPermissionGranted: PushNotificationService.checkPermissionGranted,
    schedule: ({
      required id,
      required atUtc,
      required title,
      required body,
      required payload,
    }) =>
        PushNotificationService.scheduleReminder(
      id: id,
      atUtc: atUtc,
      title: title,
      body: body,
      payload: payload,
    ),
    cancel: PushNotificationService.cancelReminder,
  );
}

/// Schedules local 7:00 PM reminders on evenings whose next local calendar
/// day has an observance in BhaktiDhara's [TithiEngineService] Panchang.
class PanchangReminderService {
  PanchangReminderService._();

  static const enabledKey = 'panchang_observance_reminder_enabled';
  static const _scheduledIdsKey = 'panchang_observance_reminder_ids_v1';
  static const _signatureKey = 'panchang_observance_reminder_sig_v1';

  /// Dedicated notification ID range (separate from Aarti 70600/71830 and
  /// Akhand Jyot 72000/72330, and capped comfortably below iOS's 64 limit).
  static const int idBase = 73000;
  static const int maxScheduledCount = 24;
  static const int maxHorizonDays = 180;
  static const int reminderHour = 19;
  static const int reminderMinute = 0;

  static final TithiEngineService _defaultEngine = TithiEngineService();
  static Future<void> _serial = Future<void>.value();

  static String _normalizeLang(String lang) =>
      (lang == 'mr' || lang == 'hi' || lang == 'en') ? lang : 'en';

  /// Serializes async scheduling runs so concurrent launch/locale/location events
  /// never interleave cancel and schedule operations.
  static Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _serial = _serial.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  static Future<bool> loadEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(enabledKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setEnabled(
    bool enabled, {
    required String lang,
    PanchangCity? city,
    TithiEngineService? engine,
    PanchangReminderBackend? backend,
    DateTime? nowLocal,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(enabledKey, enabled);
    } catch (_) {}
    final effectiveCity = city ?? await PanchangCityStorage.load();
    await reapply(
      lang: lang,
      city: effectiveCity,
      engine: engine,
      backend: backend,
      nowLocal: nowLocal,
    );
  }

  /// Re-evaluates and schedules if language, city, device timezone, local date,
  /// feature flag, or notification permission state changed since the last pass.
  static Future<List<PanchangScheduledReminder>> reapplyIfChanged({
    required String lang,
    required PanchangCity city,
    TithiEngineService? engine,
    PanchangReminderBackend? backend,
    DateTime? nowLocal,
    bool? featureEnabled,
  }) {
    return _enqueue(() async {
      final b = backend ?? PanchangReminderBackend.live;
      if (!b.canSchedule()) return const [];

      final now = nowLocal ?? DateTime.now();
      final enabled = await loadEnabled();
      final permitted = await b.checkPermissionGranted();
      final isFeatureOn =
          featureEnabled ??
          BackendService.remoteConfig.isEnabled(AppRemoteConfig.panchang);
      final sig = _signature(
        lang: lang,
        city: city,
        nowLocal: now,
        enabled: enabled,
        permitted: permitted,
        featureEnabled: isFeatureOn,
      );

      String? prevSig;
      try {
        final prefs = await SharedPreferences.getInstance();
        prevSig = prefs.getString(_signatureKey);
      } catch (_) {}

      if (prevSig == sig) return const [];
      return _applyUnlocked(
        lang: lang,
        city: city,
        engine: engine ?? _defaultEngine,
        backend: b,
        nowLocal: now,
        featureEnabled: isFeatureOn,
        enabled: enabled,
        permitted: permitted,
      );
    });
  }

  /// Recomputes and reschedules upcoming observance reminders idempotently
  /// (cancels previous Panchang reminder IDs first to prevent duplicates).
  static Future<List<PanchangScheduledReminder>> reapply({
    required String lang,
    required PanchangCity city,
    TithiEngineService? engine,
    PanchangReminderBackend? backend,
    DateTime? nowLocal,
    bool? featureEnabled,
  }) {
    return _enqueue(() async {
      final b = backend ?? PanchangReminderBackend.live;
      if (!b.canSchedule()) return const [];
      final now = nowLocal ?? DateTime.now();
      final enabled = await loadEnabled();
      final permitted = await b.checkPermissionGranted();
      final isFeatureOn =
          featureEnabled ??
          BackendService.remoteConfig.isEnabled(AppRemoteConfig.panchang);
      return _applyUnlocked(
        lang: lang,
        city: city,
        engine: engine ?? _defaultEngine,
        backend: b,
        nowLocal: now,
        featureEnabled: isFeatureOn,
        enabled: enabled,
        permitted: permitted,
      );
    });
  }

  /// Cancels every currently tracked Panchang observance notification.
  static Future<void> cancelAll({PanchangReminderBackend? backend}) {
    return _enqueue(() async {
      final b = backend ?? PanchangReminderBackend.live;
      await _cancelTrackedUnlocked(b);
    });
  }

  static Future<List<PanchangScheduledReminder>> _applyUnlocked({
    required String lang,
    required PanchangCity city,
    required TithiEngineService engine,
    required PanchangReminderBackend backend,
    required DateTime nowLocal,
    required bool featureEnabled,
    required bool enabled,
    required bool permitted,
  }) async {
    await _cancelTrackedUnlocked(backend);

    final sig = _signature(
      lang: lang,
      city: city,
      nowLocal: nowLocal,
      enabled: enabled,
      permitted: permitted,
      featureEnabled: featureEnabled,
    );

    if (!enabled || !permitted || !featureEnabled) {
      await _persistState(ids: const [], sig: sig);
      return const [];
    }

    final planned = await planUpcomingReminders(
      lang: lang,
      city: city,
      nowLocal: nowLocal,
      engine: engine,
    );

    final scheduled = <PanchangScheduledReminder>[];
    final ids = <String>[];
    for (final item in planned) {
      final ok = await backend.schedule(
        id: item.id,
        atUtc: item.fireAtUtc,
        title: item.title,
        body: item.body,
        payload: item.payload,
      );
      if (ok) {
        scheduled.add(item);
        ids.add(item.id.toString());
      }
    }

    await _persistState(ids: ids, sig: sig);
    return scheduled;
  }

  static Future<void> _cancelTrackedUnlocked(
    PanchangReminderBackend backend,
  ) async {
    final ids = <int>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final raw in prefs.getStringList(_scheduledIdsKey) ?? const []) {
        final parsed = int.tryParse(raw);
        if (parsed != null) ids.add(parsed);
      }
    } catch (_) {}
    // Also sweep the fixed ID window so leftover OS schedules from before a
    // clean state wipe or restore are always cleaned up.
    for (var i = 0; i < maxScheduledCount; i++) {
      ids.add(idBase + i);
    }
    for (final id in ids) {
      await backend.cancel(id);
    }
  }

  static Future<void> _persistState({
    required List<String> ids,
    required String sig,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_scheduledIdsKey, ids);
      await prefs.setString(_signatureKey, sig);
    } catch (_) {}
  }

  /// Pure computation of the upcoming 7:00 PM reminders starting from [nowLocal].
  /// Evaluates each evening's next local calendar day (`D + 1`) using [engine],
  /// [city] coordinates, and regional calendar system, matching [PanchangScreen].
  static Future<List<PanchangScheduledReminder>> planUpcomingReminders({
    required String lang,
    required PanchangCity city,
    required DateTime nowLocal,
    TithiEngineService? engine,
    int maxCount = maxScheduledCount,
    int horizonDays = maxHorizonDays,
  }) async {
    final activeEngine = engine ?? _defaultEngine;
    final activeLang = _normalizeLang(lang);
    final names = TithiEngineNames(activeLang);

    final lastCandidateDate = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day + horizonDays + 1,
    );
    await Future.wait([
      for (var y = nowLocal.year; y <= lastCandidateDate.year; y++)
        activeEngine.preloadYear(city, y),
    ]);

    final items = <PanchangScheduledReminder>[];
    for (var dayOffset = 0; dayOffset <= horizonDays; dayOffset++) {
      if (items.length >= maxCount) break;

      // Local wall-clock constructor preserves 7:00 PM even across DST transitions.
      final fireAtLocal = DateTime(
        nowLocal.year,
        nowLocal.month,
        nowLocal.day + dayOffset,
        reminderHour,
        reminderMinute,
      );
      if (!fireAtLocal.isAfter(nowLocal)) continue;

      final observanceDate = DateTime(
        fireAtLocal.year,
        fireAtLocal.month,
        fireAtLocal.day + 1,
      );

      TithiDaySnapshot snap;
      try {
        snap = activeEngine.day(observanceDate, city);
      } catch (_) {
        continue;
      }

      if (snap.observances.isEmpty) continue;

      final uniqueIds = <String>[];
      final uniqueNames = <String>[];
      final seenLabels = <String>{};
      for (final obs in snap.observances) {
        final localized = names.observance(obs.id, obs.name).trim();
        if (localized.isEmpty || !seenLabels.add(localized)) continue;
        uniqueIds.add(obs.id);
        uniqueNames.add(localized);
      }
      if (uniqueNames.isEmpty) continue;

      final msg = buildMessage(
        lang: activeLang,
        observanceIds: uniqueIds,
        observanceNames: uniqueNames,
      );
      final targetYmd = ymd(observanceDate);
      items.add(
        PanchangScheduledReminder(
          id: idBase + items.length,
          fireAtLocal: fireAtLocal,
          observanceDate: observanceDate,
          observanceIds: uniqueIds,
          observanceNames: uniqueNames,
          title: msg.title,
          body: msg.body,
          payload: {
            'campaignId': 'panchang_observance_$targetYmd',
            'route': 'panchang',
            'date': targetYmd,
            'cityId': city.id,
            'observanceIds': uniqueIds,
          },
        ),
      );
    }
    return items;
  }

  /// Localized reminder title and body for one or more combined observances.
  static ({String title, String body}) buildMessage({
    required String lang,
    required List<String> observanceIds,
    required List<String> observanceNames,
  }) {
    final activeLang = _normalizeLang(lang);
    final joined = _joinObservances(observanceNames, activeLang);
    final emoji = _emojiForObservances(observanceIds);
    final multiple = observanceNames.length > 1;

    return switch (activeLang) {
      'mr' => (
        title: multiple
            ? 'उद्या $joined आहेत $emoji'
            : 'उद्या $joined आहे $emoji',
        body: 'उद्याचे पंचांग पाहण्यासाठी टॅप करा.',
      ),
      'hi' => (
        title: multiple
            ? 'कल $joined हैं $emoji'
            : 'कल $joined है $emoji',
        body: 'कल का पंचांग देखने के लिए टैप करें।',
      ),
      _ => (
        title: 'Tomorrow is $joined $emoji',
        body: 'Tap to view tomorrow’s Panchang.',
      ),
    };
  }

  static String _joinObservances(List<String> items, String lang) {
    if (items.isEmpty) return '';
    if (items.length == 1) return items.first;
    final conj = switch (lang) {
      'mr' => 'आणि',
      'hi' => 'और',
      _ => '&',
    };
    if (items.length == 2) return '${items[0]} $conj ${items[1]}';
    return '${items.sublist(0, items.length - 1).join(', ')} $conj ${items.last}';
  }

  static String _emojiForObservances(List<String> ids) {
    for (final id in ids) {
      if (id == 'masik_purnima' || id.contains('purnima') || id == 'holi') {
        return '🌕';
      }
    }
    for (final id in ids) {
      if (id == 'masik_amavasya' || id.contains('amavasya')) {
        return '🌑';
      }
    }
    return '🪔';
  }

  /// Local calendar YYYY-MM-DD key.
  static String ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _signature({
    required String lang,
    required PanchangCity city,
    required DateTime nowLocal,
    required bool enabled,
    required bool permitted,
    required bool featureEnabled,
  }) =>
      '${_normalizeLang(lang)}|${city.calculationKey}|'
      '${nowLocal.timeZoneName}|${nowLocal.timeZoneOffset.inMinutes}|'
      '${ymd(nowLocal)}|${enabled ? 1 : 0}|${permitted ? 1 : 0}|${featureEnabled ? 1 : 0}';
}
