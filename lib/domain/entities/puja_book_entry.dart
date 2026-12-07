/// Structured kinds in BhaktiDhara's Puja Paddhati & Nitya Sangrah library.
enum PujaBookKind { aarti, vrat, tyohar, chalisa, mantra, katha }

/// A single devotional guide, ritual paddhati, katha, mantra, or classical hymn.
///
/// Structured guides provide trilingual timing, interactive samagri checklists,
/// step-by-step vidhi, a key sankalp/dhyan mantra, and householder guidance,
/// while still exposing complete localized plain text via [bodyHi], [bodyMr],
/// [bodyEn], and [bodyFor] for search, export, and content-rights checks.
class PujaBookEntry {
  const PujaBookEntry({
    required this.id,
    required this.kind,
    required this.titleHi,
    required this.titleMr,
    required this.titleEn,
    required String bodyHi,
    required String bodyMr,
    required String bodyEn,
    this.subtitleHi = '',
    this.subtitleMr = '',
    this.subtitleEn = '',
    this.timingHi = '',
    this.timingMr = '',
    this.timingEn = '',
    this.samagriHi = const [],
    this.samagriMr = const [],
    this.samagriEn = const [],
    this.stepsHi = const [],
    this.stepsMr = const [],
    this.stepsEn = const [],
    this.sankalpMantra = '',
    this.guidanceHi = '',
    this.guidanceMr = '',
    this.guidanceEn = '',
  }) : _overviewHi = bodyHi,
       _overviewMr = bodyMr,
       _overviewEn = bodyEn;

  final String id;
  final PujaBookKind kind;
  final String titleHi;
  final String titleMr;
  final String titleEn;
  final String subtitleHi;
  final String subtitleMr;
  final String subtitleEn;
  final String timingHi;
  final String timingMr;
  final String timingEn;
  final List<String> samagriHi;
  final List<String> samagriMr;
  final List<String> samagriEn;
  final List<String> stepsHi;
  final List<String> stepsMr;
  final List<String> stepsEn;
  final String sankalpMantra;
  final String guidanceHi;
  final String guidanceMr;
  final String guidanceEn;
  final String _overviewHi;
  final String _overviewMr;
  final String _overviewEn;

  bool get isStructured =>
      timingHi.isNotEmpty ||
      samagriHi.isNotEmpty ||
      stepsHi.isNotEmpty ||
      guidanceHi.isNotEmpty;

  String get bodyHi => _compose(
    overview: _overviewHi,
    timing: timingHi,
    samagri: samagriHi,
    steps: stepsHi,
    mantra: sankalpMantra,
    guidance: guidanceHi,
    timingHeading: 'शुभ समय व तिथि',
    samagriHeading: 'पूजा सामग्री',
    stepsHeading: 'पूजा विधि क्रम',
    mantraHeading: 'संकल्प / ध्यान मंत्र',
    guidanceHeading: 'विशेष ध्यान व नियम',
  );

  String get bodyMr => _compose(
    overview: _overviewMr,
    timing: timingMr,
    samagri: samagriMr,
    steps: stepsMr,
    mantra: sankalpMantra,
    guidance: guidanceMr,
    timingHeading: 'शुभ वेळ व तिथी',
    samagriHeading: 'पूजा साहित्य',
    stepsHeading: 'पूजा विधी क्रम',
    mantraHeading: 'संकल्प / ध्यान मंत्र',
    guidanceHeading: 'महत्त्वाचे नियम व सूचना',
  );

  String get bodyEn => _compose(
    overview: _overviewEn,
    timing: timingEn,
    samagri: samagriEn,
    steps: stepsEn,
    mantra: sankalpMantra,
    guidance: guidanceEn,
    timingHeading: 'Tithi & Auspicious Timing',
    samagriHeading: 'Puja Samagri Checklist',
    stepsHeading: 'Step-by-Step Vidhi',
    mantraHeading: 'Key Sankalp / Dhyan Mantra',
    guidanceHeading: 'Household Guidance',
  );

  String titleFor(String lang) => switch (lang) {
    'en' => titleEn,
    'mr' => titleMr.isNotEmpty ? titleMr : titleHi,
    _ => titleHi,
  };

  String subtitleFor(String lang) => switch (lang) {
    'en' => subtitleEn,
    'mr' => subtitleMr.isNotEmpty ? subtitleMr : subtitleHi,
    _ => subtitleHi,
  };

  String overviewFor(String lang) => switch (lang) {
    'en' => _overviewEn.trim().isNotEmpty ? _overviewEn : _overviewHi,
    'mr' => _overviewMr.trim().isNotEmpty ? _overviewMr : _overviewHi,
    _ => _overviewHi,
  };

  String timingFor(String lang) => switch (lang) {
    'en' => timingEn,
    'mr' => timingMr.isNotEmpty ? timingMr : timingHi,
    _ => timingHi,
  };

  List<String> samagriFor(String lang) => switch (lang) {
    'en' => samagriEn.isNotEmpty ? samagriEn : samagriHi,
    'mr' => samagriMr.isNotEmpty ? samagriMr : samagriHi,
    _ => samagriHi,
  };

  List<String> stepsFor(String lang) => switch (lang) {
    'en' => stepsEn.isNotEmpty ? stepsEn : stepsHi,
    'mr' => stepsMr.isNotEmpty ? stepsMr : stepsHi,
    _ => stepsHi,
  };

  String guidanceFor(String lang) => switch (lang) {
    'en' => guidanceEn,
    'mr' => guidanceMr.isNotEmpty ? guidanceMr : guidanceHi,
    _ => guidanceHi,
  };

  String bodyFor(String lang) => switch (lang) {
    'en' => bodyEn.trim().isNotEmpty ? bodyEn : bodyHi,
    'mr' => bodyMr.trim().isNotEmpty ? bodyMr : bodyHi,
    _ => bodyHi,
  };

  static String _compose({
    required String overview,
    required String timing,
    required List<String> samagri,
    required List<String> steps,
    required String mantra,
    required String guidance,
    required String timingHeading,
    required String samagriHeading,
    required String stepsHeading,
    required String mantraHeading,
    required String guidanceHeading,
  }) {
    final parts = <String>[];
    final cleanOverview = overview.trim();
    if (cleanOverview.isNotEmpty) parts.add(cleanOverview);
    if (timing.trim().isNotEmpty) {
      parts.add('$timingHeading\n${timing.trim()}');
    }
    if (samagri.isNotEmpty) {
      parts.add(
        '$samagriHeading\n${samagri.map((item) => '• $item').join('\n')}',
      );
    }
    if (steps.isNotEmpty) {
      final numbered = <String>[
        for (var i = 0; i < steps.length; i++) '${i + 1}. ${steps[i]}',
      ];
      parts.add('$stepsHeading\n${numbered.join('\n')}');
    }
    if (mantra.trim().isNotEmpty) {
      parts.add('$mantraHeading\n${mantra.trim()}');
    }
    if (guidance.trim().isNotEmpty) {
      parts.add('$guidanceHeading\n${guidance.trim()}');
    }
    return parts.join('\n\n');
  }
}
