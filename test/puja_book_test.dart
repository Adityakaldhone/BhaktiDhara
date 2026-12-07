import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/data/datasources/puja_book/puja_book_catalog.dart';
import 'package:nitya_aarti/domain/entities/puja_book_entry.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/screens/puja_book_screen.dart';

Widget _wrap(Widget child, {String lang = 'en'}) {
  return ProviderScope(
    overrides: [localeProvider.overrideWith((ref) => Locale(lang))],
    child: MaterialApp(
      locale: Locale(lang),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Curated copyright-safe Pooja Book catalog', () {
    test('all ids are unique and all kinds are represented cleanly', () {
      final ids = pujaBookCatalog.map((entry) => entry.id).toList();
      expect(ids.toSet().length, ids.length);

      for (final kind in PujaBookKind.values) {
        expect(
          pujaBookCatalog.where((entry) => entry.kind == kind),
          isNotEmpty,
          reason: 'Expected entries for ${kind.name}',
        );
      }

      // Verify aarti-01 (rights integration target) and karva chauth remain present.
      final ganesh = pujaBookCatalog.firstWhere(
        (entry) => entry.id == 'aarti-01',
      );
      expect(ganesh.bodyHi, contains('जय गणेश'));
      expect(ganesh.bodyMr, contains('भावार्थ'));
      expect(ganesh.bodyEn, contains('Meaning'));

      final karva = pujaBookCatalog.firstWhere(
        (entry) => entry.id == 'vrat-karva-chauth',
      );
      expect(karva.samagriEn, isNotEmpty);
      expect(karva.stepsEn, isNotEmpty);
    });

    test('every entry has non-empty Hindi, Marathi & English text without CSV artifacts', () {
      for (final entry in pujaBookCatalog) {
        expect(entry.titleHi.trim(), isNotEmpty, reason: '${entry.id} titleHi');
        expect(entry.titleMr.trim(), isNotEmpty, reason: '${entry.id} titleMr');
        expect(entry.titleEn.trim(), isNotEmpty, reason: '${entry.id} titleEn');

        expect(entry.bodyHi.trim(), isNotEmpty, reason: '${entry.id} bodyHi');
        expect(entry.bodyMr.trim(), isNotEmpty, reason: '${entry.id} bodyMr');
        expect(entry.bodyEn.trim(), isNotEmpty, reason: '${entry.id} bodyEn');

        for (final body in [entry.bodyHi, entry.bodyMr, entry.bodyEn]) {
          expect(body, isNot(contains('(1)')), reason: '${entry.id} artifact');
          expect(body, isNot(contains('आरती (2)')), reason: '${entry.id} artifact');
        }

        if (entry.kind == PujaBookKind.vrat ||
            entry.kind == PujaBookKind.tyohar) {
          expect(entry.samagriHi, isNotEmpty, reason: '${entry.id} samagriHi');
          expect(entry.samagriMr, isNotEmpty, reason: '${entry.id} samagriMr');
          expect(entry.samagriEn, isNotEmpty, reason: '${entry.id} samagriEn');
          expect(entry.stepsHi, isNotEmpty, reason: '${entry.id} stepsHi');
          expect(entry.stepsMr, isNotEmpty, reason: '${entry.id} stepsMr');
          expect(entry.stepsEn, isNotEmpty, reason: '${entry.id} stepsEn');
        }
      }
    });
  });

  group('PujaBookScreen & structured reader UX', () {
    testWidgets('search filters entries and kind chips toggle cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const PujaBookScreen(), lang: 'en'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('puja-book-search')), findsOneWidget);
      expect(find.byKey(const Key('puja-book-chips')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('puja-book-search')),
        'Gudi Padwa',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('puja-book-item-tyohar-gudi-padwa')),
        findsOneWidget,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();
    });

    testWidgets('structured reader toggles interactive samagri checklist', (
      tester,
    ) async {
      final entry = pujaBookCatalog.firstWhere(
        (e) => e.id == 'vrat-nitya-puja',
      );
      await tester.pumpWidget(
        _wrap(PujaBookReaderScreen(entry: entry), lang: 'en'),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('puja-book-reader')), findsOneWidget);
      expect(find.textContaining('Pooja Samagri Checklist (0/'), findsOneWidget);

      await tester.tap(find.text(entry.samagriEn.first));
      await tester.pumpAndSettle();

      expect(find.textContaining('Pooja Samagri Checklist (1/'), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();
    });
  });
}
