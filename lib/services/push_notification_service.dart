import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/datasources/resolved_deity_catalog.dart';
import '../domain/entities/aarti_item.dart';
import '../domain/entities/app_remote_config.dart';
import '../domain/entities/horoscope.dart';
import '../features/mandir/screens/real_garbhagriha_screen.dart';
import '../firebase_options.dart';
import '../presentation/providers/panchang_provider.dart';
import '../presentation/screens/altar_screen.dart';
import '../presentation/screens/bhajan_screen.dart';
import '../presentation/screens/deity_aarti_list_screen.dart';
import '../presentation/screens/grahan_screen.dart';
import '../presentation/screens/horoscope_screen.dart';
import '../presentation/screens/jaap_counter_screen.dart';
import '../presentation/screens/panchang_screen.dart';
import 'app_open_ad_service.dart';
import 'backend_service.dart';

/// Runs in a separate isolate when a push arrives while the app is terminated
/// or in the background. Notification-type messages are displayed by the OS.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

/// Firebase Cloud Messaging integration: permissions, token sync with the
/// backend, topic targeting (language / VIP / platform) and tap deep-links.
class PushNotificationService {
  PushNotificationService._();

  /// Attached to [MaterialApp.navigatorKey] so taps can open screens.
  static final navigatorKey = GlobalKey<NavigatorState>();

  static const _channel = AndroidNotificationChannel(
    'bhaktidhara_general',
    'BhaktiDhara updates',
    description: 'Aarti reminders, festival alerts and announcements',
    importance: Importance.high,
  );

  /// Channel sounds are fixed once created on the device, so the bell lives on
  /// its own channel rather than changing [_channel].
  static const _jyotChannel = AndroidNotificationChannel(
    'akhand_jyot',
    'Akhand Jyot',
    description: 'Reminders before your Akhand Jyot runs out of ghee',
    importance: Importance.high,
    sound: RawResourceAndroidNotificationSound('mandir_bell'),
  );

  static const _topicsKey = 'push_subscribed_topics';
  static const _allTopics = {
    'all',
    'lang_mr',
    'lang_hi',
    'lang_en',
    'vip',
    'free',
    'android',
    'ios',
  };

  static final _local = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _permissionGranted = false;
  static String? _token;
  static Map<String, dynamic>? _pendingTap;

  /// Invoked when notification permission is granted so scheduled local
  /// reminders can populate immediately.
  static VoidCallback? onPermissionGranted;

  static String? get token => _token;

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Initializes Firebase + notifications. Safe to call once at startup; never throws.
  static Future<void> init() async {
    if (_initialized || !_supported) return;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload == null || payload.isEmpty) return;
          try {
            _handleTap(Map<String, dynamic>.from(jsonDecode(payload) as Map));
          } catch (_) {}
        },
      );
      final launchDetails = await _local.getNotificationAppLaunchDetails();
      final launchPayload = extractLaunchPayload(launchDetails);
      if (launchPayload != null) {
        _pendingTap ??= launchPayload;
      }
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);
      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_jyotChannel);

      // Check current permission status non-intrusively without showing a system prompt
      await checkPermissionGranted();

      final messaging = FirebaseMessaging.instance;
      // iOS shows banners natively in the foreground; Android needs a local notification.
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      FirebaseMessaging.onMessage.listen(_showForegroundNotification);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _handleTap(m.data));
      messaging.onTokenRefresh.listen(_onToken);

      final initial = await messaging.getInitialMessage();
      if (initial != null) _pendingTap = initial.data;

      _initialized = true;
      await _onToken(await _safeGetToken(messaging));
    } catch (e) {
      debugPrint('Push init failed: $e');
    }
  }

  static Future<String?> _safeGetToken(FirebaseMessaging messaging) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS &&
          await messaging.getAPNSToken() == null) {
        // APNs token arrives shortly after launch on real devices; null on simulators.
        await Future<void>.delayed(const Duration(seconds: 3));
        if (await messaging.getAPNSToken() == null) return null;
      }
      return await messaging.getToken();
    } catch (e) {
      debugPrint('FCM token unavailable: $e');
      return null;
    }
  }

  static Future<void> _onToken(String? token) async {
    if (token == null || token.isEmpty) return;
    _token = token;
    await BackendService.registerPushToken(token, enabled: _permissionGranted);
  }

  /// Explicitly requests notification permission from the user.
  /// Managed by [AppPermissionService] or contextual onboarding sheets.
  static Future<bool> requestNotificationPermission() {
    if (!_supported) return Future.value(false);
    return AppOpenAdService.instance.runSuppressingResume(() async {
      try {
        bool granted = false;
        if (defaultTargetPlatform == TargetPlatform.android) {
          final localResult = await _local
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission();
          granted = localResult ?? false;
        }

        final messaging = FirebaseMessaging.instance;
        final settings = await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        granted =
            granted ||
            settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;

        _permissionGranted = granted;
        if (_token != null) {
          await BackendService.registerPushToken(
            _token!,
            enabled: _permissionGranted,
          );
        }
        if (_permissionGranted) {
          onPermissionGranted?.call();
        }
        return _permissionGranted;
      } catch (e) {
        debugPrint(
          '[PushNotificationService] requestNotificationPermission error: $e',
        );
        return false;
      }
    });
  }

  /// Checks whether notifications are already enabled without prompting the user.
  static Future<bool> checkPermissionGranted() async {
    if (!_supported) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final enabled = await _local
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.areNotificationsEnabled();
        _permissionGranted = enabled ?? false;
        return _permissionGranted;
      } else if (defaultTargetPlatform == TargetPlatform.iOS) {
        final settings = await FirebaseMessaging.instance
            .getNotificationSettings();
        _permissionGranted =
            settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
        return _permissionGranted;
      }
    } catch (_) {}
    return false;
  }

  /// Subscribes the device to targeting topics and drops stale ones
  /// (e.g. after a language change, VIP upgrade, or Rashi selection).
  static Future<void> syncTopics({
    required String locale,
    required bool isVip,
    String? rashiId,
    bool morningReminderEnabled = true,
  }) async {
    if (!_initialized) return;
    final platform = defaultTargetPlatform == TargetPlatform.iOS
        ? 'ios'
        : 'android';
    final allKnown = {
      ..._allTopics,
      'morning_horoscope',
      for (final r in kAllRashis) 'rashi_${r.id}',
    };
    final wanted = {
      'all',
      'lang_$locale',
      isVip ? 'vip' : 'free',
      platform,
      if (morningReminderEnabled) 'morning_horoscope',
      if (rashiId != null && rashiId.isNotEmpty)
        'rashi_${rashiId.toLowerCase()}',
    }.intersection(allKnown);

    try {
      final prefs = await SharedPreferences.getInstance();
      final current = (prefs.getStringList(_topicsKey) ?? const []).toSet();
      final messaging = FirebaseMessaging.instance;
      final stale = current.difference(wanted);
      // Run topic updates concurrently so Play Services IPC doesn't block startup.
      await Future.wait([
        for (final topic in stale)
          messaging.unsubscribeFromTopic(topic).catchError((_) {}),
        // Always re-subscribe: the saved list can outlive the FCM registration
        // (Auto Backup restore after reinstall, token reset), silently dropping topic pushes.
        for (final topic in wanted)
          messaging.subscribeToTopic(topic).catchError((_) {}),
      ]);
      await prefs.setStringList(_topicsKey, wanted.toList());
    } catch (e) {
      debugPrint('Topic sync failed: $e');
    }
  }

  /// Call after the first frame so a notification that launched the app can navigate.
  static void handlePendingTap() {
    final data = _pendingTap;
    _pendingTap = null;
    if (data != null) _handleTap(data);
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final notification = message.notification;
    if (notification == null) return;
    // Mandir pushes ring the temple bell, like the Akhand Jyot reminders.
    final channel = message.data['route'] == 'mandir' ? _jyotChannel : _channel;
    await _local.show(
      id: notification.hashCode,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          sound: channel.sound,
          color: const Color(0xFFFF9933),
          styleInformation: BigTextStyleInformation(notification.body ?? ''),
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  static void _handleTap(Map<String, dynamic> data) {
    final campaignId = data['campaignId']?.toString();
    BackendService.trackEvent('push_open', item: campaignId ?? 'unknown');

    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      _pendingTap = data;
      return;
    }
    if (data['route']?.toString() == 'panchang') {
      final targetDate = parseLocalDate(data['date']?.toString());
      if (targetDate != null) {
        try {
          ProviderScope.containerOf(
            navigator.context,
            listen: false,
          ).read(selectedPanchangDateProvider.notifier).state = targetDate;
        } catch (_) {}
      }
    }
    final screen = _screenFor(data);
    if (screen != null) {
      navigator.push(MaterialPageRoute(builder: (_) => screen));
    }
  }

  /// Extracts JSON payload from a cold-launch [NotificationAppLaunchDetails].
  @visibleForTesting
  static Map<String, dynamic>? extractLaunchPayload(
    NotificationAppLaunchDetails? details,
  ) {
    if (details == null || !details.didNotificationLaunchApp) return null;
    final raw = details.notificationResponse?.payload;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  /// Parses an ISO civil date string (`YYYY-MM-DD`) into a local midnight [DateTime].
  @visibleForTesting
  static DateTime? parseLocalDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.trim().split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    final parsed = DateTime(y, m, d);
    if (parsed.year != y || parsed.month != m || parsed.day != d) return null;
    return parsed;
  }

  @visibleForTesting
  static Widget? screenForData(Map<String, dynamic> data) => _screenFor(data);

  @visibleForTesting
  static void handleTapForTest(Map<String, dynamic> data) => _handleTap(data);

  static Widget? _screenFor(Map<String, dynamic> data) {
    final config = BackendService.remoteConfig;
    switch (data['route']?.toString()) {
      case 'panchang':
        if (!config.isEnabled(AppRemoteConfig.panchang)) return null;
        return PanchangScreen(
          focusField: data['focus']?.toString(),
          initialDate: parseLocalDate(data['date']?.toString()),
        );
      case 'jaap':
        return config.isEnabled(AppRemoteConfig.jaap)
            ? const JaapCounterScreen()
            : null;
      case 'horoscope':
        if (!config.isEnabled(AppRemoteConfig.horoscope)) return null;
        return HoroscopeScreen(
          initialRashiId:
              data['rashi']?.toString() ?? data['rashiId']?.toString(),
          focusSection: data['focus']?.toString(),
        );
      case 'bhajan':
        return config.isEnabled(AppRemoteConfig.bhajan)
            ? const BhajanScreen()
            : null;
      case 'grahan':
        return const GrahanScreen();
      case 'mandir':
        return const RealGarbhagrihaScreen();
      case 'aarti':
        final aarti = _findAarti(data['aartiId']?.toString());
        if (aarti != null) return AartiAltarScreen(aarti: aarti);
        // Fall back to deity list when aarti id is not on device yet.
        final deityFromAarti = data['deityKey']?.toString().trim() ?? '';
        if (deityFromAarti.isNotEmpty) {
          return DeityAartiListScreen(deity: deityFromAarti);
        }
        return null;
      case 'deity':
        final deityKey =
            data['deityKey']?.toString().trim() ??
            data['deity']?.toString().trim() ??
            '';
        if (deityKey.isEmpty) return null;
        return DeityAartiListScreen(deity: deityKey);
      default:
        return null;
    }
  }

  /// Opens the screen for [data] using the app navigator (push + inbox taps).
  static void openFromData(Map<String, dynamic> data) => _handleTap(data);

  /// Whether on-device scheduled reminders are available (mobile, after [init]).
  static bool get canScheduleReminders => _supported && _initialized;

  /// Schedules a one-off local notification at [atUtc]; returns false when
  /// unsupported or the time has passed. [payload] is routed like a push tap.
  /// [templeBell] rings `mandir_bell` on Android instead of the default tone.
  static Future<bool> scheduleReminder({
    required int id,
    required DateTime atUtc,
    required String title,
    required String body,
    Map<String, dynamic> payload = const {},
    bool templeBell = false,
  }) async {
    if (!canScheduleReminders || !atUtc.isAfter(DateTime.now())) return false;
    final channel = templeBell ? _jyotChannel : _channel;
    try {
      await _local.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(atUtc.toUtc(), tz.UTC),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: jsonEncode(payload),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
            importance: Importance.high,
            priority: Priority.high,
            sound: channel.sound,
            color: const Color(0xFFFF9933),
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Reminder scheduling failed: $e');
      return false;
    }
  }

  /// Schedules a notification that repeats every day at [hour]:[minute] device
  /// time. Survives reboots via the plugin's boot receiver.
  static Future<bool> scheduleDailyReminder({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Map<String, dynamic> payload = const {},
  }) async {
    if (!canScheduleReminders) return false;
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
    try {
      await _local.zonedSchedule(
        id: id,
        // Repeats at the same UTC time daily; India has no DST so the local
        // time stays fixed.
        scheduledDate: tz.TZDateTime.from(next.toUtc(), tz.UTC),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        title: title,
        body: body,
        payload: jsonEncode(payload),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            color: const Color(0xFFFF9933),
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Daily reminder scheduling failed: $e');
      return false;
    }
  }

  static Future<void> cancelReminder(int id) async {
    if (!canScheduleReminders) return;
    try {
      await _local.cancel(id: id);
    } catch (_) {}
  }

  /// Displays an immediate local notification simulating the 6:00 AM curiosity push.
  static Future<void> showMorningHoroscopePreview({
    required String rashiId,
    required String rashiName,
    required String langCode,
  }) async {
    final title = langCode == 'mr'
        ? '🚩 आजचे राशीभविष्य: $rashiName राशीसाठी मोठे ग्रहसंकेत!'
        : (langCode == 'hi'
              ? '🚩 आज का राशिफल: $rashiName राशि के लिए बड़े ग्रह संकेत!'
              : '🚩 Daily Horoscope: Auspicious signs for $rashiName!');

    final body = langCode == 'mr'
        ? 'आज धनलाभ व प्रगतीचे शुभ योग! जाणून घ्या आजचा भाग्यशाली काळ व सिद्ध उपाय ➔ ॲपमध्ये पहा'
        : (langCode == 'hi'
              ? 'आज धन लाभ व उन्नति के शुभ योग! जानें आज का शुभ समय व विशेष उपाय ➔ ऐप में देखें'
              : 'Planetary alignments favor growth and blessings today! Discover your auspicious timing & remedy ➔ Open');

    await _local.show(
      id: 60000 + rashiId.hashCode.abs() % 1000,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          color: const Color(0xFFFF9933),
          styleInformation: BigTextStyleInformation(body),
        ),
      ),
      payload: jsonEncode({
        'route': 'horoscope',
        'rashi': rashiId,
        'focus': 'caution',
      }),
    );
  }

  static AartiItem? _findAarti(String? id) => findAartiById(id);

  /// Looks [id] up across the unified bundled and cached remote catalog.
  static AartiItem? findAartiById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final item in BackendService.remoteCatalog.allAartis) {
      if (item.id == id) return item;
    }
    return null;
  }
}
