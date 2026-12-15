import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a greeting image to the system share sheet. Needs no permissions:
/// the file lives in the app's own temp folder and is cleaned up next time.
class CardShareService {
  CardShareService._();

  static const _packageId = 'com.kaldhone.bhaktidhara';

  /// Direct Play Store link with install attribution — no redirect server to
  /// run, pay for, or secure.
  /// [medium] and [campaign] say what was shared, so installs are counted
  /// against it; they default to greeting images.
  static String playStoreLink({String medium = 'greeting_image', String campaign = 'greetings'}) {
    final referrer = Uri.encodeComponent(
      'utm_source=whatsapp&utm_medium=$medium&utm_campaign=$campaign',
    );
    return 'https://play.google.com/store/apps/details?id=$_packageId&referrer=$referrer';
  }

  static Future<ShareResultStatus> share({
    required Uint8List bytes,
    required String caption,
    String mimeType = 'image/png',
    String extension = 'png',
    Rect? origin,
  }) {
    return shareImageFile(
      bytes: bytes,
      text: '$caption\n${playStoreLink()}',
      fileStem: 'bhaktidhara_greeting',
      mimeType: mimeType,
      extension: extension,
      origin: origin,
    );
  }

  /// Shares [bytes] with [text] exactly as given. The file stays in the app
  /// temp folder, so this does not ask for gallery or storage access.
  static Future<ShareResultStatus> shareImageFile({
    required Uint8List bytes,
    required String text,
    required String fileStem,
    String mimeType = 'image/png',
    String extension = 'png',
    Rect? origin,
  }) async {
    final name = '${fileStem}_${DateTime.now().millisecondsSinceEpoch}.$extension';
    final XFile file;
    if (kIsWeb) {
      file = XFile.fromData(bytes, mimeType: mimeType, name: name);
    } else {
      final dir = Directory('${(await getTemporaryDirectory()).path}/status_cards');
      await dir.create(recursive: true);
      await _cleanOldCards(dir);
      final path = '${dir.path}/$name';
      await File(path).writeAsBytes(bytes, flush: true);
      file = XFile(path, mimeType: mimeType, name: name);
    }

    final result = await SharePlus.instance.share(
      ShareParams(
        files: [file],
        text: text,
        sharePositionOrigin: _validOrigin(origin),
      ),
    );
    return result.status;
  }

  static Rect? _validOrigin(Rect? origin) {
    if (origin == null || origin.width < 1 || origin.height < 1) return null;
    return origin;
  }

  static Future<void> _cleanOldCards(Directory dir) async {
    final cutoff = DateTime.now().subtract(const Duration(hours: 6));
    try {
      await for (final entity in dir.list()) {
        if (entity is File && (await entity.lastModified()).isBefore(cutoff)) {
          await entity.delete();
        }
      }
    } catch (_) {
      // The OS may clear temp files itself; nothing to do.
    }
  }
}
