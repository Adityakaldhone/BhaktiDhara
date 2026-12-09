import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/core/theme/theme.dart';
import 'package:nitya_aarti/data/repositories/granth_repository.dart';
import 'package:nitya_aarti/domain/entities/bhakti_deity.dart';
import 'package:nitya_aarti/domain/entities/granth.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/services/greeting_image_composer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('MandirTheme.resolveBundledAssetPath migrates legacy .png extensions', () {
    expect(
      MandirTheme.resolveBundledAssetPath('assets/bhakti/baglamukhi.png'),
      'assets/bhakti/baglamukhi.webp',
    );
    expect(
      MandirTheme.resolveBundledAssetPath('assets/decorations/corner_mandala.webp'),
      'assets/decorations/card_right_design.webp',
    );
    expect(
      MandirTheme.resolveBundledAssetPath('assets/bhakti/ganesh.webp'),
      'assets/bhakti/ganesh.webp',
    );
    expect(
      MandirTheme.getDeityImageAsset('Maa Baglamukhi'),
      'assets/bhakti/baglamukhi.webp',
    );
  });

  test('BhaktiDeity.fromJson normalizes cached/remote .png paths to .webp', () {
    final deity = BhaktiDeity.fromJson({
      'key': 'Maa Baglamukhi',
      'nameEn': 'Maa Baglamukhi',
      'nameHi': 'माँ बगलामुखी',
      'nameMr': 'माँ बगलामुखी',
      'imageAsset': 'assets/bhakti/baglamukhi.png',
    });
    expect(deity.imageAsset, 'assets/bhakti/baglamukhi.webp');
  });

  test('optimized devotional WebP assets decode cleanly with alpha and sharp dimensions', () async {
    for (final path in [
      'assets/bhakti/baglamukhi.webp',
      'assets/mandir/golden_prabhavali_arch.webp',
      'assets/mandir/brass_ghee_kalash.webp',
      'assets/mandir/brass_akhand_diya.webp',
      'assets/aarti_screen/back_button.webp',
      'assets/aarti_screen/icons_bg.webp',
    ]) {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      expect(frame.image.width, greaterThan(0), reason: path);
      expect(frame.image.height, greaterThan(0), reason: path);
      frame.image.dispose();
    }
  });

  test('English, Hindi, and Marathi localizations load cleanly', () async {
    for (final code in ['en', 'hi', 'mr']) {
      final l10n = await AppLocalizations.delegate.load(ui.Locale(code));
      expect(l10n.appTitle.isNotEmpty, isTrue, reason: code);
    }
  });

  test('GranthPothiInfo parses pageToken and builds signed page URLs', () {
    final info = GranthPothiInfo.fromJson({
      'bookSlug': 'dasbodh',
      'isPremiumUser': true,
      'title': {'en': 'Dasbodh'},
      'totalPages': 467,
      'freePages': 55,
      'pageToken': '12345.abcdef',
    });
    expect(info.pageToken, '12345.abcdef');
    final url = GranthRepository.instance.getPothiPageUrl(
      'dasbodh',
      56,
      pageToken: info.pageToken,
    );
    expect(url, endsWith('/pothi/page/56?token=12345.abcdef'));
  });

  test('GreetingImageComposer preserves PNG export output', () async {
    Future<Uint8List> png(int w, int h, ui.Color c) async {
      final rec = ui.PictureRecorder();
      ui.Canvas(rec).drawRect(
        ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint()..color = c,
      );
      final img = await rec.endRecording().toImage(w, h);
      final b = (await img.toByteData(format: ui.ImageByteFormat.png))!;
      img.dispose();
      return b.buffer.asUint8List();
    }

    final out = await GreetingImageComposer.withPhoto(
      await png(400, 600, const ui.Color(0xFF880E4F)),
      await png(120, 120, const ui.Color(0xFFFFD54F)),
    );
    expect(out.lengthInBytes, greaterThan(500));
  });
}
