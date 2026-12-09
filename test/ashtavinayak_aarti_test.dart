import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/testing.dart';
import 'package:nitya_aarti/data/datasources/bhakti_deity_catalog.dart';
import 'package:nitya_aarti/data/datasources/bundled_aarti_catalog.dart';
import 'package:nitya_aarti/data/datasources/catalog.dart';
import 'package:nitya_aarti/domain/logic/deity_picker_sections.dart';
import 'package:nitya_aarti/domain/logic/ishta_devta.dart';
import 'package:nitya_aarti/features/voice_agent/data/voice_agent_service.dart';
import 'package:nitya_aarti/features/voice_agent/domain/local_voice_intent_parser.dart';
import 'package:nitya_aarti/features/voice_agent/domain/voice_catalog.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/aarti_providers.dart';
import 'package:nitya_aarti/presentation/providers/ads_provider.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/screens/altar_screen.dart';
import 'package:nitya_aarti/presentation/screens/deity_aarti_list_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrapApp(
  ProviderContainer container,
  Widget child, {
  Locale locale = const Locale('mr'),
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
    SharedPreferences.setMockInitialValues({'app_language': 'mr'});
  });

  group('Ashtavinayak Aarti catalog & copyright safety', () {
    test(
      'traditional Marathi Ashtavinayak Aarti and bridged Ashtavinayak song exist under Lord Ganesha',
      () {
        final traditional = kDevotionalCatalog.firstWhere(
          (i) => i.id == 'ganesh_ashtavinayak_aarti',
        );
        expect(traditional.deity, 'Lord Ganesha');
        expect(traditional.language, 'mr');
        expect(traditional.isAarti, isTrue);
        expect(traditional.titleMr, 'अष्टविनायक आरती');
        expect(traditional.titleHi, 'अष्टविनायक आरती');
        expect(traditional.title, 'Ashtavinayak Aarti');
        expect(traditional.hasPlayableMedia, isFalse);
        expect(traditional.lyrics, hasLength(6));
        expect(
          traditional.lyrics.first.devanagari,
          contains('आरती ओंवाळू या या श्रीगणराया'),
        );
        expect(traditional.lyrics.last.devanagari, contains('मोदक-मधुरूपीं'));

        final song = bundledAartiCatalog.firstWhere(
          (i) => i.id == 'ganesha_yt_13',
        );
        expect(song.deity, 'Lord Ganesha');
        expect(song.language, 'mr');
        expect(song.isAarti, isTrue);
        expect(song.titleMr, 'अष्टविनायका तुझा महिमा कसा');
        expect(song.title, 'Ashtavinayaka Tujha Mahima Kasa');
        expect(song.youtubeVideoId, 'sbt3XybBr0M');
        expect(song.hasPlayableMedia, isTrue);
        // Copyright-safe: film song is bridged as video-only without bundled lyrics.
        expect(song.lyrics, isEmpty);

        // Existing Ganesha default prayers remain unchanged.
        final ganesha = ishtaOrDefault('Lord Ganesha');
        expect(
          resolveDefaultPrayerFor(
            ganesha,
            bundledAartiCatalog,
            preferredLanguage: 'mr',
          ).resolvedPrayer?.id,
          'ganesh_aarti',
        );
        expect(
          resolveDefaultPrayerFor(
            ganesha,
            bundledAartiCatalog,
            preferredLanguage: 'hi',
          ).resolvedPrayer?.id,
          'ganesh_shendur_lal',
        );
      },
    );
  });

  group('Ashtavinayak search & voice resolution', () {
    test('matchAartiSearch and Ishta search resolve Devanagari, English, and mixed queries', () async {
      expect(
        searchIshtaDeities(
          deities: kBhaktiDeities,
          query: 'अष्टविनायक',
        ).map((d) => d.key),
        contains('Lord Ganesha'),
      );
      expect(
        searchIshtaDeities(
          deities: kBhaktiDeities,
          query: 'Ashtavinayak',
        ).map((d) => d.key),
        contains('Lord Ganesha'),
      );

      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(aartiCatalogProvider.future);

      for (final q in const [
        'अष्टविनायक',
        'ashtavinayak',
        'अष्टविनायक आरती',
        'अष्टविनायक aarti',
        'ashtavinayak aarti',
      ]) {
        container.read(searchQueryProvider.notifier).state = q;
        final results = container.read(filteredCatalogProvider).requireValue;
        final ids = results.map((a) => a.id).toSet();
        expect(
          ids.contains('ganesh_ashtavinayak_aarti'),
          isTrue,
          reason: 'missing ganesh_ashtavinayak_aarti for "$q"',
        );
        expect(
          ids.contains('ganesha_yt_13'),
          isTrue,
          reason: 'missing ganesha_yt_13 for "$q"',
        );
        expect(
          ids.contains('chalisa_ganesh'),
          isFalse,
          reason: 'unrelated chalisa should not match "$q"',
        );
      }

      // Shrine names also surface the Ashtavinayak entries.
      for (final shrine in const ['मोरेश्वर', 'बल्लाळेश्वर', 'रांजणगाव']) {
        container.read(searchQueryProvider.notifier).state = shrine;
        final results = container.read(filteredCatalogProvider).requireValue;
        expect(
          results.any((a) => a.id == 'ganesh_ashtavinayak_aarti'),
          isTrue,
          reason: 'shrine "$shrine" should match ganesh_ashtavinayak_aarti',
        );
      }
    });

    test('voice commands resolve Ashtavinayak Aarti and Ashtavinayaka Tujha Mahima', () async {
      final client = MockClient(
        (_) async => throw StateError('Network should be unused'),
      );

      expect(VoiceCatalog.matchDeity('अष्टविनायक')?.key, 'Lord Ganesha');
      expect(
        LocalVoiceIntentParser.parse('open ashtavinayak aarti').action.type,
        'search_aarti',
      );

      for (final (query, action, id) in [
        ('अष्टविनायक आरती', 'open_aarti', 'ganesh_ashtavinayak_aarti'),
        ('open ashtavinayak aarti', 'open_aarti', 'ganesh_ashtavinayak_aarti'),
        ('अष्टविनायक aarti', 'open_aarti', 'ganesh_ashtavinayak_aarti'),
        ('अष्टविनायका तुझा महिमा कसा लावा', 'play_aarti', 'ganesha_yt_13'),
        ('play ashtavinayaka tujha mahima kasa', 'play_aarti', 'ganesha_yt_13'),
      ]) {
        final result = await VoiceAgentService.processVoiceCommand(
          query,
          localeHint: 'mr-IN',
          loadCatalog: () async => bundledAartiCatalog,
          client: client,
        );
        expect(result?.action.type, action, reason: query);
        expect(result?.action.aartiId, id, reason: query);
      }
    });
  });

  group('Ashtavinayak UI flow', () {
    testWidgets(
      'DeityAartiListScreen for Lord Ganesha shows both Ashtavinayak items and opens Altar lyrics',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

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
            const DeityAartiListScreen(deity: 'Lord Ganesha'),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'अष्टविनायक');
        await tester.pumpAndSettle();

        expect(find.text('अष्टविनायक आरती'), findsOneWidget);
        expect(find.text('फक्त वाचन'), findsOneWidget);
        expect(find.text('वाचा'), findsOneWidget);

        expect(find.text('अष्टविनायका तुझा महिमा कसा'), findsOneWidget);
        expect(find.text('फक्त ऐका'), findsOneWidget);
        expect(find.text('ऐका'), findsOneWidget);

        await tester.tap(find.text('अष्टविनायक आरती'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(AartiAltarScreen), findsOneWidget);
        expect(
          find.textContaining('आरती ओंवाळू या या श्रीगणराया'),
          findsOneWidget,
        );
        expect(find.textContaining('मोरेश्वर गांवीं या'), findsOneWidget);

        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 50));
      },
    );
  });
}
