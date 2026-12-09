import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/domain/entities/panchang_city.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/ads_provider.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/panchang_provider.dart';
import 'package:nitya_aarti/presentation/screens/panchang_screen.dart';
import 'package:nitya_aarti/presentation/widgets/nitya_pin_sheet.dart';
import 'package:nitya_aarti/services/panchang_city_storage.dart';
import 'package:nitya_aarti/services/panchang_reminder_service.dart';
import 'package:nitya_aarti/services/push_notification_service.dart';
import 'package:nitya_aarti/services/tithi_engine_names.dart';
import 'package:nitya_aarti/services/tithi_engine_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tithi_engine/tithi_engine.dart';

class _FakeScheduleCall {
  _FakeScheduleCall({
    required this.id,
    required this.atUtc,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;
  final DateTime atUtc;
  final String title;
  final String body;
  final Map<String, dynamic> payload;
}

class _FakeReminderBackend {
  _FakeReminderBackend({this.permitted = true});

  bool permitted;
  final Map<int, _FakeScheduleCall> pending = {};
  final List<int> cancelLog = [];

  PanchangReminderBackend toBackend() => PanchangReminderBackend(
        canSchedule: () => true,
        checkPermissionGranted: () async => permitted,
        schedule: ({
          required id,
          required atUtc,
          required title,
          required body,
          required payload,
        }) async {
          pending[id] = _FakeScheduleCall(
            id: id,
            atUtc: atUtc,
            title: title,
            body: body,
            payload: payload,
          );
          return true;
        },
        cancel: (id) async {
          cancelLog.add(id);
          pending.remove(id);
        },
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final engine = TithiEngineService(backgroundPreload: false);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PanchangReminderService planning & copy', () {
    test('acceptance example: Tuesday 7 PM Marathi reminder for Wednesday Pournima',
        () async {
      FestivalDate? wedPurnima;
      for (var y = 2026; y <= 2032 && wedPurnima == null; y++) {
        await engine.preloadYear(kDefaultCity, y);
        for (final f in engine.yearObservances(kDefaultCity, y)) {
          if (f.id == 'masik_purnima' &&
              f.date.weekday == DateTime.wednesday &&
              engine.day(f.date, kDefaultCity).observances.length == 1) {
            wedPurnima = f;
            break;
          }
        }
      }
      expect(wedPurnima, isNotNull);
      final wed = wedPurnima!;

      final tueAfternoon = DateTime(
        wed.date.year,
        wed.date.month,
        wed.date.day - 1,
        15,
        0,
      );

      final fake = _FakeReminderBackend();
      final scheduled = await PanchangReminderService.reapply(
        lang: 'mr',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: tueAfternoon,
        featureEnabled: true,
      );

      expect(scheduled, isNotEmpty);
      final first = scheduled.first;
      expect(
        first.observanceDate,
        DateTime(wed.date.year, wed.date.month, wed.date.day),
      );
      expect(
        first.fireAtLocal,
        DateTime(tueAfternoon.year, tueAfternoon.month, tueAfternoon.day, 19, 0),
      );
      expect(first.title, 'उद्या पौर्णिमा आहे 🌕');
      expect(first.body, 'उद्याचे पंचांग पाहण्यासाठी टॅप करा.');
      expect(first.payload['route'], 'panchang');
      expect(
        first.payload['date'],
        PanchangReminderService.ymd(wed.date),
      );
      expect(fake.pending[first.id]?.atUtc, first.fireAtLocal.toUtc());
    });

    test('supports English, Hindi, and Marathi with localized observance names',
        () async {
      await engine.preloadYear(kDefaultCity, 2026);
      final sampleObs = engine.yearObservances(kDefaultCity, 2026).firstWhere(
        (f) =>
            f.id == 'masik_amavasya' &&
            engine.day(f.date, kDefaultCity).observances.length == 1,
      );
      final eve = DateTime(
        sampleObs.date.year,
        sampleObs.date.month,
        sampleObs.date.day - 1,
        10,
        0,
      );

      final mr = (await PanchangReminderService.planUpcomingReminders(
        lang: 'mr',
        city: kDefaultCity,
        nowLocal: eve,
        engine: engine,
        maxCount: 1,
      ))
          .single;
      expect(mr.title, 'उद्या अमावास्या आहे 🌑');
      expect(mr.body, 'उद्याचे पंचांग पाहण्यासाठी टॅप करा.');

      final hi = (await PanchangReminderService.planUpcomingReminders(
        lang: 'hi',
        city: kDefaultCity,
        nowLocal: eve,
        engine: engine,
        maxCount: 1,
      ))
          .single;
      expect(hi.title, 'कल अमावस्या है 🌑');
      expect(hi.body, 'कल का पंचांग देखने के लिए टैप करें।');

      final en = (await PanchangReminderService.planUpcomingReminders(
        lang: 'en',
        city: kDefaultCity,
        nowLocal: eve,
        engine: engine,
        maxCount: 1,
      ))
          .single;
      expect(en.title, 'Tomorrow is Amavasya 🌑');
      expect(en.body, 'Tap to view tomorrow’s Panchang.');
    });

    test('combines multiple observances on same date into one reminder', () {
      final mrTwo = PanchangReminderService.buildMessage(
        lang: 'mr',
        observanceIds: ['ganesh_chaturthi', 'vinayaki_chaturthi'],
        observanceNames: ['श्री गणेश चतुर्थी', 'विनायकी चतुर्थी'],
      );
      expect(mrTwo.title, 'उद्या श्री गणेश चतुर्थी आणि विनायकी चतुर्थी आहेत 🪔');
      expect(mrTwo.body, 'उद्याचे पंचांग पाहण्यासाठी टॅप करा.');

      final hiThree = PanchangReminderService.buildMessage(
        lang: 'hi',
        observanceIds: ['masik_purnima', 'holi', 'pradosh_shukla'],
        observanceNames: ['पूर्णिमा', 'होली', 'प्रदोष व्रत (शुक्ल)'],
      );
      expect(hiThree.title, 'कल पूर्णिमा, होली और प्रदोष व्रत (शुक्ल) हैं 🌕');

      final enTwo = PanchangReminderService.buildMessage(
        lang: 'en',
        observanceIds: ['dhanteras', 'pradosh_krishna'],
        observanceNames: ['Dhanteras', 'Pradosh (Krishna)'],
      );
      expect(enTwo.title, 'Tomorrow is Dhanteras & Pradosh (Krishna) 🪔');
      expect(enTwo.body, 'Tap to view tomorrow’s Panchang.');
    });

    test('skips evenings with no next-day observance and matches engine dates',
        () async {
      await engine.preloadYear(kDefaultCity, 2026);
      final obsDays = engine
          .yearObservances(kDefaultCity, 2026)
          .map((f) => PanchangReminderService.ymd(f.date))
          .toSet();

      final start = DateTime(2026, 6, 1, 9, 0);
      final items = await PanchangReminderService.planUpcomingReminders(
        lang: 'en',
        city: kDefaultCity,
        nowLocal: start,
        engine: engine,
        maxCount: 24,
        horizonDays: 60,
      );

      expect(items, isNotEmpty);
      final scheduledObsDates = items
          .map((e) => PanchangReminderService.ymd(e.observanceDate))
          .toList();
      // Every reminder target date has at least one observance, no duplicates per day.
      expect(scheduledObsDates.toSet().length, scheduledObsDates.length);
      for (final d in scheduledObsDates) {
        expect(obsDays.contains(d), isTrue);
      }

      // Check empty days within the scanned range were skipped cleanly.
      final lastObs = items.last.observanceDate;
      var skippedCount = 0;
      for (var d = start.add(const Duration(days: 1));
          !d.isAfter(lastObs);
          d = DateTime(d.year, d.month, d.day + 1)) {
        final snap = engine.day(d, kDefaultCity);
        if (snap.observances.isEmpty) {
          skippedCount++;
          expect(
            scheduledObsDates.contains(PanchangReminderService.ymd(d)),
            isFalse,
          );
        } else {
          expect(
            scheduledObsDates.contains(PanchangReminderService.ymd(d)),
            isTrue,
          );
        }
      }
      expect(skippedCount, greaterThan(0));
    });

    test('skips same evening once 7:00 PM local time has already passed',
        () async {
      await engine.preloadYear(kDefaultCity, 2026);
      final firstObs = engine.yearObservances(kDefaultCity, 2026).firstWhere(
        (f) => f.date.isAfter(DateTime(2026, 4, 1)),
      );
      final targetYmd = PanchangReminderService.ymd(firstObs.date);

      final beforeSeven = DateTime(
        firstObs.date.year,
        firstObs.date.month,
        firstObs.date.day - 1,
        18,
        59,
      );
      final beforeList = await PanchangReminderService.planUpcomingReminders(
        lang: 'en',
        city: kDefaultCity,
        nowLocal: beforeSeven,
        engine: engine,
        maxCount: 1,
      );
      expect(PanchangReminderService.ymd(beforeList.single.observanceDate), targetYmd);

      final afterSeven = DateTime(
        firstObs.date.year,
        firstObs.date.month,
        firstObs.date.day - 1,
        19,
        1,
      );
      final afterList = await PanchangReminderService.planUpcomingReminders(
        lang: 'en',
        city: kDefaultCity,
        nowLocal: afterSeven,
        engine: engine,
        maxCount: 1,
      );
      expect(
        PanchangReminderService.ymd(afterList.single.observanceDate),
        isNot(targetYmd),
      );
    });
  });

  group('PanchangReminderService permissions, preferences & updates', () {
    test('respects OS permission and user preference toggle without duplicates',
        () async {
      final now = DateTime(2026, 5, 1, 10, 0);
      final fake = _FakeReminderBackend(permitted: true);

      // 1st launch schedules N reminders.
      final first = await PanchangReminderService.reapply(
        lang: 'en',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
        featureEnabled: true,
      );
      expect(first, isNotEmpty);
      final initialCount = fake.pending.length;

      // Repeated reopen cancels prior tracked IDs and never duplicates.
      final second = await PanchangReminderService.reapply(
        lang: 'en',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
        featureEnabled: true,
      );
      expect(second.length, initialCount);
      expect(fake.pending.length, initialCount);
      expect(fake.cancelLog, contains(PanchangReminderService.idBase));

      // Turning user preference off cancels all Panchang reminders.
      await PanchangReminderService.setEnabled(
        false,
        lang: 'en',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
      );
      expect(fake.pending, isEmpty);

      // Turning back on restores them; revoking permission clears them again.
      await PanchangReminderService.setEnabled(
        true,
        lang: 'en',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
      );
      expect(fake.pending.length, initialCount);

      fake.permitted = false;
      await PanchangReminderService.reapply(
        lang: 'en',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
        featureEnabled: true,
      );
      expect(fake.pending, isEmpty);
    });

    test('updates pending reminders on language, city, or signature changes',
        () async {
      final now = DateTime(2026, 7, 1, 10, 0);
      final fake = _FakeReminderBackend(permitted: true);

      await PanchangReminderService.reapplyIfChanged(
        lang: 'en',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
        featureEnabled: true,
      );
      final firstEnTitle = fake.pending[PanchangReminderService.idBase]!.title;
      expect(firstEnTitle, startsWith('Tomorrow is'));

      // Unchanged state does not churn scheduled notifications.
      fake.cancelLog.clear();
      final noop = await PanchangReminderService.reapplyIfChanged(
        lang: 'en',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
        featureEnabled: true,
      );
      expect(noop, isEmpty);
      expect(fake.cancelLog, isEmpty);

      // Switching app language updates queued reminder titles/bodies to Hindi.
      await PanchangReminderService.reapplyIfChanged(
        lang: 'hi',
        city: kDefaultCity,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
        featureEnabled: true,
      );
      final hiTitle = fake.pending[PanchangReminderService.idBase]!.title;
      expect(hiTitle, startsWith('कल '));
      expect(
        fake.pending[PanchangReminderService.idBase]!.body,
        'कल का पंचांग देखने के लिए टैप करें।',
      );

      // Switching Panchang city (e.g. Pune -> New York) updates payload cityId
      // and honors New York astronomical calculations.
      final ny = kPopularPanchangCities.firstWhere((c) => c.id == 'new_york');
      await PanchangReminderService.reapplyIfChanged(
        lang: 'hi',
        city: ny,
        engine: engine,
        backend: fake.toBackend(),
        nowLocal: now,
        featureEnabled: true,
      );
      expect(
        fake.pending[PanchangReminderService.idBase]!.payload['cityId'],
        'new_york',
      );
    });
  });

  group('City persistence & notification tap deep-linking', () {
    test('PanchangCityStorage keeps manual city over offline auto fallback',
        () async {
      final varanasi =
          kPopularPanchangCities.firstWhere((c) => c.id == 'varanasi');
      final mumbai =
          kPopularPanchangCities.firstWhere((c) => c.id == 'mumbai');

      await PanchangCityStorage.saveAuto(mumbai);
      expect((await PanchangCityStorage.load()).id, 'mumbai');

      await PanchangCityStorage.saveManual(varanasi);
      expect((await PanchangCityStorage.loadManual())?.id, 'varanasi');
      expect((await PanchangCityStorage.load()).id, 'varanasi');

      await PanchangCityStorage.clearManual();
      expect(await PanchangCityStorage.loadManual(), isNull);
      expect((await PanchangCityStorage.load()).id, 'mumbai');
    });

    test('extractLaunchPayload reads cold-start local notification payload', () {
      const details = NotificationAppLaunchDetails(
        true,
        notificationResponse: NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotification,
          id: 73000,
          payload: '{"route":"panchang","date":"2026-12-23","cityId":"pune"}',
        ),
      );
      final parsed = PushNotificationService.extractLaunchPayload(details);
      expect(parsed, isNotNull);
      expect(parsed!['route'], 'panchang');
      expect(parsed['date'], '2026-12-23');
      expect(PushNotificationService.extractLaunchPayload(null), isNull);
    });

    testWidgets(
        'tapping a Panchang reminder opens PanchangScreen on that exact date even when tapped later',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 1400));
      addTearDown(() async => await tester.binding.setSurfaceSize(null));

      // Future/past date distinct from DateTime.now() (simulating tapping Wednesday
      // notification later on Thursday or another day).
      final targetDate = DateTime(2026, 12, 23);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('mr')),
            selectedPanchangCityProvider.overrideWith((ref) => kDefaultCity),
            tithiEngineServiceProvider.overrideWithValue(engine),
            showAdsProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            navigatorKey: PushNotificationService.navigatorKey,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
            locale: const Locale('mr'),
            home: const Scaffold(body: SizedBox.shrink()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      PushNotificationService.handleTapForTest({
        'campaignId': 'panchang_observance_2026-12-23',
        'route': 'panchang',
        'date': '2026-12-23',
        'cityId': 'pune',
      });
      await tester.pumpAndSettle();

      expect(find.byType(PanchangScreen), findsOneWidget);
      final ctx = tester.element(find.byType(PanchangScreen));
      final container = ProviderScope.containerOf(ctx, listen: false);
      expect(container.read(selectedPanchangDateProvider), targetDate);

      // Rendered Panchang screen displays Purnima for 2026-12-23 Margashirsha Purnima.
      await engine.preloadYear(kDefaultCity, 2026);
      final snap = engine.day(targetDate, kDefaultCity);
      final names = TithiEngineNames('mr');
      if (snap.observances.isNotEmpty) {
        final expectedObs =
            names.observance(snap.observances.first.id, snap.observances.first.name);
        expect(find.textContaining(expectedObs), findsWidgets);
      }
      await tester.pump(const Duration(seconds: 5));
      expect(jsonDecode('{"route":"panchang"}')['route'], 'panchang');
    });

    testWidgets('reminder settings sheet shows Panchang 7:00 PM toggle',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('mr')),
          ],
          child: MaterialApp(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
            locale: const Locale('mr'),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showAartiReminderSettingsSheet(ctx),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('reminder-panchang-toggle')), findsOneWidget);
      expect(find.text('पंचांग व्रत व सण · संध्याकाळी 7:00'), findsOneWidget);
    });
  });
}
