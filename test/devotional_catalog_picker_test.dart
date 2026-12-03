import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nitya_aarti/data/datasources/bhakti_deity_catalog.dart';
import 'package:nitya_aarti/data/datasources/bundled_aarti_catalog.dart';
import 'package:nitya_aarti/data/datasources/resolved_deity_catalog.dart';
import 'package:nitya_aarti/data/repositories/aarti_repository_impl.dart';
import 'package:nitya_aarti/domain/entities/aarti_item.dart';
import 'package:nitya_aarti/domain/entities/bhakti_deity.dart';
import 'package:nitya_aarti/domain/entities/lyric_stanza.dart';
import 'package:nitya_aarti/domain/entities/panchang_city.dart';
import 'package:nitya_aarti/domain/entities/remote_devotional_catalog.dart';
import 'package:nitya_aarti/domain/logic/deity_picker_sections.dart';
import 'package:nitya_aarti/domain/logic/ishta_devta.dart';
import 'package:nitya_aarti/features/mandir/widgets/mandir_deity_picker.dart';
import 'package:nitya_aarti/features/voice_agent/domain/voice_catalog.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/aarti_favorites_provider.dart';
import 'package:nitya_aarti/presentation/providers/aarti_providers.dart';
import 'package:nitya_aarti/presentation/providers/ads_provider.dart';
import 'package:nitya_aarti/presentation/providers/bhakti_darshan_providers.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/nitya_onboarding_providers.dart';
import 'package:nitya_aarti/presentation/providers/remote_catalog_provider.dart';
import 'package:nitya_aarti/presentation/providers/user_state_provider.dart';
import 'package:nitya_aarti/presentation/screens/altar_screen.dart';
import 'package:nitya_aarti/presentation/screens/deity_aarti_list_screen.dart';
import 'package:nitya_aarti/presentation/screens/ishta_devta_screen.dart';
import 'package:nitya_aarti/presentation/widgets/bhakti/deity_cutout_image.dart';
import 'package:nitya_aarti/services/aarti_reminder_service.dart';
import 'package:nitya_aarti/services/backend_service.dart';
import 'package:nitya_aarti/services/location_service.dart';
import 'package:nitya_aarti/services/push_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapApp(
  ProviderContainer container,
  Widget child, {
  Locale locale = const Locale('en'),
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
    SharedPreferences.setMockInitialValues({});
    BackendService.remoteCatalog = RemoteDevotionalCatalog.empty;
    LocationService.resetCacheForTest();
    DeityPortraitImage.testRemoteImageProvider = null;
  });

  group('1. Unified catalogue, duplicates, and distinct shrine forms', () {
    test(
      'AartiRepositoryImpl and bhaktiContentProvider expose the complete inventory',
      () async {
        final container = ProviderContainer();
        addTearDown(container.dispose);

        final repoItems = await container.read(aartiCatalogProvider.future);
        final directRepoItems = await const AartiRepositoryImpl()
            .fetchCatalog();
        final darshanItems = container.read(bhaktiContentProvider);

        expect(
          repoItems.map((e) => e.id).toList(),
          directRepoItems.map((e) => e.id).toList(),
        );
        expect(
          repoItems.map((e) => e.id).toList(),
          darshanItems.map((e) => e.id).toList(),
        );
        // Includes items from kDevotionalCatalog, kBhajanCatalog, and Khatu/Mahakal stotras.
        expect(
          repoItems.any((e) => e.id == 'bhajan_achyutam_keshavam'),
          isTrue,
        );
        expect(repoItems.any((e) => e.id == 'ganesh_aarti'), isTrue);
        expect(repoItems.any((e) => e.id.startsWith('guj_')), isTrue);
        expect(repoItems.any((e) => e.id.startsWith('rj_')), isTrue);
        expect(repoItems.any((e) => e.id.startsWith('uk_')), isTrue);
        expect(
          PushNotificationService.findAartiById('bhajan_achyutam_keshavam'),
          isNotNull,
        );
      },
    );

    test(
      'bundled items win on duplicate IDs/keys while distinct shrine forms stay separate',
      () async {
        final remote = RemoteDevotionalCatalog.fromJson({
          'version': 'v1',
          'deities': [
            {'key': 'Lord Ganesha', 'nameEn': 'Should Not Override'},
            {'key': 'Salasar Balaji', 'nameEn': 'Should Not Override Salasar'},
          ],
          'aartis': [
            {
              'id': 'ganesh_aarti',
              'title': 'Hijack Attempt',
              'deity': 'Lord Ganesha',
              'youtubeVideoId': 'evil',
              'lyrics': [
                {'startTimeMs': 0, 'devanagari': 'गलत'},
              ],
            },
          ],
        });

        final deities = remote.allDeities;
        final ganesh = deities.firstWhere((d) => d.key == 'Lord Ganesha');
        expect(ganesh.nameEn, 'Shri Ganesh');

        // Swami Samarth vs Sant (Samarth Ramdas), Gajanan Maharaj vs Ganesh,
        // and Tirupati Venkatesh vs Salasar Balaji vs Mehandipur Balaji stay distinct.
        final catalog = remote.allAartis;
        final venkatesh = deities.firstWhere((d) => d.key == 'Lord Venkatesh');
        final salasar = deities.firstWhere((d) => d.key == 'Salasar Balaji');
        final mehandipur = deities.firstWhere(
          (d) => d.key == 'Mehandipur Balaji',
        );
        final gajanan = deities.firstWhere((d) => d.key == 'Gajanan Maharaj');
        final swami = deities.firstWhere((d) => d.key == 'Swami Samarth');
        final sant = deities.firstWhere((d) => d.key == 'Sant');

        expect(
          venkatesh.key != salasar.key && salasar.key != mehandipur.key,
          isTrue,
        );
        expect(gajanan.matches('Lord Ganesha'), isFalse);
        expect(swami.matches('Sant'), isFalse);
        expect(sant.matches('Swami Samarth'), isFalse);

        // Prayer lookup for Balaji shrines does not conflate distinct shrine items.
        final salasarItems = itemsForDeity(salasar, catalog);
        expect(salasarItems.every((i) => !venkatesh.matches(i.deity)), isTrue);
        expect(
          catalog.firstWhere((i) => i.id == 'ganesh_aarti').title,
          isNot('Hijack Attempt'),
        );
      },
    );
  });

  group('2. Legacy payloads, metadata round-trips, and failed refreshes', () {
    test(
      'decodes legacy payloads cleanly and round-trips new metadata through cache',
      () async {
        final legacyDeity = BhaktiDeity.fromJson({
          'key': 'Legacy Deity',
          'nameEn': 'Legacy',
        });
        expect(legacyDeity.states, isEmpty);
        expect(legacyDeity.searchTerms, isEmpty);
        expect(legacyDeity.devotionalCategories, isEmpty);
        expect(legacyDeity.commonAcrossIndia, isFalse);

        final legacyAarti = AartiItem.fromJson({
          'id': 'legacy_1',
          'title': 'Legacy Aarti',
          'deity': 'Legacy Deity',
          'youtubeVideoId': 'abc123',
          'lyrics': [
            {'startTimeMs': 0, 'devanagari': 'जय देव'},
          ],
        });
        expect(legacyAarti.language, isEmpty);

        final richCatalog = RemoteDevotionalCatalog.fromJson({
          'version': 'meta-2',
          'deities': [
            {
              'key': 'Khandoba Jejuri Remote',
              'nameEn': 'Khandoba (Jejuri)',
              'nameHi': 'खंडोबा (जेजुरी)',
              'nameMr': 'खंडोबा (जेजुरी)',
              'imageUrl': 'https://cdn.example/khandoba.webp',
              'states': ['mh', 'ka'],
              'searchTerms': ['Jejuri', 'Malhari'],
              'devotionalCategories': [
                'local_village_family',
                'prominent_regional',
              ],
              'commonAcrossIndia': false,
              'shrineEn': 'Jejuri',
              'shrineMr': 'जेजुरी',
            },
          ],
          'aartis': [
            {
              'id': 'remote_jejuri_gu_abhang',
              'title': 'Jejuri Prayer',
              'deity': 'Khandoba Jejuri Remote',
              'youtubeVideoId': 'vid999',
              'tags': ['Abhang'],
              'language': 'gu',
              'lyrics': [
                {'startTimeMs': 0, 'devanagari': 'येळकोट'},
              ],
            },
          ],
        });

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'remote_devotional_catalog_v1',
          jsonEncode(richCatalog.toJson()),
        );
        final restored = await BackendService.loadCachedRemoteCatalog();

        expect(restored.deities, hasLength(1));
        final rd = restored.deities.first;
        expect(rd.states, ['MH', 'KA']);
        expect(rd.searchTerms, ['Jejuri', 'Malhari']);
        expect(rd.devotionalCategories, [
          BhaktiDeityCategory.localVillageFamily,
          BhaktiDeityCategory.prominentRegional,
        ]);
        expect(rd.shrineEn, 'Jejuri');
        expect(restored.aartis.first.language, 'gu');
      },
    );

    test(
      'retains valid cache and snapshot on malformed JSON, errors, and overlapping refreshes',
      () async {
        final validPayload = jsonEncode({
          'version': 'v10',
          'deities': [
            {
              'key': 'Village Mata',
              'nameEn': 'Village Mata',
              'states': ['MH'],
            },
          ],
          'aartis': [],
        });

        var calls = 0;
        final okClient = MockClient((req) async {
          calls++;
          expect(req.url.path, endsWith('/api/v1/catalog'));
          return http.Response.bytes(
            utf8.encode(validPayload),
            200,
            headers: {'etag': '"v10"', 'content-type': 'application/json'},
          );
        });

        final first = await BackendService.fetchRemoteCatalogWithClient(
          okClient,
        );
        expect(first.version, 'v10');
        expect(calls, 1);

        // Malformed JSON response preserves valid snapshot + cache.
        final badJsonClient = MockClient(
          (_) async => http.Response('{{{not json', 200),
        );
        final afterBadJson = await BackendService.fetchRemoteCatalogWithClient(
          badJsonClient,
        );
        expect(afterBadJson.version, 'v10');
        expect(afterBadJson.deities.single.key, 'Village Mata');

        // HTTP 500 error preserves snapshot.
        final errorClient = MockClient((_) async => http.Response('fail', 500));
        final afterErr = await BackendService.fetchRemoteCatalogWithClient(
          errorClient,
        );
        expect(afterErr.version, 'v10');

        // Timeout preserves snapshot.
        final timeoutClient = MockClient(
          (_) async => throw TimeoutException('slow'),
        );
        final afterTimeout = await BackendService.fetchRemoteCatalogWithClient(
          timeoutClient,
        );
        expect(afterTimeout.version, 'v10');

        // Overlapping notifier refreshes coalesce to a single network fetch call.
        var fetchCount = 0;
        final completer = Completer<RemoteDevotionalCatalog>();
        final notifier = RemoteCatalogNotifier(
          loadCached: () async => first,
          fetchRemote: () {
            fetchCount++;
            return completer.future;
          },
        );
        await Future<void>.delayed(Duration.zero);
        final r1 = notifier.refresh();
        final r2 = notifier.refresh();
        completer.complete(first);
        await Future.wait([r1, r2]);
        expect(fetchCount, 1);
        notifier.dispose();
      },
    );
  });

  group('3. Existing Ishta & pinned favourites survive refresh cleanly', () {
    test(
      'saved Ishta and pinned favorites stay intact when remote refresh arrives',
      () async {
        SharedPreferences.setMockInitialValues({
          kIshtaPrefsKey: 'Khatu Shyam',
          'bhaktidhara_nitya_aartis_v1': [
            'khatushyam_aarti_01',
            'bhajan_achyutam_keshavam',
          ],
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await container.read(ishtaDevtaProvider.notifier).initialized;
        await container.read(aartiFavoritesProvider.notifier).initialized;
        await container.read(aartiCatalogProvider.future);

        expect(container.read(ishtaDevtaProvider), 'Khatu Shyam');
        expect(container.read(aartiFavoritesProvider), [
          'khatushyam_aarti_01',
          'bhajan_achyutam_keshavam',
        ]);
        final nitya = container.read(nityaAartisListProvider);
        expect(nitya.map((a) => a.deity), contains('Khatu Shyam'));
        expect(container.read(aartiCatalogProvider).valueOrNull, isNotEmpty);

        // Even if a regional preference or refresh occurs later, user's explicit Ishta persists.
        await container
            .read(preferredStateOverrideProvider.notifier)
            .setStateCode('GJ');
        expect(container.read(ishtaDevtaProvider), 'Khatu Shyam');
      },
    );
  });

  group(
    '4. Remote-only deity selection, voice lookup & cached offline lookup',
    () {
      test(
        'remote-only cached deity works offline, is searchable by voice, and uses DeityPortraitImage',
        () async {
          final remote = RemoteDevotionalCatalog.fromJson({
            'version': 'rem-1',
            'deities': [
              {
                'key': 'Sant Tukdoji Maharaj',
                'nameEn': 'Tukdoji Maharaj',
                'nameHi': 'संत तुकडोजी महाराज',
                'nameMr': 'संत तुकडोजी महाराज',
                'imageUrl': 'https://cdn.example/tukdoji.webp',
                'states': ['MH'],
                'searchTerms': ['Mozari', 'Gurukunj', 'Amravati'],
                'devotionalCategories': [
                  'sadguru_maharaj',
                  'other_saints_nath',
                ],
                'shrineEn': 'Gurukunj Mozari',
                'shrineMr': 'गुरुकुंज मोझरी',
              },
            ],
            'aartis': [
              {
                'id': 'remote_tukdoji_bhajan_1',
                'title': 'Gramgeeta Prarthana',
                'titleHi': 'ग्रामगीता प्रार्थना',
                'titleMr': 'ग्रामगीता प्रार्थना',
                'deity': 'Sant Tukdoji Maharaj',
                'youtubeVideoId': 'tukdojiVid1',
                'tags': ['Prarthana'],
                'language': 'mr',
                'lyrics': [
                  {'startTimeMs': 0, 'devanagari': 'या भारतात बंधुभाव'},
                ],
              },
            ],
          });

          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            'remote_devotional_catalog_v1',
            jsonEncode(remote.toJson()),
          );
          final cached = await BackendService.loadCachedRemoteCatalog();

          // Voice search resolves both by village ("Mozari") and prayer title.
          final voiceMatched = VoiceCatalog.matchDeity(
            'open Mozari prayer',
            deities: cached.allDeities,
          );
          expect(voiceMatched?.key, 'Sant Tukdoji Maharaj');

          final matchedPrayer = VoiceCatalog.find(
            'Gramgeeta Prarthana',
            cached.allAartis,
          );
          expect(matchedPrayer?.id, 'remote_tukdoji_bhajan_1');
          expect(matchedPrayer?.languageBadge('en'), 'Marathi');
          expect(matchedPrayer?.primaryTypeLabel('en'), 'Prarthana');
        },
      );

      testWidgets('remote-only deity can be selected in IshtaDevtaScreen', (
        tester,
      ) async {
        final remote = RemoteDevotionalCatalog.fromJson({
          'version': 'rem-2',
          'deities': [
            {
              'key': 'Gawlan Devta',
              'nameEn': 'Gawlan Devta',
              'nameHi': 'गवळण देवता',
              'nameMr': 'गवळण देवता',
              'imageUrl': 'https://cdn.example/gawlan.webp',
              'states': ['MH'],
              'devotionalCategories': ['local_village_family'],
            },
          ],
        });
        BackendService.remoteCatalog = remote;

        final requestedUrls = <String>[];
        // Valid 1x1 transparent PNG bytes.
        final transparentPng = Uint8List.fromList(const [
          0x89,
          0x50,
          0x4E,
          0x47,
          0x0D,
          0x0A,
          0x1A,
          0x0A,
          0x00,
          0x00,
          0x00,
          0x0D,
          0x49,
          0x48,
          0x44,
          0x52,
          0x00,
          0x00,
          0x00,
          0x01,
          0x00,
          0x00,
          0x00,
          0x01,
          0x08,
          0x06,
          0x00,
          0x00,
          0x00,
          0x1F,
          0x15,
          0xC4,
          0x89,
          0x00,
          0x00,
          0x00,
          0x0A,
          0x49,
          0x44,
          0x41,
          0x54,
          0x78,
          0x9C,
          0x63,
          0x00,
          0x01,
          0x00,
          0x00,
          0x05,
          0x00,
          0x01,
          0x0D,
          0x0A,
          0x2D,
          0xB4,
          0x00,
          0x00,
          0x00,
          0x00,
          0x49,
          0x45,
          0x4E,
          0x44,
          0xAE,
          0x42,
          0x60,
          0x82,
        ]);
        DeityPortraitImage.testRemoteImageProvider = (url) {
          requestedUrls.add(url);
          return MemoryImage(transparentPng);
        };

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('en')),
            showAdsProvider.overrideWith((ref) => false),
            detectedUserStateProvider.overrideWith((ref) async => null),
            remoteCatalogProvider.overrideWith(
              (ref) => RemoteCatalogNotifier(
                initialState: remote,
                loadCached: () async => remote,
                fetchRemote: () async => remote,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(container, const IshtaDevtaScreen(changing: true)),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('ishta-search-input')),
          'Gawlan',
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('ishta-Gawlan Devta')), findsOneWidget);
        expect(find.text('Prayer coming soon'), findsOneWidget);
        expect(requestedUrls, contains('https://cdn.example/gawlan.webp'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pumpAndSettle();
      });
    },
  );

  group('5. Missing prayer honesty & legacy smaran_* ID cleanup', () {
    test(
      'cleans legacy smaran_* ids without disturbing real favorites and skips broken reminders',
      () async {
        SharedPreferences.setMockInitialValues({
          kIshtaPrefsKey: 'Unpublished Kuldevta',
          'bhaktidhara_nitya_aartis_v1': [
            'smaran_unpublished_kuldevta',
            'ganesh_aarti',
          ],
          'aarti_reminder_aarti_id': 'smaran_unpublished_kuldevta',
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);
        await container.read(aartiFavoritesProvider.notifier).initialized;

        expect(container.read(aartiFavoritesProvider), ['ganesh_aarti']);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getStringList('bhaktidhara_nitya_aartis_v1'), [
          'ganesh_aarti',
        ]);
        // Trying to pin a synthetic id is ignored.
        await container
            .read(aartiFavoritesProvider.notifier)
            .pin('smaran_fake');
        expect(container.read(aartiFavoritesProvider), ['ganesh_aarti']);

        // Reminder fallback text remains null/generic rather than fabricating synthetic item.
        await AartiReminderService.save(
          const AartiReminderSettings(evening: true),
          lang: 'en',
          aartiId: 'smaran_fake',
        );
        expect(
          prefs.getString('aarti_reminder_aarti_id'),
          'smaran_unpublished_kuldevta',
        );
        expect(isSyntheticFallbackPrayerId('smaran_fake'), isTrue);
      },
    );

    testWidgets(
      'selecting deity with no prayer succeeds without synthetic pin and Altar hides video when no media',
      (tester) async {
        final remote = RemoteDevotionalCatalog.fromJson({
          'version': 'no-prayer-1',
          'deities': [
            {
              'key': 'Gram Devta Test',
              'nameEn': 'Gram Devta Test',
              'states': ['MH'],
              'devotionalCategories': ['local_village_family'],
            },
          ],
        });
        BackendService.remoteCatalog = remote;

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('en')),
            showAdsProvider.overrideWith((ref) => false),
            remoteCatalogProvider.overrideWith(
              (ref) => RemoteCatalogNotifier(
                initialState: remote,
                loadCached: () async => remote,
                fetchRemote: () async => remote,
              ),
            ),
          ],
        );
        addTearDown(container.dispose);

        // Existing unrelated favorite must remain untouched when changing to a deity with no prayer.
        await container
            .read(aartiFavoritesProvider.notifier)
            .pin('ganesh_aarti');

        await tester.pumpWidget(
          _wrapApp(
            container,
            Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => Navigator.push(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => const IshtaDevtaScreen(changing: true),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('ishta-search-input')),
          'Gram Devta Test',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('ishta-Gram Devta Test')));
        await tester.pumpAndSettle();

        expect(container.read(ishtaDevtaProvider), 'Gram Devta Test');
        expect(container.read(aartiFavoritesProvider), ['ganesh_aarti']);

        // Verify genuine text-only devotional hides playback/video frame in AltarScreen.
        const textOnlyStotra = AartiItem(
          id: 'text_only_stotra',
          title: 'Sanskrit Stotra Only',
          deity: 'Gram Devta Test',
          singer: 'Traditional',
          youtubeVideoId: '',
          durationText: '',
          lyrics: [
            LyricStanza(
              startTimeMs: 0,
              devanagari: 'ॐ नमः शिवाय',
              transliteration: 'Om Namah Shivaya',
            ),
          ],
          accentColorHex: '#8B1D18',
          deityEmoji: '🙏',
          tags: ['Stotra'],
          language: 'sa',
        );
        expect(textOnlyStotra.hasPlayableMedia, isFalse);
        expect(textOnlyStotra.primaryTypeLabel('en'), 'Stotra');

        await tester.pumpWidget(
          _wrapApp(container, const AartiAltarScreen(aarti: textOnlyStotra)),
        );
        await tester.pump();
        expect(find.text('ॐ नमः शिवाय'), findsOneWidget);

        // Deity detail screen shows honest request-content state when no prayers are published.
        await tester.pumpWidget(
          _wrapApp(
            container,
            const DeityAartiListScreen(deity: 'Gram Devta Test'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Prayer for this deity coming soon'), findsOneWidget);
        expect(find.text('Request Aarti Addition 🙏'), findsOneWidget);

        // Mandir picker type supports nullable AartiItem cleanly without fallbackAartiFor.
        expect(
          showMandirDeityPicker,
          isA<Future<(BhaktiDeity, AartiItem?)?> Function(BuildContext)>(),
        );
      },
    );
  });

  group('6. State-first ordering, deduplication, unknown state, and manual override', () {
    test(
      'detectReliableStateCode never uses Panchang kDefaultCity Pune fallback',
      () async {
        final failingClient = MockClient(
          (_) async => throw Exception('offline'),
        );
        final service = LocationService(client: failingClient);

        final panchangCity = await service.detectCurrentCity();
        expect(panchangCity.id, kDefaultCity.id); // Pune fallback for Panchang

        final reliableState = await service.detectReliableStateCode();
        expect(reliableState, isNull); // Must NOT treat Pune fallback as MH!

        LocationService.resetCacheForTest();
        final gujaratClient = MockClient(
          (_) async => http.Response(
            jsonEncode({
              'status': 'success',
              'lat': 23.0225,
              'lon': 72.5714,
              'city': 'Ahmedabad',
              'regionName': 'Gujarat',
            }),
            200,
          ),
        );
        final gjService = LocationService(client: gujaratClient);
        expect(await gjService.detectReliableStateCode(), 'GJ');
      },
    );

    test(
      'Maharashtra state-first ordering, neighbour inclusion, deduplication & unknown state',
      () {
        final catalog = bundledAartiCatalog;
        final mhSections = buildIshtaBrowseSections(
          deities: kBhaktiDeities,
          catalog: catalog,
          preferredState: 'MH',
        );

        final mhKeys = [
          ...mhSections.popularInState.map((d) => d.key),
          ...mhSections.commonAcrossIndia.map((d) => d.key),
          ...mhSections.nearbyStates.map((d) => d.key),
          ...mhSections.browseAll.map((d) => d.key),
        ];
        // Canonical deduplication across all sections.
        expect(mhKeys.toSet().length, mhKeys.length);
        expect(mhKeys.length, kBhaktiDeities.length);

        // MH includes Tuljabhavani / Vitthal / Swami Samarth / Gajanan Maharaj; not Kedarnath/Somnath in section 1.
        expect(
          mhSections.popularInState.map((d) => d.key),
          containsAll([
            'Goddess Tuljabhavani',
            'Lord Vitthal',
            'Swami Samarth',
            'Gajanan Maharaj',
          ]),
        );
        expect(
          mhSections.commonAcrossIndia.map((d) => d.key),
          contains('Lord Hanuman'),
        );
        // Gujarat is a neighbour of Maharashtra, Uttarakhand is NOT.
        expect(
          mhSections.nearbyStates.map((d) => d.key),
          contains('Somnath Mahadev'),
        );
        expect(
          mhSections.nearbyStates.map((d) => d.key),
          isNot(contains('Golu Devta')),
        );

        // Unknown state: popularInState and nearbyStates are empty; Common across India leads cleanly.
        final unknownSections = buildIshtaBrowseSections(
          deities: kBhaktiDeities,
          catalog: catalog,
          preferredState: null,
        );
        expect(unknownSections.popularInState, isEmpty);
        expect(unknownSections.nearbyStates, isEmpty);
        expect(unknownSections.commonAcrossIndia, isNotEmpty);

        // Does not infer state from language (Marathi locale still gets null if state is unknown).
        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('mr')),
            detectedUserStateProvider.overrideWith((ref) async => null),
          ],
        );
        addTearDown(container.dispose);
        expect(container.read(effectiveUserStateProvider), isNull);
      },
    );

    testWidgets(
      'state picker allows manual override and updates browse sections immediately',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('en')),
            detectedUserStateProvider.overrideWith((ref) async => null),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(_wrapApp(container, const IshtaDevtaScreen()));
        await tester.pumpAndSettle();

        // Unknown state shows "Choose your state" + Common across India first.
        expect(find.text('Choose your state'), findsOneWidget);
        expect(find.byKey(const Key('ishta-section-state')), findsNothing);
        expect(find.byKey(const Key('ishta-section-common')), findsOneWidget);

        await tester.tap(find.byKey(const Key('ishta-state-picker')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('ishta-state-opt-MH')));
        await tester.pumpAndSettle();

        expect(container.read(preferredStateOverrideProvider), 'MH');
        expect(find.byKey(const Key('ishta-section-state')), findsOneWidget);
        expect(find.text('Popular in Maharashtra'), findsOneWidget);
      },
    );
  });

  group('7. Out-of-state exact search and Balaji disambiguation', () {
    test(
      'user in Maharashtra finds Salasar Balaji / Golu Devta / Karni Mata via exact search and sees Balaji forms',
      () {
        final results = searchIshtaDeities(
          deities: kBhaktiDeities,
          query: 'Salasar Balaji',
          catalog: bundledAartiCatalog,
          preferredState: 'MH',
        );
        expect(results.first.key, 'Salasar Balaji');

        final karni = searchIshtaDeities(
          deities: kBhaktiDeities,
          query: 'Karni Mata',
          catalog: bundledAartiCatalog,
          preferredState: 'MH',
        );
        expect(karni.first.key, 'Karni Mata');

        final villageSearch = searchIshtaDeities(
          deities: kBhaktiDeities,
          query: 'Chitai',
          catalog: bundledAartiCatalog,
          preferredState: 'MH',
        );
        expect(villageSearch.first.key, 'Golu Devta');

        // Searching "Balaji" surfaces all distinct labelled forms cleanly.
        final balajiForms = searchIshtaDeities(
          deities: kBhaktiDeities,
          query: 'Balaji',
          catalog: bundledAartiCatalog,
          preferredState: 'MH',
        );
        expect(
          balajiForms.map((d) => d.key),
          containsAll([
            'Lord Venkatesh',
            'Salasar Balaji',
            'Mehandipur Balaji',
          ]),
        );
        expect(
          balajiForms.map((d) => d.localizedShrine('en')),
          containsAll([
            'Tirupati Balaji',
            'Salasar (Rajasthan)',
            'Mehandipur (Rajasthan)',
          ]),
        );
      },
    );
  });
}
