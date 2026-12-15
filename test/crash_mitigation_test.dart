import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/core/device_tier.dart';
import 'package:nitya_aarti/core/image_decode.dart';
import 'package:nitya_aarti/domain/entities/aarti_item.dart';
import 'package:nitya_aarti/domain/entities/app_remote_config.dart';
import 'package:nitya_aarti/domain/entities/lyric_stanza.dart';
import 'package:nitya_aarti/domain/rights/content_rights_policy.dart';
import 'package:nitya_aarti/domain/rights/lyric_fingerprint.dart';
import 'package:nitya_aarti/features/mandir/share/pooja_share_renderer.dart';
import 'package:nitya_aarti/presentation/screens/granth_page_reader_screen.dart';
import 'package:nitya_aarti/services/backend_service.dart';

AartiItem _item(String id, String text) => AartiItem(
  id: id,
  title: 'Title $id',
  deity: 'Lord Shiva',
  singer: 'Traditional',
  youtubeVideoId: 'v$id',
  durationText: '',
  lyrics: [LyricStanza(startTimeMs: 0, devanagari: text, transliteration: 'roman $text')],
  accentColorHex: '#FF8C00',
  deityEmoji: '',
);

void main() {
  group('DeviceTier', () {
    test('no arguments (iOS, web, tests) counts as a capable phone', () {
      final tier = DeviceTier.parse(const []);
      expect(tier.isLowEnd, isFalse);
      expect(tier.canRecordSessions, isTrue);
    });

    test('modern 64-bit phone with plenty of memory', () {
      final tier = DeviceTier.parse(['sdk=36', 'ram_mb=7270', 'low_ram=false', 'is64=true']);
      expect(tier.isLowEnd, isFalse);
      expect(tier.canRecordSessions, isTrue);
      expect(tier.startupUpkeepDelay, const Duration(seconds: 3));
    });

    test('old Android version is low-end but may still record', () {
      final tier = DeviceTier.parse(['sdk=28', 'ram_mb=4096', 'low_ram=false', 'is64=true']);
      expect(tier.isLowEnd, isTrue);
      expect(tier.canRecordSessions, isTrue);
      expect(tier.startupUpkeepDelay, const Duration(seconds: 6));
    });

    test('small memory, low-RAM flag or 32-bit process skip recording', () {
      for (final args in [
        ['sdk=33', 'ram_mb=2900', 'is64=true'],
        ['sdk=33', 'ram_mb=6000', 'low_ram=true', 'is64=true'],
        ['sdk=33', 'ram_mb=6000', 'is64=false'],
      ]) {
        final tier = DeviceTier.parse(args);
        expect(tier.isLowEnd, isTrue, reason: '$args');
        expect(tier.canRecordSessions, isFalse, reason: '$args');
      }
    });
  });

  test('session_replay stays on unless the server turns it off', () {
    expect(const AppRemoteConfig().isEnabled(AppRemoteConfig.sessionReplay), isTrue);
    final off = AppRemoteConfig.fromJson({
      'feature_flags': {'session_replay': false},
    });
    expect(off.isEnabled(AppRemoteConfig.sessionReplay), isFalse);
  });

  test('batched digest warm-up matches the per-item digests', () async {
    final warmed = [_item('a', 'ॐ जय शिव ओंकारा'), _item('b', 'जय गणेश देवा')];
    final cold = [_item('a', 'ॐ जय शिव ओंकारा'), _item('b', 'जय गणेश देवा')];
    var batches = 0;
    await warmLyricDigests(warmed.map((i) => i.lyrics), (fn, input) async {
      batches++;
      return fn(input);
    });
    expect(batches, 1);
    for (var i = 0; i < warmed.length; i++) {
      expect(originalDigestOf(warmed[i].lyrics), originalDigestOf(cold[i].lyrics));
      expect(romanDigestOf(warmed[i].lyrics), romanDigestOf(cold[i].lyrics));
    }
    // Already cached: nothing left to hash.
    await warmLyricDigests(warmed.map((i) => i.lyrics), (fn, input) async {
      batches++;
      return fn(input);
    });
    expect(batches, 1);
  });

  test('catalog scrub removes paused pages and leaves a clean catalog alone', () {
    final raw = jsonEncode({
      'aartis': [_item('keep', 'जय गणेश देवा').toJson(), _item('drop', 'ॐ जय शिव').toJson()],
    });
    expect(scrubCatalogJson((raw, const ContentRightsPolicy(pausedVideoIds: {'nothing'}))), isNull);
    final paused = ContentRightsPolicy(
      pausedPages: {
        songPageId(_item('drop', '')): {'page'},
      },
    );
    final out = jsonDecode(scrubCatalogJson((raw, paused))!) as Map;
    expect([for (final a in out['aartis'] as List) (a as Map)['id']], ['keep']);
  });

  test('shrine snapshot is smaller on low-memory phones', () {
    // A 400x600 shrine: 2.4x normally, at most 1.75x on low-memory phones.
    expect(PoojaShareRenderer.shrinePixelRatio(400, 600), 2.4);
    expect(PoojaShareRenderer.shrinePixelRatio(400, 600, lowMemory: true), 1.75);
    // Never below 1x, even for a very large shrine.
    expect(PoojaShareRenderer.shrinePixelRatio(2000, 3000, lowMemory: true), 1.0);
  });

  testWidgets('full-screen images decode near screen size, capped', (tester) async {
    late int screen, page, capped;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(400, 800), devicePixelRatio: 2.75),
        child: Builder(builder: (context) {
          screen = screenDecodeWidth(context);
          page = granthPageDecodeWidth(context);
          capped = screenDecodeWidth(context, scale: 4, max: 1600);
          return const SizedBox();
        }),
      ),
    );
    expect(screen, 1100);
    expect(page, 1600);
    expect(capped, 1600);
  });
}
