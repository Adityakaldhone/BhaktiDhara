import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nitya_aarti/data/datasources/catalog.dart';
import 'package:nitya_aarti/domain/entities/remote_devotional_catalog.dart';
import 'package:nitya_aarti/presentation/providers/remote_catalog_provider.dart';
import 'package:nitya_aarti/services/backend_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Follows `GET /api/v1/catalog` from the response the server returns after a
/// lyrics pause into the on-device cache, the in-memory catalog, and the
/// bundled merge used when a song is opened again.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const songId = 'ganesh_aarti';
  const videoId = 'qux5HuSgaI4';
  const hindi = 'सुखकर्ता दुखहर्ता वार्ता विघ्नाची';
  const roman = 'Sukhkarta Dukhharta Varta Vighnachi';

  Map<String, dynamic> catalogBody({required bool held}) => {
    'version': 'same-catalog-version',
    'aartis': [
      {
        'id': songId,
        'title': 'Shree Ganesh Aarti',
        'deity': 'Lord Ganesha',
        'youtubeVideoId': videoId,
        'lyrics': held
            ? <Object>[]
            : [
                {
                  'startTimeMs': 0,
                  'devanagari': hindi,
                  'transliteration': roman,
                },
              ],
        if (held) 'lyricsWithheld': true,
      },
    ],
    'deities': <Object>[],
    'sort': {'aartis': <String, int>{}, 'deities': <String, int>{}},
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    BackendService.remoteCatalog = RemoteDevotionalCatalog.empty;
    BackendService.backendUrl = 'http://127.0.0.1:8000';
  });

  test('pause replaces memory and disk, and a bundled copy cannot restore the text', () async {
    final seen = <String?>[];
    var phase = 'downloaded';
    final client = MockClient((request) async {
      seen.add(request.headers['If-None-Match'] ?? request.headers['if-none-match']);
      if (phase == 'offline') {
        throw http.ClientException('offline', request.url);
      }
      final held = phase == 'paused';
      return http.Response.bytes(
        utf8.encode(jsonEncode(catalogBody(held: held))),
        200,
        headers: {'etag': held ? '"catalog-paused"' : '"catalog-before"'},
      );
    });

    final notifier = RemoteCatalogNotifier(
      initialState: RemoteDevotionalCatalog.empty,
      loadCached: BackendService.loadCachedRemoteCatalog,
      fetchRemote: () => BackendService.fetchRemoteCatalogWithClient(client),
    );
    addTearDown(notifier.dispose);

    await notifier.refresh();
    expect(notifier.state.aartis.single.lyrics.single.devanagari, hindi);
    expect(notifier.state.aartis.single.lyrics.single.transliteration, roman);
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('remote_devotional_catalog_v1'), contains(hindi));
    expect(prefs.getString('remote_devotional_catalog_v1'), contains(roman));
    expect(prefs.getString('remote_devotional_catalog_etag_v1'), '"catalog-before"');

    // The pause happens while this device is offline. The saved copy stays.
    phase = 'offline';
    await notifier.refresh();
    expect(notifier.state.aartis.single.lyrics.single.devanagari, hindi);
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('remote_devotional_catalog_v1'), contains(hindi));

    // Reconnect. The server answers 200 (the old ETag no longer matches) with
    // the Hindi and Roman text removed and the video kept.
    phase = 'paused';
    await notifier.refresh();
    final cached = notifier.state.aartis.single;
    expect(cached.lyrics, isEmpty);
    expect(cached.lyricsWithheld, isTrue);
    expect(cached.youtubeVideoId, videoId);
    expect(seen, [null, '"catalog-before"', '"catalog-before"']);

    prefs = await SharedPreferences.getInstance();
    final onDevice = jsonDecode(prefs.getString('remote_devotional_catalog_v1')!) as Map<String, dynamic>;
    final stored = (onDevice['aartis'] as List).single as Map<String, dynamic>;
    expect(stored['lyrics'], isEmpty);
    expect(stored['lyricsWithheld'], isTrue);
    expect(stored['youtubeVideoId'], videoId);
    expect(prefs.getString('remote_devotional_catalog_etag_v1'), '"catalog-paused"');
    expect(prefs.getString('remote_devotional_catalog_v1'), isNot(contains(hindi)));
    expect(prefs.getString('remote_devotional_catalog_v1'), isNot(contains(roman)));

    // Opening the song again reads the bundled catalog for this id. The hold
    // on the remote copy wins, so the bundled verses do not come back.
    final bundled = kDevotionalCatalog.firstWhere((item) => item.id == songId);
    expect(bundled.lyrics, isNotEmpty);
    final reopened = mergeAartiCatalogs([bundled], [cached]).singleWhere((item) => item.id == songId);
    expect(reopened.lyrics, isEmpty);
    expect(reopened.lyricsWithheld, isTrue);
    expect(reopened.youtubeVideoId, videoId);
    expect(reopened.lyrics.any((s) => s.transliteration.isNotEmpty), isFalse);

    // A later cold start loads the on-device copy, not the bundled text.
    BackendService.remoteCatalog = RemoteDevotionalCatalog.empty;
    final reloaded = await BackendService.loadCachedRemoteCatalog();
    final fromDisk = mergeAartiCatalogs([bundled], reloaded.aartis).singleWhere((item) => item.id == songId);
    expect(fromDisk.lyrics, isEmpty);
    expect(fromDisk.lyricsWithheld, isTrue);
    expect(fromDisk.youtubeVideoId, videoId);
  });
}
