import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/data/datasources/bundled_aarti_catalog.dart';
import 'package:nitya_aarti/data/datasources/catalog.dart';
import 'package:nitya_aarti/presentation/providers/aarti_providers.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';

void main() {
  test('Search in English', () {
    final hanuman = kDevotionalCatalog.firstWhere((i) => i.id == 'hanuman_chalisa');
    expect(matchAartiSearch(hanuman, 'hanuman'), isTrue);
    expect(matchAartiSearch(hanuman, 'chalisa'), isTrue);
    expect(matchAartiSearch(hanuman, 'hariharan'), isTrue);
    expect(matchAartiSearch(hanuman, 'bajrangbali'), isTrue);
  });

  test('Search in Hindi (Devanagari)', () {
    final ganesh = kDevotionalCatalog.firstWhere((i) => i.id == 'ganesh_aarti');
    expect(matchAartiSearch(ganesh, 'गणेश'), isTrue);
    expect(matchAartiSearch(ganesh, 'सुखकर्ता'), isTrue);
    expect(matchAartiSearch(ganesh, 'आरती'), isTrue);
  });

  test('Hindi भजन query matches English Bhajan-tagged items via type label', () {
    final shivaBhajan = bundledAartiCatalog.firstWhere((i) => i.id == 'shiva_yt_17');
    expect(matchAartiSearch(shivaBhajan, 'भजन'), isTrue);
    expect(matchAartiSearch(shivaBhajan, 'bhajan'), isTrue);

    final hanumanBhajan =
        bundledAartiCatalog.firstWhere((i) => i.id == 'hanuman_yt_13');
    expect(matchAartiSearch(hanumanBhajan, 'भजन'), isTrue);

    final aarti = kDevotionalCatalog.firstWhere((i) => i.id == 'ganesh_aarti');
    expect(matchAartiSearch(aarti, 'भजन'), isFalse);
  });

  test('Search in Marathi', () {
    final ganesh = kDevotionalCatalog.firstWhere((i) => i.id == 'ganesh_aarti');
    expect(matchAartiSearch(ganesh, 'गणपती'), isTrue);
    expect(matchAartiSearch(ganesh, 'बाप्पा'), isTrue);

    final shiv = kDevotionalCatalog.firstWhere((i) => i.id == 'shiv_aarti');
    expect(matchAartiSearch(shiv, 'महादेव'), isTrue);
  });

  test('Search by lyric stanza transliteration and devanagari', () {
    final hanuman = kDevotionalCatalog.firstWhere((i) => i.id == 'hanuman_chalisa');
    expect(matchAartiSearch(hanuman, 'Saroj Raj'), isTrue);
    expect(matchAartiSearch(hanuman, 'पवन कुमार'), isTrue);
  });

  test('Device locale detection defaults to Hindi or Marathi, never English', () {
    final locale = getInitialDeviceLocale();
    expect(['mr', 'hi'], contains(locale.languageCode));
  });
}
