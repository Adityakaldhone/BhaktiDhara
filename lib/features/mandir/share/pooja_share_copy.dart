import 'package:flutter/foundation.dart';

import '../../../domain/entities/bhakti_deity.dart';

/// Approved display name for a shared pooja card, in the app's language.
class DeityShareName {
  const DeityShareName({
    required this.displayName,
    required this.missingLocales,
    required this.usedFallback,
  });

  /// Catalog name to print. Null when the only available string is an
  /// internal id or localization key.
  final String? displayName;

  /// Locale codes whose catalog field is empty or, for Hindi and Marathi,
  /// contains no Devanagari. The bundled catalog is expected to have none.
  final List<String> missingLocales;

  /// True when [displayName] is the English catalog name because the
  /// requested language had no approved name.
  final bool usedFallback;
}

/// Mandir share copy. [lang] is the in-app language (`en`, `hi`, `mr`),
/// not the phone language.
class PoojaShareCopy {
  const PoojaShareCopy(this.lang);

  final String lang;

  static final Set<String> _flagged = <String>{};
  static final RegExp _devanagari = RegExp(r'[\u0900-\u097F]');
  static final RegExp _internalId = RegExp(r'^[a-z0-9_.]+$');

  String _t({required String en, required String hi, required String mr}) => switch (lang) {
    'hi' => hi,
    'mr' => mr,
    _ => en,
  };

  String get shareMyPooja => _t(
    en: 'Share my pooja',
    hi: 'मेरी पूजा शेयर करें',
    mr: 'माझी पूजा शेअर करा',
  );

  String get nityaLine => _t(
    en: 'My Nitya Pooja',
    hi: 'मेरी नित्य पूजा',
    mr: 'माझी नित्य पूजा',
  );

  String get share => _t(en: 'Share', hi: 'शेयर करें', mr: 'शेअर करा');

  String get copyCaption => _t(
    en: 'Copy caption & link',
    hi: 'कैप्शन और लिंक कॉपी करें',
    mr: 'कॅप्शन आणि लिंक कॉपी करा',
  );

  String get copied => _t(
    en: 'Caption and link copied',
    hi: 'कैप्शन और लिंक कॉपी हो गया',
    mr: 'कॅप्शन आणि लिंक कॉपी झाला',
  );

  String get copyFailed => _t(
    en: 'Could not copy. Please try again.',
    hi: 'कॉपी नहीं हो सका। फिर कोशिश करें।',
    mr: 'कॉपी झाले नाही. पुन्हा प्रयत्न करा.',
  );

  String get preparing => _t(
    en: 'Preparing your pooja card…',
    hi: 'आपकी पूजा का चित्र बन रहा है…',
    mr: 'तुमच्या पूजेचे चित्र तयार होत आहे…',
  );

  String get captureFailed => _t(
    en: 'Could not prepare the image. Your pooja is still here.',
    hi: 'चित्र नहीं बन सका। आपकी पूजा यहीं है।',
    mr: 'चित्र तयार झाले नाही. तुमची पूजा तशीच आहे.',
  );

  String get artworkLoading => _t(
    en: 'The deity picture is still loading. Check your internet and try again.',
    hi: 'देवता का चित्र अभी आ रहा है। इंटरनेट देखें और फिर कोशिश करें।',
    mr: 'देवाचे चित्र अजून येत आहे. इंटरनेट तपासा आणि पुन्हा प्रयत्न करा.',
  );

  String get retry => _t(en: 'Try again', hi: 'फिर कोशिश करें', mr: 'पुन्हा प्रयत्न करा');

  String get close => _t(en: 'Close', hi: 'बंद करें', mr: 'बंद करा');

  String get previewTitle => shareMyPooja;

  String get shareFailed => _t(
    en: 'Could not open sharing. You can still copy the caption.',
    hi: 'शेयर नहीं खुल सका। कैप्शन फिर भी कॉपी कर सकते हैं।',
    mr: 'शेअर उघडले नाही. कॅप्शन कॉपी करू शकता.',
  );

  String get shareHint => _t(
    en: 'Send this to WhatsApp, Status, or any other app. If the words do not appear there, copy them and paste.',
    hi: 'इसे WhatsApp, स्टेटस या किसी और ऐप पर भेजें। शब्द न दिखें तो कॉपी करके चिपकाएँ।',
    mr: 'हे WhatsApp, स्टेटस किंवा दुसऱ्या अ‍ॅपवर पाठवा. शब्द दिसले नाहीत तर कॉपी करून चिकटवा.',
  );

  String get nameUnavailable => _t(
    en: 'This deity’s name is not ready to share yet.',
    hi: 'इस देवता का नाम अभी शेयर करने के लिए तैयार नहीं है।',
    mr: 'या देवाचे नाव अजून शेअर करण्यासाठी तयार नाही.',
  );

  String get cardSemantics => _t(
    en: 'Pooja card',
    hi: 'पूजा का चित्र',
    mr: 'पूजेचे चित्र',
  );

  /// Caption sent with the image. The download link is always the last line.
  String caption(String deityName, String appLink) => switch (lang) {
    'hi' => '🙏 मेरी नित्य पूजा\nआज के दर्शन: $deityName\nभक्तिधारा में अपना मंदिर सजाएँ।\n$appLink',
    'mr' => '🙏 माझी नित्य पूजा\nआजचे दर्शन: $deityName\nभक्तिधारामध्ये तुमचे देवघर सजवा.\n$appLink',
    _ => "🙏 My Nitya Pooja\nToday's darshan: $deityName\nCreate your own mandir in BhaktiDhara.\n$appLink",
  };

  static List<String> missingLocales(BhaktiDeity deity) => resolve(deity, 'en').missingLocales;

  /// Catalog name for [lang]. Never returns [BhaktiDeity.key] when that key
  /// is an internal id, and never invents a name.
  static DeityShareName resolve(BhaktiDeity deity, String lang) {
    final code = lang == 'hi' || lang == 'mr' ? lang : 'en';
    final missing = <String>[
      for (final locale in const ['en', 'hi', 'mr'])
        if (_localeMissing(deity, locale)) locale,
    ];

    final requested = _field(deity, code);
    var usedFallback = false;
    var candidate = requested;
    if (candidate.isEmpty || _isInternalId(candidate)) {
      usedFallback = code != 'en';
      candidate = _field(deity, 'en');
    }
    if (candidate.isEmpty || _isInternalId(candidate)) {
      _flag(deity, code, missing, refused: true);
      return DeityShareName(displayName: null, missingLocales: missing, usedFallback: true);
    }
    if (code != 'en' && candidate != requested) usedFallback = true;
    if (missing.isNotEmpty) _flag(deity, code, missing, refused: false);
    return DeityShareName(
      displayName: candidate,
      missingLocales: missing,
      usedFallback: usedFallback,
    );
  }

  static String _field(BhaktiDeity deity, String locale) => switch (locale) {
    'hi' => deity.nameHi.trim(),
    'mr' => deity.nameMr.trim(),
    _ => deity.nameEn.trim(),
  };

  static bool _localeMissing(BhaktiDeity deity, String locale) {
    final value = _field(deity, locale);
    if (value.isEmpty || _isInternalId(value)) return true;
    if (locale != 'en' && !_devanagari.hasMatch(value)) return true;
    return false;
  }

  static bool _isInternalId(String value) => _internalId.hasMatch(value);

  static void _flag(BhaktiDeity deity, String lang, List<String> missing, {required bool refused}) {
    final token = '${deity.key}|$lang|${missing.join(',')}|$refused';
    if (!_flagged.add(token)) return;
    if (refused) {
      debugPrint(
        '[PoojaShare] No approved display name for "${deity.key}" ($lang). '
        'The internal id will not be shown.',
      );
      return;
    }
    debugPrint(
      '[PoojaShare] Missing deity name for "${deity.key}" in ${missing.join(', ')}. '
      'Using the catalog fallback.',
    );
  }
}
