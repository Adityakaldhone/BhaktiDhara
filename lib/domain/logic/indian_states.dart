/// Curated Indian state metadata and neighbour adjacency for state-first
/// devotional discovery. Never inferred from app UI language.
class IndianStateInfo {
  const IndianStateInfo({
    required this.code,
    required this.nameEn,
    required this.nameHi,
    required this.nameMr,
    required this.neighbors,
    this.aliases = const [],
  });

  final String code;
  final String nameEn;
  final String nameHi;
  final String nameMr;
  final List<String> neighbors;
  final List<String> aliases;

  String label(String localeCode) => switch (localeCode) {
    'hi' => nameHi,
    'mr' => nameMr,
    _ => nameEn,
  };
}

const List<IndianStateInfo> kIndianStates = [
  IndianStateInfo(
    code: 'MH',
    nameEn: 'Maharashtra',
    nameHi: 'महाराष्ट्र',
    nameMr: 'महाराष्ट्र',
    neighbors: ['GJ', 'MP', 'CG', 'TG', 'KA', 'GA'],
  ),
  IndianStateInfo(
    code: 'GJ',
    nameEn: 'Gujarat',
    nameHi: 'गुजरात',
    nameMr: 'गुजरात',
    neighbors: ['RJ', 'MP', 'MH'],
  ),
  IndianStateInfo(
    code: 'RJ',
    nameEn: 'Rajasthan',
    nameHi: 'राजस्थान',
    nameMr: 'राजस्थान',
    neighbors: ['GJ', 'MP', 'UP', 'HR', 'PB'],
  ),
  IndianStateInfo(
    code: 'UK',
    nameEn: 'Uttarakhand',
    nameHi: 'उत्तराखंड',
    nameMr: 'उत्तराखंड',
    neighbors: ['UP', 'HP', 'HR'],
    aliases: ['UT', 'Uttaranchal'],
  ),
  IndianStateInfo(
    code: 'UP',
    nameEn: 'Uttar Pradesh',
    nameHi: 'उत्तर प्रदेश',
    nameMr: 'उत्तर प्रदेश',
    neighbors: ['UK', 'HR', 'DL', 'RJ', 'MP', 'CG', 'JH', 'BR'],
  ),
  IndianStateInfo(
    code: 'MP',
    nameEn: 'Madhya Pradesh',
    nameHi: 'मध्य प्रदेश',
    nameMr: 'मध्य प्रदेश',
    neighbors: ['UP', 'RJ', 'GJ', 'MH', 'CG'],
  ),
  IndianStateInfo(
    code: 'KA',
    nameEn: 'Karnataka',
    nameHi: 'कर्नाटक',
    nameMr: 'कर्नाटक',
    neighbors: ['MH', 'GA', 'KL', 'TN', 'AP', 'TG'],
  ),
  IndianStateInfo(
    code: 'GA',
    nameEn: 'Goa',
    nameHi: 'गोवा',
    nameMr: 'गोवा',
    neighbors: ['MH', 'KA'],
  ),
  IndianStateInfo(
    code: 'AP',
    nameEn: 'Andhra Pradesh',
    nameHi: 'आंध्र प्रदेश',
    nameMr: 'आंध्र प्रदेश',
    neighbors: ['TG', 'KA', 'TN', 'OD', 'CG'],
  ),
  IndianStateInfo(
    code: 'TG',
    nameEn: 'Telangana',
    nameHi: 'तेलंगाना',
    nameMr: 'तेलंगणा',
    neighbors: ['MH', 'KA', 'AP', 'CG'],
    aliases: ['TS'],
  ),
  IndianStateInfo(
    code: 'HP',
    nameEn: 'Himachal Pradesh',
    nameHi: 'हिमाचल प्रदेश',
    nameMr: 'हिमाचल प्रदेश',
    neighbors: ['UK', 'HR', 'PB', 'UP'],
  ),
  IndianStateInfo(
    code: 'HR',
    nameEn: 'Haryana',
    nameHi: 'हरियाणा',
    nameMr: 'हरियाणा',
    neighbors: ['PB', 'HP', 'UK', 'UP', 'DL', 'RJ'],
  ),
  IndianStateInfo(
    code: 'PB',
    nameEn: 'Punjab',
    nameHi: 'पंजाब',
    nameMr: 'पंजाब',
    neighbors: ['HP', 'HR', 'RJ'],
  ),
  IndianStateInfo(
    code: 'DL',
    nameEn: 'Delhi',
    nameHi: 'दिल्ली',
    nameMr: 'दिल्ली',
    neighbors: ['HR', 'UP'],
    aliases: ['New Delhi', 'NCT of Delhi'],
  ),
  IndianStateInfo(
    code: 'CG',
    nameEn: 'Chhattisgarh',
    nameHi: 'छत्तीसगढ़',
    nameMr: 'छत्तीसगड',
    neighbors: ['MP', 'UP', 'JH', 'OD', 'AP', 'TG', 'MH'],
    aliases: ['CT'],
  ),
  IndianStateInfo(
    code: 'BR',
    nameEn: 'Bihar',
    nameHi: 'बिहार',
    nameMr: 'बिहार',
    neighbors: ['UP', 'JH', 'WB'],
  ),
  IndianStateInfo(
    code: 'JH',
    nameEn: 'Jharkhand',
    nameHi: 'झारखंड',
    nameMr: 'झारखंड',
    neighbors: ['BR', 'UP', 'CG', 'OD', 'WB'],
  ),
  IndianStateInfo(
    code: 'WB',
    nameEn: 'West Bengal',
    nameHi: 'पश्चिम बंगाल',
    nameMr: 'पश्चिम बंगाल',
    neighbors: ['OD', 'JH', 'BR', 'AS'],
  ),
  IndianStateInfo(
    code: 'OD',
    nameEn: 'Odisha',
    nameHi: 'ओडिशा',
    nameMr: 'ओडिशा',
    neighbors: ['WB', 'JH', 'CG', 'AP'],
    aliases: ['OR', 'Orissa'],
  ),
  IndianStateInfo(
    code: 'TN',
    nameEn: 'Tamil Nadu',
    nameHi: 'तमिलनाडु',
    nameMr: 'तमिळनाडू',
    neighbors: ['KL', 'KA', 'AP'],
  ),
  IndianStateInfo(
    code: 'KL',
    nameEn: 'Kerala',
    nameHi: 'केरल',
    nameMr: 'केरळ',
    neighbors: ['KA', 'TN'],
  ),
  IndianStateInfo(
    code: 'AS',
    nameEn: 'Assam',
    nameHi: 'असम',
    nameMr: 'आसाम',
    neighbors: ['WB'],
  ),
];

final Map<String, IndianStateInfo> kIndianStatesByCode = {
  for (final s in kIndianStates) s.code: s,
};

/// Resolves an ISO state code, English/Hindi/Marathi state name, or alias
/// into a canonical two-letter code (`MH`, `GJ`, ...), or `null` if unknown.
String? normalizeIndianStateCode(String? raw) {
  final clean = (raw ?? '').trim();
  if (clean.isEmpty) return null;
  final upper = clean.toUpperCase();
  if (kIndianStatesByCode.containsKey(upper)) return upper;

  final lower = clean.toLowerCase();
  for (final state in kIndianStates) {
    if (state.nameEn.toLowerCase() == lower ||
        state.nameHi.toLowerCase() == lower ||
        state.nameMr.toLowerCase() == lower ||
        state.aliases.any((a) => a.toLowerCase() == lower)) {
      return state.code;
    }
  }
  return null;
}

IndianStateInfo? findIndianState(String? codeOrName) {
  final code = normalizeIndianStateCode(codeOrName);
  return code == null ? null : kIndianStatesByCode[code];
}

List<String> neighborStateCodes(String? stateCode) {
  final info = findIndianState(stateCode);
  return info?.neighbors ?? const [];
}
