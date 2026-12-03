import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/data/datasources/bhakti_deity_catalog.dart';
import 'package:nitya_aarti/data/datasources/bundled_aarti_catalog.dart';
import 'package:nitya_aarti/data/datasources/bundled_song_discovery_catalog.dart';
import 'package:nitya_aarti/data/datasources/ganesha_songs_catalog.dart';
import 'package:nitya_aarti/domain/entities/aarti_item.dart';
import 'package:nitya_aarti/domain/entities/lyric_stanza.dart';
import 'package:nitya_aarti/domain/logic/deity_picker_sections.dart';
import 'package:nitya_aarti/domain/logic/ishta_devta.dart';
import 'package:nitya_aarti/features/mandir/widgets/mandir_deity_picker.dart';
import 'package:nitya_aarti/features/voice_agent/domain/voice_catalog.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/aarti_providers.dart';
import 'package:nitya_aarti/presentation/providers/ads_provider.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/screens/altar_screen.dart';
import 'package:nitya_aarti/presentation/screens/deity_aarti_list_screen.dart';
import 'package:nitya_aarti/presentation/screens/ganesha_songs_screen.dart';
import 'package:nitya_aarti/presentation/screens/ishta_devta_screen.dart';
import 'package:nitya_aarti/presentation/screens/request_deity_aarti_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapApp(
  ProviderContainer container,
  Widget child, {
  Locale locale = const Locale('hi'),
}) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
      home: child,
    ),
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'app_language': 'hi'});
  });

  group('Hindi catalog audit metadata & integrity', () {
    test('catalog has unique IDs and bridged songs add no duplicate video IDs', () {
      final ids = bundledAartiCatalog.map((e) => e.id).toList();
      expect(ids.toSet().length, ids.length);

      final bridgedIds = buildBundledSongDiscoveryCatalog(
        const <AartiItem>[],
      ).map((e) => e.id).toSet();
      expect(bridgedIds.contains('ganesha_yt_20'), isTrue);
      expect(bridgedIds.contains('rama_yt_119'), isTrue);
      expect(bridgedIds.contains('vitthal_yt_50'), isTrue);
    });

    test('mistagged records are fixed accurately while keeping IDs', () {
      final ganeshAarti = bundledAartiCatalog.firstWhere(
        (i) => i.id == 'ganesh_aarti',
      );
      expect(ganeshAarti.tags, ['Aarti']);

      final durgaAarti = bundledAartiCatalog.firstWhere(
        (i) => i.id == 'durga_aarti',
      );
      expect(durgaAarti.tags, ['Aarti']);

      final oKanha = bundledAartiCatalog.firstWhere(
        (i) => i.id == 'krishna_o_kanha_ab_toh_murli',
      );
      expect(oKanha.isAarti, isFalse);
      expect(oKanha.tags, ['Bhajan', 'Kirtan']);

      final harHarShambhu = bundledAartiCatalog.firstWhere(
        (i) => i.id == 'bhajan_har_har_shambhu',
      );
      expect(harHarShambhu.language, 'sa');

      for (final id in const [
        'ganesha_yt_16',
        'ganesha_yt_20',
        'ganesha_yt_21',
      ]) {
        final song = kGaneshaSongsCatalog.firstWhere((s) => s.id == id);
        expect(song.category, 'Bhajan');
      }
      expect(GaneshaSongsScreen.categories, contains('Bhajan'));
    });

    test('Hanuman defaults, explicit pin, and Ishta-first ordering hold', () {
      final hanuman = ishtaOrDefault('Lord Hanuman');
      expect(
        resolveDefaultPrayerFor(
          hanuman,
          bundledAartiCatalog,
          preferredLanguage: 'hi',
        ).resolvedPrayer?.id,
        'aarti_hanuman_lala_ki',
      );
      expect(
        resolveDefaultPrayerFor(
          hanuman,
          bundledAartiCatalog,
          preferredLanguage: 'mr',
        ).resolvedPrayer?.id,
        'hanuman_satrane',
      );
      expect(
        resolveDefaultPrayerFor(
          hanuman,
          bundledAartiCatalog,
          preferredLanguage: 'hi',
          savedPrayerIds: const ['hanuman_satrane'],
        ).resolvedPrayer?.id,
        'hanuman_satrane',
      );
    });

    test(
      'verified recording languages unlock Hindi Ram/Ganesh/Shiva/Hanuman/Khatu journeys',
      () {
        final rama = bundledAartiCatalog.firstWhere((a) => a.id == 'rama_yt_119');
        expect(rama.language, 'hi');
        expect(rama.isAarti, isTrue);
        expect(rama.lyrics, isEmpty);
        expect(rama.hasPlayableMedia, isTrue);

        final ganeshBhajan = bundledAartiCatalog.firstWhere(
          (a) => a.id == 'ganesha_yt_20',
        );
        expect(ganeshBhajan.language, 'hi');
        expect(ganeshBhajan.tags, contains('Bhajan'));
        expect(ganeshBhajan.lyrics, isEmpty);
        expect(ganeshBhajan.hasPlayableMedia, isTrue);

        final shivaBhajan = bundledAartiCatalog.firstWhere(
          (a) => a.id == 'shiva_yt_17',
        );
        expect(shivaBhajan.language, 'hi');
        expect(shivaBhajan.tags, contains('Bhajan'));
        expect(shivaBhajan.isAarti, isFalse);
        expect(shivaBhajan.lyrics, isEmpty);
        expect(shivaBhajan.hasPlayableMedia, isTrue);
        expect(shivaBhajan.youtubeVideoId, 'w7HbgKcQS_w');

        final hanumanBhajan = bundledAartiCatalog.firstWhere(
          (a) => a.id == 'hanuman_yt_13',
        );
        expect(hanumanBhajan.language, 'hi');
        expect(hanumanBhajan.tags, contains('Bhajan'));
        expect(hanumanBhajan.isAarti, isFalse);
        expect(hanumanBhajan.lyrics, isEmpty);
        expect(hanumanBhajan.hasPlayableMedia, isTrue);
        expect(hanumanBhajan.youtubeVideoId, '7NW9j0TgCx8');

        final khatuBhajan = bundledAartiCatalog.firstWhere(
          (a) => a.id == 'khatushyam_yt_01',
        );
        expect(khatuBhajan.language, 'hi');
        expect(khatuBhajan.tags, contains('Bhajan'));
        expect(khatuBhajan.isAarti, isFalse);
        expect(khatuBhajan.lyrics, isEmpty);
        expect(khatuBhajan.hasPlayableMedia, isTrue);
        expect(khatuBhajan.youtubeVideoId, 'olu0ayE7-h8');

        final ramDefault = resolveDefaultPrayerFor(
          ishtaOrDefault('Lord Rama'),
          bundledAartiCatalog,
          preferredLanguage: 'hi',
        );
        expect(ramDefault.resolvedPrayer?.id, 'rama_yt_119');
        expect(ramDefault.needsLanguageChoice, isFalse);

        // Saved pin still wins over the new Hindi default.
        expect(
          resolveDefaultPrayerFor(
            ishtaOrDefault('Lord Rama'),
            bundledAartiCatalog,
            preferredLanguage: 'hi',
            savedPrayerIds: const ['rama_utkat_sadhuni'],
          ).resolvedPrayer?.id,
          'rama_utkat_sadhuni',
        );

        final khatuDefault = resolveDefaultPrayerFor(
          ishtaOrDefault('Khatu Shyam'),
          bundledAartiCatalog,
          preferredLanguage: 'hi',
        );
        expect(khatuDefault.resolvedPrayer?.id, 'khatushyam_aarti_01');
        expect(
          resolveDefaultPrayerFor(
            ishtaOrDefault('Khatu Shyam'),
            bundledAartiCatalog,
            preferredLanguage: 'hi',
            savedPrayerIds: const ['khatushyam_aarti_02'],
          ).resolvedPrayer?.id,
          'khatushyam_aarti_02',
        );

        List<String> hiBhajanIds(String deity) => bundledAartiCatalog
            .where(
              (a) =>
                  a.deity == deity &&
                  a.language.trim().toLowerCase() == 'hi' &&
                  a.tags.any((t) => t.toLowerCase() == 'bhajan'),
            )
            .map((a) => a.id)
            .toList();

        expect(hiBhajanIds('Lord Ganesha'), ['ganesha_yt_20']);
        expect(hiBhajanIds('Lord Shiva'), ['shiva_yt_17']);
        expect(hiBhajanIds('Lord Hanuman'), ['hanuman_yt_13']);
        expect(hiBhajanIds('Khatu Shyam'), ['khatushyam_yt_01']);
      },
    );
  });

  group('Priority Journey 1: Hindi user searches श्री राम -> Ram Aarti', () {
    test('search helpers resolve श्री राम across pickers, voice, and search', () async {
      final matches = searchIshtaDeities(
        deities: kBhaktiDeities,
        query: 'श्री राम',
      );
      expect(matches.map((d) => d.key), contains('Lord Rama'));
      expect(VoiceCatalog.matchDeity('श्री राम')?.key, 'Lord Rama');

      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(aartiCatalogProvider.future);
      container.read(searchQueryProvider.notifier).state = 'श्री राम';
      final results = container.read(filteredCatalogProvider).requireValue;
      expect(
        results.any((a) => a.id == 'rama_yt_119' && a.isAarti && a.language == 'hi'),
        isTrue,
      );
    });

    testWidgets(
      'Ishta & Mandir search find श्री राम and DeityAartiList exposes Ram Aarti with सुनें',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(container, const IshtaDevtaScreen()),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('ishta-search-input')),
          'श्री राम',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ishta-Lord Rama')), findsOneWidget);

        BuildContext? pickerCtx;
        await tester.pumpWidget(
          _wrapApp(
            container,
            Scaffold(
              body: Builder(
                builder: (ctx) {
                  pickerCtx = ctx;
                  return ElevatedButton(
                    onPressed: () => showMandirDeityPicker(ctx),
                    child: const Text('Pick'),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, 'श्री राम');
        await tester.pumpAndSettle();
        expect(find.text('प्रभु श्रीराम'), findsWidgets);
        Navigator.of(pickerCtx!).pop();
        await tester.pumpAndSettle();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              key: ValueKey('rama-list-app'),
              locale: Locale('hi'),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
              home: DeityAartiListScreen(deity: 'Lord Rama'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'कीजे');
        await tester.pumpAndSettle();

        expect(find.text('आरती कीजे राम की'), findsOneWidget);
        expect(find.text('सुनें'), findsOneWidget);
        expect(find.text('केवल सुनें'), findsOneWidget);
        expect(find.text('पढ़ें'), findsNothing);

        await tester.tap(find.text('आरती कीजे राम की'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(AartiAltarScreen), findsOneWidget);
        expect(
          find.byKey(const Key('altar-request-lyrics-btn')),
          findsOneWidget,
        );

        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  });

  group('Priority Journey 2: Hindi user searches गणपति -> Ganesh Bhajan', () {
    test('search helpers resolve गणपति and बजरंगबली cleanly', () async {
      expect(
        searchIshtaDeities(
          deities: kBhaktiDeities,
          query: 'गणपति',
        ).map((d) => d.key),
        contains('Lord Ganesha'),
      );
      expect(VoiceCatalog.matchDeity('गणपति')?.key, 'Lord Ganesha');
      expect(VoiceCatalog.matchDeity('बजरंगबली')?.key, 'Lord Hanuman');

      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(aartiCatalogProvider.future);
      container.read(searchQueryProvider.notifier).state = 'गणपति';
      final results = container.read(filteredCatalogProvider).requireValue;
      expect(results.any((a) => a.id == 'ganesha_yt_20'), isTrue);
      expect(results.any((a) => a.id == 'ganesh_jai_ganesh_deva'), isTrue);
    });

    testWidgets(
      'DeityAartiList for Lord Ganesha exposes retagged Hindi Ganesh Bhajan ganesha_yt_20',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(container, const IshtaDevtaScreen()),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('ishta-search-input')),
          'गणपति',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ishta-Lord Ganesha')), findsOneWidget);

        await tester.pumpWidget(
          _wrapApp(
            container,
            const DeityAartiListScreen(deity: 'Lord Ganesha'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'जगवंदन');
        await tester.pumpAndSettle();
        expect(find.text('गाईये गणपति जगवंदन'), findsOneWidget);
        expect(find.text('भजन'), findsOneWidget);
        expect(find.text('सुनें'), findsOneWidget);
        expect(find.text('केवल सुनें'), findsOneWidget);
        expect(find.text('पढ़ें'), findsNothing);

        final catalog = await container.read(aartiCatalogProvider.future);
        final exposed = catalog.where(
          (a) =>
              a.deity == 'Lord Ganesha' &&
              a.language == 'hi' &&
              a.tags.any((t) => t.toLowerCase() == 'bhajan'),
        );
        expect(exposed.map((a) => a.id), ['ganesha_yt_20']);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });

  group('Priority Journey 3: Hindi user searches महादेव -> Shiva Bhajan', () {
    test('search helpers resolve महादेव and catalogue exposes one Hindi Shiva bhajan', () {
      expect(
        searchIshtaDeities(
          deities: kBhaktiDeities,
          query: 'महादेव',
        ).map((d) => d.key),
        contains('Lord Shiva'),
      );
      expect(VoiceCatalog.matchDeity('महादेव')?.key, 'Lord Shiva');

      final hiBhajans = bundledAartiCatalog
          .where(
            (a) =>
                a.deity == 'Lord Shiva' &&
                a.language == 'hi' &&
                a.tags.any((t) => t.toLowerCase() == 'bhajan'),
          )
          .toList();
      expect(hiBhajans.map((a) => a.id), ['shiva_yt_17']);
      expect(hiBhajans.single.titleHi, 'शिव शंकर को जिसने पूजा');
      expect(hiBhajans.single.youtubeVideoId, 'w7HbgKcQS_w');
    });

    testWidgets(
      'DeityAartiList for Lord Shiva भजन exposes Hindi shiva_yt_17 with सुनें',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(container, const IshtaDevtaScreen()),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('ishta-search-input')),
          'महादेव',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ishta-Lord Shiva')), findsOneWidget);

        await tester.pumpWidget(
          _wrapApp(
            container,
            const DeityAartiListScreen(deity: 'Lord Shiva'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'भजन');
        await tester.pumpAndSettle();

        final shivaTitle = find.text('शिव शंकर को जिसने पूजा');
        await tester.scrollUntilVisible(
          shivaTitle,
          400,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        expect(shivaTitle, findsOneWidget);
        expect(find.text('भजन'), findsWidgets);
        expect(find.text('सुनें'), findsWidgets);
        expect(find.text('केवल सुनें'), findsWidgets);

        final catalog = await container.read(aartiCatalogProvider.future);
        final exposed = catalog.where(
          (a) =>
              a.deity == 'Lord Shiva' &&
              a.language == 'hi' &&
              a.tags.any((t) => t.toLowerCase() == 'bhajan'),
        );
        expect(exposed.map((a) => a.id), ['shiva_yt_17']);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });

  group('Priority Journey 4: Hindi user searches बजरंगबली -> Hanuman Bhajan', () {
    test(
      'search helpers resolve बजरंगबली and catalogue exposes one Hindi Hanuman bhajan',
      () {
        expect(
          searchIshtaDeities(
            deities: kBhaktiDeities,
            query: 'बजरंगबली',
          ).map((d) => d.key),
          contains('Lord Hanuman'),
        );
        expect(VoiceCatalog.matchDeity('बजरंगबली')?.key, 'Lord Hanuman');

        final hiBhajans = bundledAartiCatalog
            .where(
              (a) =>
                  a.deity == 'Lord Hanuman' &&
                  a.language == 'hi' &&
                  a.tags.any((t) => t.toLowerCase() == 'bhajan'),
            )
            .toList();
        expect(hiBhajans.map((a) => a.id), ['hanuman_yt_13']);
        expect(hiBhajans.single.titleHi, 'मंगलमूर्ति मारुति नंदन');
        expect(hiBhajans.single.youtubeVideoId, '7NW9j0TgCx8');

        // Adding a Hindi bhajan must not disturb Hanuman aarti defaults.
        final hanuman = ishtaOrDefault('Lord Hanuman');
        expect(
          resolveDefaultPrayerFor(
            hanuman,
            bundledAartiCatalog,
            preferredLanguage: 'hi',
          ).resolvedPrayer?.id,
          'aarti_hanuman_lala_ki',
        );
        expect(
          resolveDefaultPrayerFor(
            hanuman,
            bundledAartiCatalog,
            preferredLanguage: 'mr',
          ).resolvedPrayer?.id,
          'hanuman_satrane',
        );
      },
    );

    testWidgets(
      'DeityAartiList for Lord Hanuman भजन exposes Hindi hanuman_yt_13 with सुनें',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(container, const IshtaDevtaScreen()),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('ishta-search-input')),
          'बजरंगबली',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ishta-Lord Hanuman')), findsOneWidget);

        await tester.pumpWidget(
          _wrapApp(
            container,
            const DeityAartiListScreen(deity: 'Lord Hanuman'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'भजन');
        await tester.pumpAndSettle();

        final hanumanTitle = find.text('मंगलमूर्ति मारुति नंदन');
        await tester.scrollUntilVisible(
          hanumanTitle,
          400,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        expect(hanumanTitle, findsOneWidget);
        expect(find.text('भजन'), findsWidgets);
        expect(find.text('सुनें'), findsWidgets);
        expect(find.text('केवल सुनें'), findsWidgets);

        final catalog = await container.read(aartiCatalogProvider.future);
        final exposed = catalog.where(
          (a) =>
              a.deity == 'Lord Hanuman' &&
              a.language == 'hi' &&
              a.tags.any((t) => t.toLowerCase() == 'bhajan'),
        );
        expect(exposed.map((a) => a.id), ['hanuman_yt_13']);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });

  group('Priority Journey 5: Hindi user searches खाटू श्याम जी -> Khatu Bhajan', () {
    test('search phrases resolve Khatu Shyam and catalogue exposes one Hindi bhajan', () {
      for (final q in const [
        'खाटू श्याम जी',
        'खाटू श्याम',
        'Khatu Shyam Ji',
      ]) {
        expect(
          searchIshtaDeities(deities: kBhaktiDeities, query: q).map((d) => d.key),
          contains('Khatu Shyam'),
          reason: 'ishta search failed for "$q"',
        );
      }
      expect(VoiceCatalog.matchDeity('खाटू श्याम')?.key, 'Khatu Shyam');
      expect(VoiceCatalog.matchDeity('खाटू श्याम जी')?.key, 'Khatu Shyam');

      final hiBhajans = bundledAartiCatalog
          .where(
            (a) =>
                a.deity == 'Khatu Shyam' &&
                a.language == 'hi' &&
                a.tags.any((t) => t.toLowerCase() == 'bhajan'),
          )
          .toList();
      expect(hiBhajans.map((a) => a.id), ['khatushyam_yt_01']);
      expect(hiBhajans.single.titleHi, 'तीन बाण के धारी');
      expect(hiBhajans.single.youtubeVideoId, 'olu0ayE7-h8');

      final bhajanFilterOrder = bundledAartiCatalog
          .where(
            (a) =>
                a.deity == 'Khatu Shyam' &&
                a.tags.any((t) => t.toLowerCase() == 'bhajan'),
          )
          .map((a) => a.id)
          .toList();
      expect(bhajanFilterOrder.first, 'khatushyam_yt_01');

      expect(
        resolveDefaultPrayerFor(
          ishtaOrDefault('Khatu Shyam'),
          bundledAartiCatalog,
          preferredLanguage: 'hi',
        ).resolvedPrayer?.id,
        'khatushyam_aarti_01',
      );
    });

    testWidgets(
      'DeityAartiList भजन shows Hindi khatushyam_yt_01 with सुनें before scrolling',
      (tester) async {
        // Typical mid-range Android phone logical viewport (~6.1").
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3.0; // => 360 x 800 logical
        addTearDown(tester.view.reset);

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(container, const IshtaDevtaScreen()),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('ishta-search-input')),
          'खाटू श्याम जी',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ishta-Khatu Shyam')), findsOneWidget);

        await tester.pumpWidget(
          _wrapApp(
            container,
            const DeityAartiListScreen(deity: 'Khatu Shyam'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'भजन');
        await tester.pumpAndSettle();

        final title = find.text('तीन बाण के धारी');
        // First assert without any scroll — proves first-viewport visibility.
        expect(title, findsOneWidget);
        expect(find.text('तीन बाण के धारी').hitTestable(), findsOneWidget);

        final titleTop = tester.getTopLeft(title).dy;
        final viewportHeight = tester.view.physicalSize.height /
            tester.view.devicePixelRatio;
        expect(
          titleTop,
          lessThan(viewportHeight),
          reason:
              'Hindi Khatu bhajan title top=$titleTop should be inside '
              'viewport height=$viewportHeight without scrolling',
        );
        // Position 0 in भजन-filtered list: title should sit in the upper half
        // after header + search (~200–280 logical px).
        expect(titleTop, lessThan(viewportHeight * 0.55));

        expect(find.text('भजन'), findsWidgets);
        expect(find.text('सुनें'), findsWidgets);
        expect(find.text('केवल सुनें'), findsWidgets);

        final catalog = await container.read(aartiCatalogProvider.future);
        final exposed = catalog.where(
          (a) =>
              a.deity == 'Khatu Shyam' &&
              a.language == 'hi' &&
              a.tags.any((t) => t.toLowerCase() == 'bhajan'),
        );
        expect(exposed.map((a) => a.id), ['khatushyam_yt_01']);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });

  group('Action labels & request form pre-fill', () {
    testWidgets(
      'Lyrics-only prayer shows पढ़ें while missing-prayer footer pre-fills deity and kind',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        const lyricsOnly = AartiItem(
          id: 'tulja_lyrics_only_test',
          language: 'mr',
          title: 'Tulja Lyrics Only',
          titleHi: 'तुलजा केवल पाठ',
          titleMr: 'तुळजा केवळ वाचन',
          deity: 'Goddess Tuljabhavani',
          singer: 'Traditional',
          tags: ['Aarti'],
          youtubeVideoId: '',
          durationText: '3:00',
          accentColorHex: '#8B1D18',
          deityEmoji: '🙏',
          lyrics: [
            LyricStanza(
              startTimeMs: 0,
              devanagari: 'जय जय अंबे',
              transliteration: 'Jai Jai Ambe',
            ),
          ],
        );

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
            aartiCatalogProvider.overrideWith(
              (ref) async => [...bundledAartiCatalog, lyricsOnly],
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(
            container,
            const DeityAartiListScreen(deity: 'Goddess Tuljabhavani'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('तुलजा केवल पाठ'), findsOneWidget);
        expect(find.text('पढ़ें'), findsOneWidget);

        await tester.tap(find.byKey(const Key('aarti-list-request-card')));
        await tester.pumpAndSettle();

        expect(find.byType(RequestDeityAartiScreen), findsOneWidget);
        final field = tester.widget<TextField>(
          find.byKey(const Key('dedicated-request-name-input')),
        );
        expect(field.controller!.text, contains('माँ तुलजा भवानी'));
        expect(field.controller!.text, contains('आरती'));

        final chip = tester.widget<ChoiceChip>(
          find.byKey(const Key('request-kind-aarti')),
        );
        expect(chip.selected, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });
}
