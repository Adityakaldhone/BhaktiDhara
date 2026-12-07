import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/data/datasources/bhajan_catalog.dart';
import 'package:nitya_aarti/data/datasources/catalog.dart';
import 'package:nitya_aarti/data/datasources/jaap_mantra_catalog.dart';
import 'package:nitya_aarti/data/datasources/marathi_aarti_catalog.dart';
import 'package:nitya_aarti/data/datasources/puja_book/puja_book_catalog.dart';
import 'package:nitya_aarti/data/datasources/rajasthani_deities_catalog.dart';
import 'package:nitya_aarti/domain/entities/aarti_item.dart';
import 'package:nitya_aarti/domain/entities/lyric_stanza.dart';
import 'package:nitya_aarti/domain/rights/content_rights_policy.dart';
import 'package:nitya_aarti/domain/rights/lyric_fingerprint.dart';
import 'package:nitya_aarti/presentation/providers/aarti_providers.dart';
import 'package:nitya_aarti/presentation/providers/content_rights_provider.dart';
import 'package:nitya_aarti/presentation/screens/altar_screen.dart';
import 'package:nitya_aarti/presentation/screens/copyright_report_screen.dart';
import 'package:nitya_aarti/presentation/screens/puja_book_screen.dart';
import 'package:nitya_aarti/presentation/widgets/lyric_card.dart';
import 'package:nitya_aarti/services/backend_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

AartiItem _item(
  String id, {
  List<LyricStanza>? lyrics,
  String video = 'dQw4w9WgXcQ',
}) => AartiItem(
  id: id,
  title: 'Title $id',
  deity: 'Lord Shiva',
  singer: 'Traditional',
  youtubeVideoId: video,
  durationText: '',
  lyrics:
      lyrics ??
      const [
        LyricStanza(
          startTimeMs: 0,
          devanagari: 'ॐ जय शिव ओंकारा, स्वामी जय शिव ओंकारा।',
          transliteration: 'Om Jai Shiv Omkara, Swami Jai Shiv Omkara',
        ),
        LyricStanza(
          startTimeMs: 0,
          devanagari: 'ब्रह्मा विष्णु सदाशिव, अर्द्धांगी धारा॥',
          transliteration: 'Brahma Vishnu Sadashiv, Ardhangi Dhara',
        ),
      ],
  accentColorHex: '#8B1D18',
  deityEmoji: '🙏',
);

const _otherLyrics = [
  LyricStanza(
    startTimeMs: 0,
    devanagari: 'सुखकर्ता दुःखहर्ता वार्ता विघ्नाची।',
    transliteration: 'Sukhkarta Dukhharta',
  ),
];

ContentRightsNotifier _fixedPolicy(ContentRightsPolicy policy) =>
    ContentRightsNotifier(
      loadCached: () async => policy,
      fetch: () async => policy,
      scrubCache: (_) async {},
      scheduleRefreshes: false,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SystemChannels.system.setMessageHandler(null);
  });

  group('lyric fingerprint', () {
    test('matches the backend vectors exactly', () {
      final vectors =
          jsonDecode(
                File(
                  'test/fixtures/lyric_fingerprint_vectors.json',
                ).readAsStringSync(),
              )
              as List;
      expect(vectors, isNotEmpty);
      for (final v in vectors) {
        final stanzas = [for (final s in v['stanzas'] as List) '$s'];
        expect(canonicalLyricText(stanzas), v['canonical']);
        expect(lyricPageDigest(stanzas), v['pageDigest']);
      }
    });

    test('a changed word gives a different version', () {
      final a = lyricPageDigest(['जय गणेश जय गणेश देवा']);
      final b = lyricPageDigest(['जय गणेश जय गणेश देवा।']);
      expect(a, isNot(b));
      expect(lyricPageDigest(['  जय गणेश\nजय गणेश देवा ']), a);
    });
  });

  group('policy gate', () {
    final shiv = _item('shiv_aarti');
    final shivCopy = _item('uk_shiv_aarti', video: 'aaaaaaaaaaa');
    final other = _item('ganesh_x', lyrics: _otherLyrics);

    test('empty policy leaves items untouched', () {
      expect(identical(ContentRightsPolicy.empty.gateItem(shiv), shiv), isTrue);
    });

    test('pausing lyrics hides linked Roman text but keeps the video', () {
      const policy = ContentRightsPolicy(
        pausedPages: {
          'song:shiv_aarti': {'lyrics'},
        },
      );
      final v = policy.verdictForItem(shiv);
      expect(v.lyricsShown, isFalse);
      expect(v.romanShown, isFalse);
      expect(v.videoAllowed, isTrue);
      final gated = policy.gateItem(shiv);
      expect(gated.lyrics, isEmpty);
      expect(gated.lyricsWithheld, isTrue);
      expect(gated.youtubeVideoId, 'dQw4w9WgXcQ');
      expect(gated.hasPlayableMedia, isTrue);
      expect(identical(policy.gateItem(other), other), isTrue);
    });

    test('a version pause covers every copy and spares other versions', () {
      final policy = ContentRightsPolicy(
        pausedDigests: {originalDigestOf(shiv.lyrics)},
      );
      final out = policy.applyToCatalog([shiv, shivCopy, other]);
      expect(out, hasLength(3));
      expect(out[0].lyricsWithheld, isTrue);
      expect(out[1].lyricsWithheld, isTrue);
      expect(out[1].youtubeVideoId, 'aaaaaaaaaaa');
      expect(out[2].lyrics, isNotEmpty);
    });

    test('pausing only the Roman version keeps the original text', () {
      final policy = ContentRightsPolicy(
        pausedDigests: {romanDigestOf(shiv.lyrics)},
      );
      final gated = policy.gateItem(shiv);
      expect(gated.lyrics, hasLength(2));
      expect(gated.lyrics.every((s) => s.transliteration.isEmpty), isTrue);
      expect(gated.lyrics.first.devanagari, shiv.lyrics.first.devanagari);
    });

    test('text awaiting approval is withheld', () {
      final policy = ContentRightsPolicy(
        pendingDigests: {originalDigestOf(shiv.lyrics)},
      );
      expect(policy.verdictForItem(shiv).reason, 'pending_review');
      expect(policy.gateItem(shiv).lyrics, isEmpty);
    });

    test('a page pause removes the page from lists, incl. duplicate ids', () {
      const policy = ContentRightsPolicy(
        pausedPages: {
          'song:shiv_aarti#2': {'page'},
        },
      );
      final out = policy.applyToCatalog([shiv, other]);
      expect(out.map((i) => i.id), ['ganesh_x']);
    });

    test('a paused video id clears the player and keeps the lyrics', () {
      const policy = ContentRightsPolicy(pausedVideoIds: {'dQw4w9WgXcQ'});
      final gated = policy.gateItem(shiv);
      expect(gated.hasPlayableMedia, isFalse);
      expect(gated.lyrics, hasLength(2));
    });

    test('with enforcement on, only current approvals are shown', () {
      final now = DateTime.utc(2026, 12, 5);
      final digest = originalDigestOf(shiv.lyrics);
      final roman = romanDigestOf(shiv.lyrics);

      final none = const ContentRightsPolicy(enforcement: true);
      expect(none.verdictForItem(shiv, now: now).reason, 'not_approved');
      expect(none.gateItem(shiv, now: now).lyrics, isEmpty);
      expect(none.gateItem(shiv, now: now).hasPlayableMedia, isTrue);

      final displayOnly = ContentRightsPolicy(
        enforcement: true,
        approved: {
          digest: ApprovedText(uses: const {'display'}),
          roman: ApprovedText(uses: const {'display'}),
        },
      );
      final shown = displayOnly.gateItem(shiv, now: now);
      expect(shown.lyrics, hasLength(2));
      expect(shown.lyricsSearchable, isFalse);
      expect(matchAartiSearch(shown, 'अर्द्धांगी'), isFalse);
      expect(matchAartiSearch(shiv, 'अर्द्धांगी'), isTrue);
      expect(matchAartiSearch(shown, 'Title shiv_aarti'), isTrue);

      final expired = ContentRightsPolicy(
        enforcement: true,
        approved: {
          digest: ApprovedText(
            uses: const {'display', 'search'},
            until: DateTime.utc(2026, 12, 1),
          ),
        },
      );
      expect(expired.verdictForItem(shiv, now: now).reason, 'expired');

      final otherPage = ContentRightsPolicy(
        enforcement: true,
        approved: {
          digest: ApprovedText(
            uses: const {'display'},
            pages: const {'song:uk_shiv_aarti'},
          ),
        },
      );
      expect(otherPage.verdictForItem(shiv, now: now).reason, 'out_of_scope');
      expect(otherPage.gateItem(shivCopy, now: now).lyrics, isNotEmpty);
    });

    test('policy survives a JSON round trip', () {
      final policy = ContentRightsPolicy(
        version: 'abc',
        enforcement: true,
        pausedPages: const {
          'song:x': {'lyrics', 'video'},
        },
        heldLyricsPages: const {'song:rj_salasar_balaji_0FrdS21iQa8'},
        pausedDigests: const {'d1'},
        pendingDigests: const {'d2'},
        pausedVideoIds: const {'v1'},
        approved: {
          'd3': ApprovedText(
            uses: const {'display'},
            until: DateTime.utc(2027),
          ),
        },
      );
      final back = ContentRightsPolicy.fromJson(
        jsonDecode(jsonEncode(policy.toJson())) as Map<String, dynamic>,
      );
      expect(back.toJson(), policy.toJson());
    });

    test('a withheld remote item stays valid and keeps the flag', () {
      final item = AartiItem.fromJson({
        'id': 'remote_shiv',
        'title': 'Shiv',
        'deity': 'Lord Shiva',
        'lyrics': <Object>[],
        'lyricsWithheld': true,
      });
      expect(item.isValidRemote, isTrue);
      expect(AartiItem.fromJson(item.toJson()).lyricsWithheld, isTrue);
    });

    test('jaap mantra pause hides the mantra and its Roman text', () {
      final mantra = JaapMantraCatalog.all.first;
      final policy = ContentRightsPolicy(
        pausedPages: {
          jaapPageId(mantra): {'lyrics'},
        },
      );
      final v = jaapVerdict(policy, mantra);
      expect(v.lyricsShown, isFalse);
      expect(v.romanShown, isFalse);
    });

    test('heldLyricsPages hides unverified lyrics and restores when cleared', () {
      final salasar = kRajasthaniDeitiesCatalog.firstWhere(
        (i) => i.id == 'rj_salasar_balaji_0FrdS21iQa8',
      );
      expect(salasar.lyrics, isNotEmpty);
      final held = kDefaultUnverifiedHoldPolicy.gateItem(salasar);
      expect(held.lyrics, isEmpty);
      expect(held.lyricsWithheld, isTrue);
      expect(held.hasPlayableMedia, isTrue);

      const releasedPolicy = ContentRightsPolicy(
        version: 'released-v1',
        heldLyricsPages: {},
      );
      final visible = releasedPolicy.gateItem(salasar);
      expect(visible.lyrics, isNotEmpty);
      expect(visible.lyricsWithheld, isFalse);
    });
  });

  group('offline cache', () {
    test('scrub removes withheld text from the cached catalog', () async {
      final shiv = _item('remote_shiv');
      final keep = _item('remote_keep', lyrics: _otherLyrics);
      SharedPreferences.setMockInitialValues({
        'remote_devotional_catalog_v1': jsonEncode({
          'version': '1',
          'aartis': [shiv.toJson(), keep.toJson()],
          'deities': <Object>[],
        }),
        'remote_devotional_catalog_etag_v1': '"old"',
      });
      await BackendService.scrubCachedRemoteCatalog(
        const ContentRightsPolicy(
          pausedPages: {
            'song:remote_shiv': {'lyrics'},
          },
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      final cached =
          jsonDecode(prefs.getString('remote_devotional_catalog_v1')!)
              as Map<String, dynamic>;
      final aartis = cached['aartis'] as List;
      expect(aartis[0]['lyrics'], isEmpty);
      expect(aartis[0]['lyricsWithheld'], isTrue);
      expect(aartis[0]['youtubeVideoId'], 'dQw4w9WgXcQ');
      expect(aartis[1]['lyrics'], hasLength(1));
      expect(prefs.getString('remote_devotional_catalog_etag_v1'), isNull);
    });

    test('scrub drops text not cleared for offline use', () async {
      final shiv = _item('remote_shiv');
      SharedPreferences.setMockInitialValues({
        'remote_devotional_catalog_v1': jsonEncode({
          'version': '1',
          'aartis': [shiv.toJson()],
        }),
      });
      await BackendService.scrubCachedRemoteCatalog(
        ContentRightsPolicy(
          enforcement: true,
          approved: {
            originalDigestOf(shiv.lyrics): ApprovedText(
              uses: const {'display'},
            ),
          },
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      final cached = jsonDecode(
        prefs.getString('remote_devotional_catalog_v1')!,
      );
      expect((cached['aartis'] as List).single['lyrics'], isEmpty);
    });

    test('policy refreshes on resume and keeps the cache when offline', () async {
      var fetches = 0;
      ContentRightsPolicy? online;
      final scrubbed = <String>[];
      final notifier = ContentRightsNotifier(
        loadCached: () async => const ContentRightsPolicy(version: 'cached'),
        fetch: () async {
          fetches++;
          return online;
        },
        scrubCache: (p) async => scrubbed.add(p.version),
        scheduleRefreshes: false,
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state.version, 'cached');
      expect(fetches, 1);
      expect(scrubbed, isEmpty);

      online = const ContentRightsPolicy(
        version: 'v2',
        pausedPages: {
          'song:x': {'lyrics'},
        },
      );
      notifier.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await notifier.refresh();
      expect(notifier.state.version, 'v2');
      expect(scrubbed, ['v2']);
      notifier.dispose();
    });
  });

  group('screens', () {
    Future<void> pumpAltar(
      WidgetTester tester,
      AartiItem item,
      ContentRightsPolicy policy,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            contentRightsProvider.overrideWith((ref) => _fixedPolicy(policy)),
          ],
          child: MaterialApp(home: AartiAltarScreen(aarti: item)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    final ganesh = kDevotionalCatalog.firstWhere((i) => i.id == 'ganesh_aarti');

    testWidgets('lyrics pause shows the notice and keeps the player', (
      tester,
    ) async {
      await pumpAltar(
        tester,
        ganesh,
        const ContentRightsPolicy(
          pausedPages: {
            'song:ganesh_aarti': {'lyrics'},
          },
        ),
      );
      expect(find.byKey(const Key('altar-lyrics-unavailable')), findsOneWidget);
      expect(find.textContaining('बोल उपलब्ध नहीं हैं'), findsOneWidget);
      expect(find.byType(LyricCard), findsNothing);
      expect(find.byKey(const Key('altar-video-card')), findsOneWidget);
      expect(find.byKey(const Key('copyright-report-link')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('without a policy the page is unchanged and offers a report', (
      tester,
    ) async {
      await pumpAltar(tester, ganesh, ContentRightsPolicy.empty);
      expect(find.byType(LyricCard), findsWidgets);
      expect(find.byKey(const Key('altar-lyrics-unavailable')), findsNothing);
      expect(find.byKey(const Key('altar-video-card')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a paused page shows only the unavailable notice', (
      tester,
    ) async {
      await pumpAltar(
        tester,
        ganesh,
        const ContentRightsPolicy(
          pausedPages: {
            'song:ganesh_aarti': {'page'},
          },
        ),
      );
      expect(find.byKey(const Key('altar-page-unavailable')), findsOneWidget);
      expect(find.byKey(const Key('altar-video-card')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'restored items display normally by default and vanish live under admin heldLyricsPages/heldRomanPages',
      (tester) async {
        final harHar = kBhajanCatalog.firstWhere(
          (i) => i.id == 'bhajan_har_har_shambhu',
        );
        expect(harHar.lyrics, isNotEmpty);
        expect(harHar.lyricsWithheld, isFalse);
        await pumpAltar(tester, harHar, ContentRightsPolicy.empty);
        expect(find.byKey(const Key('altar-lyrics-unavailable')), findsNothing);
        expect(find.byKey(const Key('altar-video-card')), findsOneWidget);
        await tester.pumpWidget(const SizedBox());

        final harHarHiddenPolicy = const ContentRightsPolicy(
          version: 'toggle-off-v1',
          heldLyricsPages: {'song:bhajan_har_har_shambhu', 'song:rj_tejaji_j2zxoGoOHWw'},
          heldRomanPages: {'song:ganesh_aarti'},
        );
        await pumpAltar(tester, harHar, harHarHiddenPolicy);
        expect(find.byKey(const Key('altar-lyrics-unavailable')), findsOneWidget);
        expect(find.textContaining('बोल उपलब्ध नहीं हैं'), findsOneWidget);
        expect(find.byKey(const Key('altar-video-card')), findsOneWidget);
        await tester.pumpWidget(const SizedBox());

        final tejaji = kRajasthaniDeitiesCatalog.firstWhere(
          (i) => i.id == 'rj_tejaji_j2zxoGoOHWw',
        );
        expect(tejaji.lyrics, isNotEmpty);
        expect(tejaji.lyricsWithheld, isFalse);
        await pumpAltar(tester, tejaji, harHarHiddenPolicy);
        expect(find.byKey(const Key('altar-lyrics-unavailable')), findsOneWidget);
        expect(find.byKey(const Key('altar-video-card')), findsOneWidget);
        await tester.pumpWidget(const SizedBox());

        // heldRomanPages hides English transliteration while keeping Devanagari.
        final gatedGanesh = harHarHiddenPolicy.gateItem(ganesh);
        expect(gatedGanesh.lyrics, isNotEmpty);
        expect(gatedGanesh.lyricsWithheld, isFalse);
        expect(gatedGanesh.lyrics.every((s) => s.transliteration.isEmpty), isTrue);

        final salasar = kRajasthaniDeitiesCatalog.firstWhere(
          (i) => i.id == 'rj_salasar_balaji_0FrdS21iQa8',
        );
        expect(salasar.lyrics, isNotEmpty);
        expect(salasar.lyricsWithheld, isFalse);
        await pumpAltar(tester, salasar, kDefaultUnverifiedHoldPolicy);
        expect(find.byKey(const Key('altar-lyrics-unavailable')), findsOneWidget);
        expect(find.byKey(const Key('altar-video-card')), findsOneWidget);
        await tester.pumpWidget(const SizedBox());

        final saiShej = kMarathiAartiCatalog.firstWhere(
          (i) => i.id == 'sai_aarti',
        );
        expect(saiShej.lyrics, isNotEmpty);
        expect(saiShej.lyricsWithheld, isFalse);
      },
    );

    test('default notifier displays all lyrics unless server returns held policy', () async {
      ContentRightsPolicy? serverResponse;
      final notifier = ContentRightsNotifier(
        loadCached: () async => ContentRightsPolicy.empty,
        fetch: () async => serverResponse,
        scrubCache: (_) async {},
        scheduleRefreshes: false,
      );
      addTearDown(notifier.dispose);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(notifier.state.heldLyricsPages, isEmpty);
      expect(notifier.state.heldRomanPages, isEmpty);

      serverResponse = const ContentRightsPolicy(
        version: 'server-hidden',
        heldLyricsPages: {'song:bhajan_har_har_shambhu'},
        heldRomanPages: {'song:hanuman_sundarkand'},
      );
      await notifier.refresh();
      expect(notifier.state.version, 'server-hidden');
      expect(notifier.state.heldLyricsPages, {'song:bhajan_har_har_shambhu'});
      expect(notifier.state.heldRomanPages, {'song:hanuman_sundarkand'});
    });

    testWidgets('report form is prefilled and submits a private case', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 4200);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Map<String, dynamic>? sent;
      await tester.pumpWidget(
        MaterialApp(
          home: CopyrightReportScreen(
            pageId: 'song:ganesh_aarti',
            songId: 'ganesh_aarti',
            videoId: 'qux5HuSgaI4',
            submitter: (report) async {
              sent = report;
              return 'BD-CR-2026-00001';
            },
          ),
        ),
      );
      expect(find.textContaining('Page ID: song:ganesh_aarti'), findsOneWidget);
      expect(find.textContaining('Song ID: ganesh_aarti'), findsOneWidget);

      await tester.tap(find.byKey(const Key('copyright-report-submit')));
      await tester.pump();
      expect(sent, isNull);

      await tester.enterText(
        find.byKey(const Key('copyright-report-description')),
        'Verses 2 and 3 are from my published book.',
      );
      await tester.enterText(
        find.byKey(const Key('copyright-report-name')),
        'A Claimant',
      );
      await tester.enterText(
        find.byKey(const Key('copyright-report-email')),
        'claimant@example.com',
      );
      await tester.tap(find.byKey(const Key('copyright-report-relationship')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('I own the copyright').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('copyright-report-good-faith')));
      await tester.tap(find.byKey(const Key('copyright-report-accurate')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('copyright-report-submit')));
      await tester.pumpAndSettle();

      expect(sent, isNotNull);
      expect(sent!['pageId'], 'song:ganesh_aarti');
      expect(sent!['songId'], 'ganesh_aarti');
      expect(sent!['videoId'], 'qux5HuSgaI4');
      expect(sent!['relationship'], 'copyright_owner');
      expect(sent!['disputedMaterial'], ['lyrics']);
      expect(find.byKey(const Key('copyright-report-receipt')), findsOneWidget);
      expect(find.textContaining('BD-CR-2026-00001'), findsOneWidget);
      expect(find.textContaining('not a decision'), findsOneWidget);
    });

    testWidgets('Puja Book reader withholds paused text', (tester) async {
      final entry = pujaBookCatalog.firstWhere((e) => e.id == 'aarti-01');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            contentRightsProvider.overrideWith(
              (ref) => _fixedPolicy(
                const ContentRightsPolicy(
                  pausedPages: {
                    'puja-book:aarti-01': {'lyrics'},
                  },
                ),
              ),
            ),
          ],
          child: MaterialApp(home: PujaBookReaderScreen(entry: entry)),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.byKey(const Key('puja-book-text-unavailable')),
        findsOneWidget,
      );
      expect(find.byType(SelectableText), findsNothing);
      expect(find.byKey(const Key('copyright-report-link')), findsOneWidget);
    });
  });
}
