import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/testing.dart';
import 'package:nitya_aarti/data/datasources/bundled_aarti_catalog.dart';
import 'package:nitya_aarti/domain/entities/aarti_item.dart';
import 'package:nitya_aarti/domain/entities/bhakti_deity.dart';
import 'package:nitya_aarti/domain/entities/lyric_stanza.dart';
import 'package:nitya_aarti/domain/logic/ishta_devta.dart';
import 'package:nitya_aarti/features/mandir/screens/real_garbhagriha_screen.dart';
import 'package:nitya_aarti/features/mandir/widgets/mandir_aarti_session.dart';
import 'package:nitya_aarti/features/mandir/widgets/mandir_deity_picker.dart';
import 'package:nitya_aarti/features/voice_agent/data/voice_agent_service.dart';
import 'package:nitya_aarti/features/voice_agent/domain/voice_catalog.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/aarti_favorites_provider.dart';
import 'package:nitya_aarti/presentation/providers/aarti_providers.dart';
import 'package:nitya_aarti/presentation/providers/ads_provider.dart';
import 'package:nitya_aarti/presentation/providers/akhand_diya_provider.dart';
import 'package:nitya_aarti/presentation/providers/bhakti_darshan_providers.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/providers/nitya_onboarding_providers.dart';
import 'package:nitya_aarti/presentation/screens/dashboard_screen.dart';
import 'package:nitya_aarti/presentation/screens/deity_aarti_list_screen.dart';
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

const _customDeity = BhaktiDeity(
  key: 'Gram Devta Test',
  nameEn: 'Gram Devta',
  nameHi: 'ग्राम देवता',
  nameMr: 'ग्राम दैवत',
  imageAsset: 'assets/bhakti/ganesh.webp',
  states: ['MH'],
);

const _missingLangItem = AartiItem(
  id: 'gram_devta_unknown_lang',
  title: 'Gram Devta Aarti',
  titleHi: 'ग्राम देवता आरती',
  titleMr: 'ग्राम दैवत आरती',
  deity: 'Gram Devta Test',
  singer: 'Traditional',
  tags: ['Aarti'],
  youtubeVideoId: 'dQw4w9WgXcQ',
  durationText: '3:00',
  accentColorHex: '#D84315',
  deityEmoji: '🙏',
  lyrics: [
    LyricStanza(
      startTimeMs: 0,
      devanagari: 'जय जय ग्राम देवता',
      transliteration: 'Jai Jai Gram Devta',
    ),
  ],
);

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'app_language': 'hi'});
  });

  group('1. Core language-aware prayer resolution', () {
    test(
      'Hanuman prefers Aarti Kije Hanuman Lala Ki for Hindi and Satrane Uddane for Marathi',
      () {
        final hanuman = ishtaOrDefault('Lord Hanuman');
        final catalog = bundledAartiCatalog;

        final hiRes = resolveDefaultPrayerFor(
          hanuman,
          catalog,
          preferredLanguage: 'hi',
        );
        expect(hiRes.resolvedPrayer?.id, 'aarti_hanuman_lala_ki');
        expect(hiRes.resolvedPrayer?.language, 'hi');
        expect(hiRes.needsLanguageChoice, isFalse);

        final mrRes = resolveDefaultPrayerFor(
          hanuman,
          catalog,
          preferredLanguage: 'mr',
        );
        expect(mrRes.resolvedPrayer?.id, 'hanuman_satrane');
        expect(mrRes.resolvedPrayer?.language, 'mr');
        expect(mrRes.needsLanguageChoice, isFalse);
      },
    );

    test('explicitly saved prayer stays ahead of either language default', () {
      final hanuman = ishtaOrDefault('Lord Hanuman');
      final catalog = bundledAartiCatalog;

      // Hindi UI, but user explicitly pinned Marathi Satrane Uddane.
      final hiWithMrPin = resolveDefaultPrayerFor(
        hanuman,
        catalog,
        preferredLanguage: 'hi',
        savedPrayerIds: const ['hanuman_satrane'],
      );
      expect(hiWithMrPin.explicitSaved?.id, 'hanuman_satrane');
      expect(hiWithMrPin.resolvedPrayer?.id, 'hanuman_satrane');

      // Marathi UI, but user explicitly pinned Hindi Hanuman Lala Ki.
      final mrWithHiPin = resolveDefaultPrayerFor(
        hanuman,
        catalog,
        preferredLanguage: 'mr',
        savedPrayerIds: const ['aarti_hanuman_lala_ki'],
      );
      expect(mrWithHiPin.explicitSaved?.id, 'aarti_hanuman_lala_ki');
      expect(mrWithHiPin.resolvedPrayer?.id, 'aarti_hanuman_lala_ki');

      // Explicit non-aarti stotra pin also stays ahead of defaults.
      final stotraPin = resolveDefaultPrayerFor(
        hanuman,
        catalog,
        preferredLanguage: 'hi',
        savedPrayerIds: const ['stotra_maruti_bhimrupi'],
      );
      expect(stotraPin.resolvedPrayer?.id, 'stotra_maruti_bhimrupi');
    });

    test(
      'missing language metadata or missing preferred-language aarti triggers honest choice',
      () {
        final tulja = ishtaOrDefault('Goddess Tuljabhavani');
        final hiTulja = resolveDefaultPrayerFor(
          tulja,
          bundledAartiCatalog,
          preferredLanguage: 'hi',
        );
        expect(hiTulja.resolvedPrayer, isNull);
        expect(hiTulja.needsLanguageChoice, isTrue);
        expect(hiTulja.availableChoices, isNotEmpty);
        expect(
          hiTulja.availableChoices.every((c) => c.language == 'mr'),
          isTrue,
        );

        final missingLangRes = resolveDefaultPrayerFor(_customDeity, const [
          _missingLangItem,
        ], preferredLanguage: 'hi');
        expect(missingLangRes.resolvedPrayer, isNull);
        expect(missingLangRes.needsLanguageChoice, isTrue);
        expect(missingLangRes.availableChoices.single.language, isEmpty);
      },
    );
  });

  group('2. Onboarding (IshtaDevtaScreen) consistency', () {
    testWidgets('Hindi user selecting बजरंगबली gets आरती कीजै हनुमान लला की', (
      tester,
    ) async {
      final container = ProviderContainer(
        overrides: [
          localeProvider.overrideWith((ref) => const Locale('hi')),
          showAdsProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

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
        'बजरंगबली',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('ishta-Lord Hanuman')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(container.read(ishtaDevtaProvider), 'Lord Hanuman');
      expect(container.read(aartiFavoritesProvider), ['aarti_hanuman_lala_ki']);
      // New devotees land on Home (Today), not in the Mandir.
      expect(find.byType(RealGarbhagrihaScreen), findsNothing);
      expect(find.byType(MandirDashboardScreen), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('Marathi user selecting Hanuman preserves सत्राणे उड्डाणे', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'app_language': 'mr'});
      final container = ProviderContainer(
        overrides: [
          localeProvider.overrideWith((ref) => const Locale('mr')),
          showAdsProvider.overrideWithValue(false),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        _wrapApp(
          container,
          const IshtaDevtaScreen(),
          locale: const Locale('mr'),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('ishta-search-input')),
        'बजरंगबली',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('ishta-Lord Hanuman')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(container.read(ishtaDevtaProvider), 'Lord Hanuman');
      expect(container.read(aartiFavoritesProvider), ['hanuman_satrane']);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets(
      'existing explicit pin stays ahead of Hindi default when selecting Hanuman',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_language': 'hi',
          'bhaktidhara_nitya_aartis_v1': ['hanuman_satrane'],
        });
        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            showAdsProvider.overrideWithValue(false),
          ],
        );
        addTearDown(container.dispose);
        await container.read(aartiFavoritesProvider.notifier).initialized;

        await tester.pumpWidget(
          _wrapApp(
            container,
            const IshtaDevtaScreen(),
            locale: const Locale('hi'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('ishta-Lord Hanuman')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(container.read(ishtaDevtaProvider), 'Lord Hanuman');
        expect(container.read(aartiFavoritesProvider), ['hanuman_satrane']);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets(
      'missing language metadata shows choices with language state and request action',
      (tester) async {
        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            allBhaktiDeitiesProvider.overrideWithValue(const [_customDeity]),
            aartiCatalogProvider.overrideWith(
              (ref) async => const [_missingLangItem],
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(
            container,
            const IshtaDevtaScreen(),
            locale: const Locale('hi'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('ishta-Gram Devta Test')));
        await tester.pumpAndSettle();

        expect(find.text('ग्राम देवता आरती'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(
              const Key('language-choice-gram_devta_unknown_lang'),
            ),
            matching: find.textContaining('भाषा निर्दिष्ट नहीं'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('language-choice-request-btn')),
          findsOneWidget,
        );

        // Continuing without pinning does NOT synthesize or pin the unverified item.
        await tester.tap(
          find.byKey(const Key('language-choice-continue-deity')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(container.read(ishtaDevtaProvider), 'Gram Devta Test');
        expect(container.read(aartiFavoritesProvider), isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );
  });

  group(
    '3. Mandir (jyotAartiProvider, MandirDeityPicker, MandirAartiSession) consistency',
    () {
      test(
        'jyotAartiProvider respects Hindi, Marathi, explicit pin, and missing metadata',
        () async {
          SharedPreferences.setMockInitialValues({
            'ishta_devta_key': 'Lord Hanuman',
          });
          final hiContainer = ProviderContainer(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('hi')),
              ishtaDevtaProvider.overrideWith(
                (ref) => IshtaDevtaNotifier()..select('Lord Hanuman'),
              ),
              aartiCatalogProvider.overrideWith(
                (ref) async => bundledAartiCatalog,
              ),
            ],
          );
          addTearDown(hiContainer.dispose);
          await hiContainer.read(aartiCatalogProvider.future);
          expect(
            hiContainer.read(jyotAartiProvider)?.id,
            'aarti_hanuman_lala_ki',
          );

          final mrContainer = ProviderContainer(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('mr')),
              ishtaDevtaProvider.overrideWith(
                (ref) => IshtaDevtaNotifier()..select('Lord Hanuman'),
              ),
              aartiCatalogProvider.overrideWith(
                (ref) async => bundledAartiCatalog,
              ),
            ],
          );
          addTearDown(mrContainer.dispose);
          await mrContainer.read(aartiCatalogProvider.future);
          expect(mrContainer.read(jyotAartiProvider)?.id, 'hanuman_satrane');

          // Explicit saved pin beats Hindi default.
          SharedPreferences.setMockInitialValues({
            'ishta_devta_key': 'Lord Hanuman',
            'bhaktidhara_nitya_aartis_v1': ['hanuman_satrane'],
          });
          final pinContainer = ProviderContainer(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('hi')),
              ishtaDevtaProvider.overrideWith(
                (ref) => IshtaDevtaNotifier()..select('Lord Hanuman'),
              ),
              aartiCatalogProvider.overrideWith(
                (ref) async => bundledAartiCatalog,
              ),
            ],
          );
          addTearDown(pinContainer.dispose);
          await pinContainer.read(aartiCatalogProvider.future);
          await pinContainer.read(aartiFavoritesProvider.notifier).initialized;
          expect(pinContainer.read(jyotAartiProvider)?.id, 'hanuman_satrane');

          // Missing language metadata returns null instead of auto-picking unverified item.
          final unknownLangContainer = ProviderContainer(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('hi')),
              allBhaktiDeitiesProvider.overrideWithValue(const [_customDeity]),
              ishtaDevtaProvider.overrideWith(
                (ref) => IshtaDevtaNotifier()..select('Gram Devta Test'),
              ),
              aartiCatalogProvider.overrideWith(
                (ref) async => const [_missingLangItem],
              ),
            ],
          );
          addTearDown(unknownLangContainer.dispose);
          await unknownLangContainer.read(aartiCatalogProvider.future);
          expect(unknownLangContainer.read(jyotAartiProvider), isNull);
        },
      );

      testWidgets(
        'MandirDeityPicker shows choices + request when no verified preferred-language aarti exists',
        (tester) async {
          final container = ProviderContainer(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('hi')),
              allBhaktiDeitiesProvider.overrideWithValue([
                ishtaOrDefault('Lord Ganesha'),
                _customDeity,
              ]),
              aartiCatalogProvider.overrideWith(
                (ref) async => [...bundledAartiCatalog, _missingLangItem],
              ),
            ],
          );
          addTearDown(container.dispose);

          (BhaktiDeity, AartiItem?)? picked;
          await tester.pumpWidget(
            _wrapApp(
              container,
              Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        picked = await showMandirDeityPicker(context);
                      },
                      child: const Text('Pick'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Pick'));
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const Key('mandir-deity-Gram Devta Test')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('language-choice-request-btn')),
            findsOneWidget,
          );
          expect(find.textContaining('भाषा निर्दिष्ट नहीं'), findsOneWidget);

          await tester.tap(
            find.byKey(const Key('language-choice-gram_devta_unknown_lang')),
          );
          await tester.pumpAndSettle();
          expect(picked?.$1.key, 'Gram Devta Test');
          expect(picked?.$2?.id, 'gram_devta_unknown_lang');
        },
      );

      testWidgets(
        'MandirAartiSession renders honest choices + request panel when no verified preferred-language aarti exists',
        (tester) async {
          final container = ProviderContainer(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('hi')),
              allBhaktiDeitiesProvider.overrideWithValue(const [_customDeity]),
              jyotDeityProvider.overrideWithValue(_customDeity),
              jyotAartiProvider.overrideWithValue(null),
              aartiCatalogProvider.overrideWith(
                (ref) async => const [_missingLangItem],
              ),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            _wrapApp(
              container,
              Scaffold(
                body: Stack(
                  children: [
                    MandirAartiSession(
                      panel: const Rect.fromLTWH(8, 20, 340, 220),
                      videoTop: 20,
                      face: Rect.zero,
                      onSingAlong: (_) {},
                      onCompleted: () {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('mandir-language-choice-panel')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('mandir-language-request-btn')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('mandir-choice-gram_devta_unknown_lang')),
            findsOneWidget,
          );
          expect(find.textContaining('भाषा निर्दिष्ट नहीं'), findsOneWidget);
        },
      );

      testWidgets(
        'MandirAartiSession keeps video-enabled devotions when lyrics are unavailable',
        (tester) async {
          const videoWithheldAarti = AartiItem(
            id: 'gram_devta_video_only',
            title: 'Gram Devta Bhajan',
            titleHi: 'ग्राम देवता भजन',
            titleMr: 'ग्राम दैवत भजन',
            deity: 'Gram Devta Test',
            singer: 'Artist',
            tags: ['Bhajan'],
            youtubeVideoId: 'dQw4w9WgXcQ',
            durationText: '4:10',
            accentColorHex: '#D84315',
            deityEmoji: '🙏',
            language: 'hi',
            lyrics: [],
            lyricsWithheld: true,
          );
          const emptyDeadItem = AartiItem(
            id: 'gram_devta_empty_dead',
            title: 'Dead Item',
            deity: 'Gram Devta Test',
            singer: '',
            tags: ['Aarti'],
            youtubeVideoId: '',
            durationText: '0:00',
            accentColorHex: '#D84315',
            deityEmoji: '🙏',
            language: 'hi',
            lyrics: [],
            lyricsWithheld: true,
          );
          final hiWithLyrics = AartiItem(
            id: _missingLangItem.id,
            title: _missingLangItem.title,
            titleHi: _missingLangItem.titleHi,
            titleMr: _missingLangItem.titleMr,
            deity: _missingLangItem.deity,
            singer: _missingLangItem.singer,
            tags: _missingLangItem.tags,
            youtubeVideoId: _missingLangItem.youtubeVideoId,
            durationText: _missingLangItem.durationText,
            accentColorHex: _missingLangItem.accentColorHex,
            deityEmoji: _missingLangItem.deityEmoji,
            language: 'hi',
            lyrics: _missingLangItem.lyrics,
          );

          final container = ProviderContainer(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('hi')),
              allBhaktiDeitiesProvider.overrideWithValue(const [_customDeity]),
              jyotDeityProvider.overrideWithValue(_customDeity),
              jyotAartiProvider.overrideWithValue(hiWithLyrics),
              aartiCatalogProvider.overrideWith(
                (ref) async => [hiWithLyrics, videoWithheldAarti, emptyDeadItem],
              ),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            _wrapApp(
              container,
              Scaffold(
                body: Stack(
                  children: [
                    MandirAartiSession(
                      panel: const Rect.fromLTWH(8, 20, 340, 168),
                      videoTop: 20,
                      face: Rect.zero,
                      onSingAlong: (_) {},
                      onCompleted: () {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Open the Mandir chooser dropdown and ensure the video-backed item is still listed,
          // while the empty item without media or lyrics is omitted.
          await tester.tap(find.byIcon(Icons.expand_more_rounded));
          await tester.pumpAndSettle();
          expect(find.text('ग्राम देवता भजन'), findsOneWidget);
          expect(find.text('Dead Item'), findsNothing);

          // Selecting the lyrics-unavailable item opens it without showing Verse 1/0 or overflowing.
          await tester.tap(find.text('ग्राम देवता भजन'));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('mandir-lyrics-unavailable')),
            findsOneWidget,
          );
          expect(find.textContaining('1/0'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'MandirAartiSession opens a video-enabled lyrics-unavailable choice from language panel',
        (tester) async {
          const videoWithheldAarti = AartiItem(
            id: 'gram_devta_withheld_video',
            title: 'Gram Devta Held Bhajan',
            titleHi: 'ग्राम देवता भजन वीडियो',
            titleMr: 'ग्राम दैवत भजन व्हिडिओ',
            deity: 'Gram Devta Test',
            singer: 'Artist',
            tags: ['Bhajan'],
            youtubeVideoId: 'dQw4w9WgXcQ',
            durationText: '4:10',
            accentColorHex: '#D84315',
            deityEmoji: '🙏',
            lyrics: [],
            lyricsWithheld: true,
          );

          final container = ProviderContainer(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('hi')),
              allBhaktiDeitiesProvider.overrideWithValue(const [_customDeity]),
              jyotDeityProvider.overrideWithValue(_customDeity),
              jyotAartiProvider.overrideWithValue(null),
              aartiCatalogProvider.overrideWith(
                (ref) async => const [videoWithheldAarti],
              ),
            ],
          );
          addTearDown(container.dispose);

          await tester.pumpWidget(
            _wrapApp(
              container,
              Scaffold(
                body: Stack(
                  children: [
                    MandirAartiSession(
                      panel: const Rect.fromLTWH(8, 20, 340, 168),
                      videoTop: 20,
                      face: Rect.zero,
                      onSingAlong: (_) {},
                      onCompleted: () {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const Key('mandir-choice-gram_devta_withheld_video')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('mandir-lyrics-unavailable')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    },
  );

  group('4. Voice selection consistency', () {
    test(
      'voice resolves बजरंगबली in Hindi to आरती कीजै हनुमान लला की and preserves सत्राणे उड्डाणे in Marathi',
      () async {
        final offline = MockClient((_) async => throw StateError('offline'));

        final hiResult = await VoiceAgentService.processVoiceCommand(
          'बजरंगबली',
          localeHint: 'hi-IN',
          loadCatalog: () async => bundledAartiCatalog,
          client: offline,
        );
        expect(hiResult?.action.type, 'open_aarti');
        expect(hiResult?.action.aartiId, 'aarti_hanuman_lala_ki');

        final hiPlayResult = await VoiceAgentService.processVoiceCommand(
          'बजरंगबली की आरती सुनाओ',
          localeHint: 'hi-IN',
          loadCatalog: () async => bundledAartiCatalog,
          client: offline,
        );
        expect(hiPlayResult?.action.type, 'play_aarti');
        expect(hiPlayResult?.action.aartiId, 'aarti_hanuman_lala_ki');

        final mrResult = await VoiceAgentService.processVoiceCommand(
          'बजरंगबली',
          localeHint: 'mr-IN',
          loadCatalog: () async => bundledAartiCatalog,
          client: offline,
        );
        expect(mrResult?.action.type, 'open_aarti');
        expect(mrResult?.action.aartiId, 'hanuman_satrane');
      },
    );

    test(
      'voice keeps explicitly saved prayer ahead of language default',
      () async {
        final offline = MockClient((_) async => throw StateError('offline'));
        final res = await VoiceAgentService.processVoiceCommand(
          'बजरंगबली',
          localeHint: 'hi-IN',
          savedPrayerIds: const ['hanuman_satrane'],
          loadCatalog: () async => bundledAartiCatalog,
          client: offline,
        );
        expect(res?.action.type, 'open_aarti');
        expect(res?.action.aartiId, 'hanuman_satrane');
      },
    );

    testWidgets(
      'voice returns choices with known languages + opens DeityAartiListScreen notice when metadata is missing',
      (tester) async {
        final voiceRes = VoiceCatalog.deityAartiList(
          'Gram Devta aarti',
          const [_missingLangItem],
          'hi-IN',
          deities: const [_customDeity],
        );
        expect(voiceRes?.action.type, 'open_deity_aarti_list');
        expect(voiceRes?.action.deityKey, 'Gram Devta Test');
        expect(
          voiceRes?.choices.single['language_label'],
          'भाषा निर्दिष्ट नहीं',
        );
        expect(voiceRes?.responseText, contains('अनुरोध'));

        final container = ProviderContainer(
          overrides: [
            localeProvider.overrideWith((ref) => const Locale('hi')),
            allBhaktiDeitiesProvider.overrideWithValue(const [_customDeity]),
            aartiCatalogProvider.overrideWith(
              (ref) async => const [_missingLangItem],
            ),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          _wrapApp(
            container,
            const DeityAartiListScreen(deity: 'Gram Devta Test'),
            locale: const Locale('hi'),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('aarti-list-missing-lang-notice')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('aarti-list-missing-lang-request')),
          findsOneWidget,
        );
        expect(find.text('भाषा निर्दिष्ट नहीं'), findsOneWidget);
      },
    );
  });
}
