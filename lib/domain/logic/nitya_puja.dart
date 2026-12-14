/// The five steps of the daily Nitya Puja sankalp offered in the Mandir, and
/// how far today's sevas have got. Shared by the Mandir and the Today screen
/// so both always show the same count.
library;

/// SharedPreferences keys the Mandir uses for today's sevas.
const kNityaSevasDateKey = 'mandir_sevas_date';
const kNityaSevasListKey = 'mandir_sevas_today';

const int nityaPujaSteps = 5;

/// `2026-12-14` style key for [now]'s calendar day.
String nityaDayKey(DateTime now) =>
    '${now.year}-${now.month.toString().padLeft(2, '0')}-'
    '${now.day.toString().padLeft(2, '0')}';

enum NityaStep { diya, adorn, sound, aarti, naivedya }

/// Which sevas satisfy each step. Tilak is kept for progress saved by
/// versions that still offered it.
const Map<NityaStep, Set<String>> _stepSevas = {
  NityaStep.diya: {'ghee'},
  NityaStep.adorn: {'pushpanjali', 'jalabhishek', 'dugdhabhishek', 'tilak'},
  NityaStep.sound: {'ghanta', 'shankh'},
  NityaStep.aarti: {'aarti'},
  NityaStep.naivedya: {'naivedya'},
};

/// Steps completed today, in sankalp order.
List<NityaStep> completedNityaSteps(Iterable<String> sevas) {
  final done = sevas.toSet();
  return [
    for (final step in NityaStep.values)
      if (_stepSevas[step]!.any(done.contains)) step,
  ];
}

int nityaPujaCount(Iterable<String> sevas) => completedNityaSteps(sevas).length;

/// The first step not yet done today, or null when all five are complete.
NityaStep? nextNityaStep(Iterable<String> sevas) {
  final done = completedNityaSteps(sevas).toSet();
  for (final step in NityaStep.values) {
    if (!done.contains(step)) return step;
  }
  return null;
}

String nityaStepLabel(NityaStep step, String lang) {
  String t(String mr, String hi, String en) =>
      lang == 'en' ? en : (lang == 'hi' ? hi : mr);
  return switch (step) {
    NityaStep.diya => t('दीप लावा', 'दीप जलाएँ', 'Light the diya'),
    NityaStep.adorn => t('फुले वाहा', 'फूल चढ़ाएँ', 'Offer flowers'),
    NityaStep.sound => t('घंटा वाजवा', 'घंटी बजाएँ', 'Ring the bell'),
    NityaStep.aarti => t('आरती करा', 'आरती करें', 'Do the aarti'),
    NityaStep.naivedya => t('नैवेद्य दाखवा', 'भोग लगाएँ', 'Offer naivedya'),
  };
}
