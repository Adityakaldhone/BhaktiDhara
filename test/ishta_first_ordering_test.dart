import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/data/datasources/bhakti_deity_catalog.dart';
import 'package:nitya_aarti/data/datasources/bundled_aarti_catalog.dart';
import 'package:nitya_aarti/data/repositories/recent_deities_repository.dart';
import 'package:nitya_aarti/domain/entities/aarti_item.dart';
import 'package:nitya_aarti/domain/entities/bhakti_deity.dart';
import 'package:nitya_aarti/domain/entities/lyric_stanza.dart';
import 'package:nitya_aarti/domain/entities/remote_devotional_catalog.dart';
import 'package:nitya_aarti/domain/logic/deity_picker_sections.dart';
import 'package:nitya_aarti/features/mandir/widgets/mandir_deity_picker.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/aarti_favorites_provider.dart';
import 'package:nitya_aarti/presentation/providers/aarti_providers.dart';
import 'package:nitya_aarti/presentation/providers/ads_provider.dart';
import 'package:nitya_aarti/presentation/providers/bhakti_darshan_providers.dart';
import 'package:nitya_aarti/presentation/providers/deity_affinity_provider.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/nitya_onboarding_providers.dart';
import 'package:nitya_aarti/presentation/providers/remote_catalog_provider.dart';
import 'package:nitya_aarti/presentation/screens/bhajan_screen.dart';
import 'package:nitya_aarti/presentation/screens/ishta_devta_screen.dart';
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

AartiItem _aartiItem({
  required String id,
  required String deity,
  List<String> tags = const ['Aarti'],
  String language = 'hi',
}) => AartiItem(
  id: id,
  title: id,
  titleHi: id,
  titleMr: id,
  deity: deity,
  singer: 'Traditional',
  tags: tags,
  youtubeVideoId: 'vid_$id',
  durationText: '4:00',
  accentColorHex: '#FF6F00',
  deityEmoji: '🙏',
  language: language,
  lyrics: const [
    LyricStanza(
      startTimeMs: 0,
      devanagari: 'जय देव जय देव',
      transliteration: 'Jai Dev Jai Dev',
    ),
  ],
);

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1. Bhakti carousel Ishta-first ordering & acceptance flow', () {
    testWidgets(
      'Hanuman Ishta stays first after opening Shiva, Gajanan Maharaj change resets page & index to 0 and persists across restart',
      (tester) async {
        final container = ProviderContainer(
          overrides: [localeProvider.overrideWith((ref) => const Locale('hi'))],
        );
        addTearDown(container.dispose);

        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Lord Hanuman', source: 'test');

        await tester.pumpWidget(
          _wrapApp(container, const BhajanScreen(), locale: const Locale('hi')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(container.read(bhaktiDeitiesProvider).first.key, 'Lord Hanuman');
        expect(container.read(selectedDeityIndexProvider), 0);

        // Open Shiva -> recent history & temporary pin move Shiva to recents[0],
        // while saved Ishta Hanuman remains index 0 in the carousel.
        await container
            .read(recentDeitiesProvider.notifier)
            .recordDeityOpened('Lord Shiva');
        await tester.pump();

        final afterShiva = container.read(bhaktiDeitiesProvider);
        expect(afterShiva[0].key, 'Lord Hanuman');
        expect(afterShiva[1].key, 'Lord Shiva');
        expect(container.read(recentDeitiesProvider).first, 'Lord Shiva');
        expect(container.read(selectedDeityIndexProvider), 0);

        // Swipe forward in the carousel so page & selectedDeityIndexProvider != 0.
        await tester.tap(find.byIcon(Icons.chevron_right_rounded));
        await tester.pump();
        await tester.pump(const Duration(seconds: 2));
        await tester.pump();
        expect(container.read(selectedDeityIndexProvider), isNot(0));

        // Change Ishta to Gajanan Maharaj: immediately moves to index 0 once,
        // resetting both the visible page and selectedDeityIndexProvider to 0.
        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Gajanan Maharaj', source: 'test');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final afterGajanan = container.read(bhaktiDeitiesProvider);
        expect(afterGajanan.first.key, 'Gajanan Maharaj');
        expect(afterGajanan.where((d) => d.key == 'Gajanan Maharaj').length, 1);
        expect(container.read(selectedDeityIndexProvider), 0);
        // Gajanan Maharaj darshan card is now focused on screen.
        expect(find.text('गजानन महाराज दर्शन'), findsWidgets);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();

        // Simulate app restart with persisted SharedPreferences.
        final cachedRecent =
            await RecentDeitiesRepository.getInitialRecentDeities();
        expect(cachedRecent.first, 'Lord Shiva');

        final restarted = ProviderContainer(
          overrides: [
            initialRecentDeitiesProvider.overrideWithValue(cachedRecent),
          ],
        );
        await restarted.read(ishtaDevtaProvider.notifier).initialized;
        await restarted.read(aartiCatalogProvider.future);

        final restartedDeities = restarted.read(bhaktiDeitiesProvider);
        expect(restartedDeities[0].key, 'Gajanan Maharaj');
        expect(restartedDeities[1].key, 'Lord Shiva');
        expect(
          restartedDeities.where((d) => d.key == 'Gajanan Maharaj').length,
          1,
        );
        restarted.dispose();
        container.dispose();
        await tester.pump();
      },
    );
  });

  group('2. Sacred Collection (filteredCatalogProvider) Ishta-first ordering', () {
    test(
      'on Tuesday leads with Hanuman, then Ishta, Ganesh, and the unpromoted rest',
      () async {
        final catalog = [
          _aartiItem(id: 'ganesh_a1', deity: 'Lord Ganesha'),
          _aartiItem(id: 'shiv_a1', deity: 'Lord Shiva'),
          _aartiItem(id: 'hanuman_a1', deity: 'Lord Hanuman'),
          _aartiItem(id: 'vitthal_a1', deity: 'Lord Vitthal'),
        ];
        final remote = RemoteDevotionalCatalog(
          deitySort: const {'Lord Shiva': 1},
        );

        final container = ProviderContainer(
          overrides: [
            remoteCatalogProvider.overrideWith(
              (ref) => RemoteCatalogNotifier(
                initialState: remote,
                loadCached: () async => remote,
                fetchRemote: () async => remote,
              ),
            ),
            aartiCatalogProvider.overrideWith((ref) async => catalog),
            sacredTopDeitiesProvider.overrideWithValue(const ['Lord Vitthal']),
            // Tuesday 8 Dec 2026, 8:00 AM.
            deityAffinityClockProvider.overrideWithValue(
              () => DateTime(2026, 12, 8, 8),
            ),
          ],
        );
        addTearDown(container.dispose);

        // Wait for catalog load.
        await container.read(aartiCatalogProvider.future);

        // No saved Ishta: Tuesday Hanuman, then Ganesh, then pin (Shiva), then affinity (Vitthal).
        expect(
          container
              .read(filteredCatalogProvider)
              .requireValue
              .map((i) => i.deity)
              .toList(),
          ['Lord Hanuman', 'Lord Ganesha', 'Lord Shiva', 'Lord Vitthal'],
        );
        final favsBefore = List<String>.from(
          container.read(aartiFavoritesProvider),
        );

        // Hanuman is already the Tuesday lead, so a Hanuman Ishta is not repeated.
        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Lord Hanuman', source: 'test');
        expect(
          container
              .read(filteredCatalogProvider)
              .requireValue
              .map((i) => i.deity)
              .toList(),
          ['Lord Hanuman', 'Lord Ganesha', 'Lord Shiva', 'Lord Vitthal'],
        );

        // Shiva Ishta sits after Tuesday's Hanuman and ahead of Ganesh.
        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Lord Shiva', source: 'test');
        expect(
          container
              .read(filteredCatalogProvider)
              .requireValue
              .map((i) => i.deity)
              .toList(),
          ['Lord Hanuman', 'Lord Shiva', 'Lord Ganesha', 'Lord Vitthal'],
        );

        // Does not alter Nitya pins or admin sort map.
        expect(container.read(aartiFavoritesProvider), favsBefore);
        expect(container.read(remoteCatalogProvider).deitySort, {
          'Lord Shiva': 1,
        });
      },
    );

    test(
      'resolves aliases and does not fabricate card when no eligible aarti exists',
      () async {
        final catalog = [
          _aartiItem(id: 'ganesh_a1', deity: 'Lord Ganesha'),
          // Only a stotra (not an eligible aarti) for Sant Balumama
          _aartiItem(
            id: 'balumama_stotra',
            deity: 'Sant Balumama',
            tags: const ['Stotra'],
          ),
          // Item uses deity alias 'Gayatri' (canonical 'Goddess Gayatri')
          _aartiItem(id: 'gayatri_a1', deity: 'Gayatri'),
        ];

        final container = ProviderContainer(
          overrides: [
            aartiCatalogProvider.overrideWith((ref) async => catalog),
            // Sunday: the day's deities are not in this catalog, so Ishta leads.
            deityAffinityClockProvider.overrideWithValue(
              () => DateTime(2026, 12, 6, 12),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(aartiCatalogProvider.future);

        // Saved Ishta using canonical key 'Goddess Gayatri' matches catalog item 'Gayatri'.
        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Goddess Gayatri', source: 'test');
        expect(
          container
              .read(filteredCatalogProvider)
              .requireValue
              .map((i) => i.id)
              .toList(),
          ['gayatri_a1', 'ganesh_a1'],
        );

        // Saved Ishta with NO eligible aarti must not fabricate a card.
        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Sant Balumama', source: 'test');
        expect(
          container
              .read(filteredCatalogProvider)
              .requireValue
              .map((i) => i.id)
              .toList(),
          ['ganesh_a1', 'gayatri_a1'],
        );
      },
    );

    test(
      'filter excluding selected Ishta keeps filtered results unchanged',
      () async {
        final catalog = [
          _aartiItem(id: 'guj_somnath_a1', deity: 'Somnath Mahadev'),
          _aartiItem(id: 'guj_ambaji_a1', deity: 'Ambaji'),
          _aartiItem(id: 'hanuman_a1', deity: 'Lord Hanuman'),
        ];

        final container = ProviderContainer(
          overrides: [
            aartiCatalogProvider.overrideWith((ref) async => catalog),
          ],
        );
        addTearDown(container.dispose);
        await container.read(aartiCatalogProvider.future);

        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Lord Hanuman', source: 'test');
        container.read(selectedRegionProvider.notifier).state =
            AartiRegion.gujarat;

        expect(
          container
              .read(filteredCatalogProvider)
              .requireValue
              .map((i) => i.id)
              .toList(),
          ['guj_somnath_a1', 'guj_ambaji_a1'],
        );
      },
    );
  });

  group('3. Remote-only, missing/no saved Ishta & picker search relevance', () {
    test(
      'supports remote-only Ishta and safely handles missing or unset key',
      () async {
        const remoteDeity = BhaktiDeity(
          key: 'Remote Gram Devi',
          nameEn: 'Remote Gram Devi',
          nameHi: 'ग्राम देवी',
          nameMr: 'ग्राम देवी',
          imageAsset: '',
          imageUrl: 'https://example.com/gram.png',
        );
        final remoteAarti = _aartiItem(
          id: 'remote_gram_aarti',
          deity: 'Remote Gram Devi',
        );
        final baselineAarti = _aartiItem(
          id: 'ganesh_a1',
          deity: 'Lord Ganesha',
        );
        final remoteCatalog = RemoteDevotionalCatalog(
          deities: const [remoteDeity],
          aartis: [remoteAarti],
        );

        final container = ProviderContainer(
          overrides: [
            remoteCatalogProvider.overrideWith(
              (ref) => RemoteCatalogNotifier(
                initialState: remoteCatalog,
                loadCached: () async => remoteCatalog,
                fetchRemote: () async => remoteCatalog,
              ),
            ),
            aartiCatalogProvider.overrideWith(
              (ref) async => [baselineAarti, remoteAarti],
            ),
            deityAffinityClockProvider.overrideWithValue(
              () => DateTime(2026, 12, 6, 12),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(aartiCatalogProvider.future);

        // No saved Ishta -> baseline order preserved.
        expect(
          container.read(filteredCatalogProvider).requireValue.first.id,
          'ganesh_a1',
        );
        expect(container.read(bhaktiDeitiesProvider).first.key, 'Lord Ganesha');

        // Missing saved key -> baseline order preserved cleanly.
        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Deleted Missing Deity', source: 'test');
        expect(
          container.read(filteredCatalogProvider).requireValue.first.id,
          'ganesh_a1',
        );
        expect(container.read(bhaktiDeitiesProvider).first.key, 'Lord Ganesha');

        // Remote-only Ishta -> index 0 in carousel, Sacred Collection & picker sections.
        await container
            .read(ishtaDevtaProvider.notifier)
            .select('Remote Gram Devi', source: 'test');
        expect(
          container.read(bhaktiDeitiesProvider).first.key,
          'Remote Gram Devi',
        );
        expect(
          container.read(filteredCatalogProvider).requireValue.first.id,
          'remote_gram_aarti',
        );
        final sections = buildIshtaBrowseSections(
          deities: container.read(allBhaktiDeitiesProvider),
          catalog: [baselineAarti, remoteAarti],
          preferredState: 'MH',
          savedIshtaKey: 'Remote Gram Devi',
          prioritizeSavedIshta: true,
        );
        expect(sections.savedIshta?.key, 'Remote Gram Devi');
      },
    );

    testWidgets(
      'Ishta and Mandir pickers keep search relevance intact when searching सालासर बालाजी',
      (tester) async {
        final baseHanuman = kBhaktiDeities.firstWhere(
          (d) => d.key == 'Lord Hanuman',
        );
        final hanumanWithAlias = BhaktiDeity(
          key: baseHanuman.key,
          aliases: const ['बालाजी'],
          nameEn: baseHanuman.nameEn,
          nameHi: baseHanuman.nameHi,
          nameMr: baseHanuman.nameMr,
          imageAsset: baseHanuman.imageAsset,
          imageUrl: baseHanuman.imageUrl,
          sortOrder: baseHanuman.sortOrder,
          states: baseHanuman.states,
          searchTerms: baseHanuman.searchTerms,
          devotionalCategories: baseHanuman.devotionalCategories,
          commonAcrossIndia: baseHanuman.commonAcrossIndia,
          shrineEn: baseHanuman.shrineEn,
          shrineHi: baseHanuman.shrineHi,
          shrineMr: baseHanuman.shrineMr,
        );
        final deities = <BhaktiDeity>[
          hanumanWithAlias,
          ...kBhaktiDeities.where((d) => d.key != 'Lord Hanuman'),
        ];

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
            allBhaktiDeitiesProvider.overrideWithValue(deities),
            aartiCatalogProvider.overrideWith(
              (ref) async => bundledAartiCatalog,
            ),
            ishtaDevtaProvider.overrideWith(
              (ref) => IshtaDevtaNotifier()..select('Lord Hanuman'),
            ),
          ],
        );
        addTearDown(container.dispose);

        // Unit search check: exact Salasar Balaji beats saved Ishta Hanuman.
        final results = searchIshtaDeities(
          deities: deities,
          query: 'सालासर बालाजी',
          catalog: bundledAartiCatalog,
          savedIshtaKey: 'Lord Hanuman',
        );
        expect(results.first.key, 'Salasar Balaji');

        // IshtaDevtaScreen search check.
        await tester.pumpWidget(
          _wrapApp(
            container,
            const IshtaDevtaScreen(),
            locale: const Locale('hi'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('ishta-search-input')),
          'सालासर बालाजी',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('ishta-Salasar Balaji')), findsOneWidget);

        // MandirDeityPicker check: normal browse puts Hanuman first; search puts Salasar Balaji first.
        await tester.pumpWidget(
          _wrapApp(
            container,
            Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showMandirDeityPicker(context),
                  child: const Text('Open Picker'),
                ),
              ),
            ),
            locale: const Locale('hi'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();

        // Saved Ishta Hanuman appears at index 0 in normal browse mode.
        final hanumanRect = tester.getTopLeft(
          find.byKey(const Key('mandir-deity-Lord Hanuman')),
        );
        final ganeshaRect = tester.getTopLeft(
          find.byKey(const Key('mandir-deity-Lord Ganesha')),
        );
        expect(hanumanRect.dx, lessThan(ganeshaRect.dx));

        await tester.enterText(find.byType(TextField).last, 'सालासर बालाजी');
        await tester.pumpAndSettle();
        final salasarFinder = find.byKey(
          const Key('mandir-deity-Salasar Balaji'),
        );
        expect(salasarFinder, findsOneWidget);
        final hanumanInSearch = find.byKey(
          const Key('mandir-deity-Lord Hanuman'),
        );
        if (hanumanInSearch.evaluate().isNotEmpty) {
          expect(
            tester.getTopLeft(salasarFinder).dx,
            lessThan(tester.getTopLeft(hanumanInSearch).dx),
          );
        }

        Navigator.of(tester.element(salasarFinder)).pop();
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      },
    );
  });
}
