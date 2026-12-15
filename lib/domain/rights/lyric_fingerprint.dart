import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../entities/lyric_stanza.dart';

/// Text-version fingerprint shared with `backend/app/rights/textnorm.py`.
///
/// Only whitespace is normalised (Unicode White_Space set, identical to the
/// Python list); wording, punctuation and verse order are kept, so any change
/// in the words gives a different digest and needs a fresh review.
const String kRightsWhitespaceChars =
    '\u0009\u000a\u000b\u000c\u000d\u0020\u0085\u00a0\u1680'
    '\u2000\u2001\u2002\u2003\u2004\u2005\u2006\u2007\u2008\u2009\u200a'
    '\u2028\u2029\u202f\u205f\u3000';

final RegExp _whitespaceRun = RegExp(
  '[${kRightsWhitespaceChars.codeUnits.map((c) => '\\u${c.toRadixString(16).padLeft(4, '0')}').join()}]+',
);
final RegExp _edgeSpaces = RegExp(r'^ +| +$');

/// Collapses whitespace runs to one space and strips edge spaces only
/// (`String.trim` would also drop U+FEFF, which Python keeps).
String normalizeRightsWhitespace(String text) =>
    text.replaceAll(_whitespaceRun, ' ').replaceAll(_edgeSpaces, '');

String canonicalLyricText(Iterable<String> stanzas) =>
    stanzas.map(normalizeRightsWhitespace).where((s) => s.isNotEmpty).join(' ');

/// First 32 hex chars of sha256(canonical text). Empty when there is no text.
String lyricPageDigest(Iterable<String> stanzas) {
  final canonical = canonicalLyricText(stanzas);
  if (canonical.isEmpty) return '';
  return sha256.convert(utf8.encode(canonical)).toString().substring(0, 32);
}

final _originalDigestCache = Expando<String>();
final _romanDigestCache = Expando<String>();

/// Digest of the original-script text of [lyrics], cached per list instance.
String originalDigestOf(List<LyricStanza> lyrics) {
  if (lyrics.isEmpty) return '';
  return _originalDigestCache[lyrics] ??= lyricPageDigest(
    lyrics.map((s) => s.devanagari),
  );
}

/// Fills the digest caches for [lists] in one batch, hashing with [run]
/// (a background isolate in the app), so the first rights check on a large
/// catalog doesn't hash every lyric on the UI thread.
Future<void> warmLyricDigests(
  Iterable<List<LyricStanza>> lists,
  Future<List<List<String>>> Function(
    List<List<String>> Function(List<List<List<String>>>) fn,
    List<List<List<String>>> input,
  ) run,
) async {
  final pending = [
    for (final l in lists)
      if (l.isNotEmpty && (_originalDigestCache[l] == null || _romanDigestCache[l] == null)) l,
  ];
  if (pending.isEmpty) return;
  final input = [
    for (final l in pending)
      [
        [for (final s in l) s.devanagari],
        [for (final s in l) s.transliteration],
      ],
  ];
  try {
    final digests = await run(_digestBatch, input);
    for (var i = 0; i < pending.length; i++) {
      _originalDigestCache[pending[i]] ??= digests[i][0];
      _romanDigestCache[pending[i]] ??= digests[i][1];
    }
  } catch (_) {
    // The lazy per-item path computes anything left uncached.
  }
}

List<List<String>> _digestBatch(List<List<List<String>>> pages) => [
  for (final p in pages) [lyricPageDigest(p[0]), lyricPageDigest(p[1])],
];

/// Digest of the Roman (transliteration) text of [lyrics], cached per list.
String romanDigestOf(List<LyricStanza> lyrics) {
  if (lyrics.isEmpty) return '';
  return _romanDigestCache[lyrics] ??= lyricPageDigest(
    lyrics.map((s) => s.transliteration),
  );
}
