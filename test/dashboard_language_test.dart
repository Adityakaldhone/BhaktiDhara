import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/core/design/glass_tab_bar.dart';
import 'package:nitya_aarti/features/voice_agent/presentation/widgets/floating_bhakti_orb.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/screens/dashboard_screen.dart';
import 'package:nitya_aarti/presentation/widgets/remote_notices.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  // The voice orb continuously animates while the dashboard is visible.
  Future<void> pumpDashboard(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump();
  }

  /// Lets glass springs and sheet transitions finish.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Widget app({
    required Locale locale,
    ProviderContainer? container,
  }) {
    Widget material(Locale l) => MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
      locale: l,
      home: const MandirDashboardScreen(),
    );
    if (container != null) {
      return UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) => material(ref.watch(localeProvider)),
        ),
      );
    }
    return ProviderScope(
      overrides: [localeProvider.overrideWith((ref) => locale)],
      child: material(locale),
    );
  }

  group('Dashboard tabs & settings', () {
    testWidgets(
      'Dashboard has 5 glass tabs (आज, आरती, मंदिर, पंचांग, ग्रंथ)',
      (WidgetTester tester) async {
        await tester.pumpWidget(app(locale: const Locale('mr')));
        await pumpDashboard(tester);

        final bar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
        expect(bar.items.map((i) => i.label).toList(), [
          'आज',
          'आरती',
          'मंदिर',
          'पंचांग',
          'ग्रंथ',
        ]);
        expect(bar.selected, 0);
        expect(find.byType(BottomNavigationBar), findsNothing);

        // Today's header: bell and gear, no language dropdown or See All.
        expect(find.byType(HomeNotificationsButton), findsOneWidget);
        expect(find.byKey(const Key('today-settings')), findsOneWidget);
        expect(find.text('भाषा: मराठी'), findsNothing);
        expect(find.text('सर्व पहा'), findsNothing);

        // Bhakti AI orb is hidden for this release
        expect(find.byType(FloatingBhaktiOrb), findsNothing);
      },
    );

    testWidgets('The settings sheet changes the app language', (
      WidgetTester tester,
    ) async {
      final container = ProviderContainer(
        overrides: [localeProvider.overrideWith((ref) => const Locale('mr'))],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        app(locale: const Locale('mr'), container: container),
      );
      await pumpDashboard(tester);

      await tester.tap(find.byKey(const Key('today-settings')));
      await settle(tester);
      expect(find.byKey(const Key('settings-sheet')), findsOneWidget);
      expect(find.text('सेटिंग्ज'), findsOneWidget);

      // The language row shows the current language and opens the choices.
      expect(
        find.descendant(
          of: find.byKey(const Key('settings-language')),
          matching: find.text('मराठी'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('settings-language')));
      await settle(tester);
      expect(find.byKey(const Key('settings-language-hi')), findsOneWidget);
      expect(find.byKey(const Key('settings-language-en')), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings-language-hi')));
      await settle(tester);
      expect(container.read(localeProvider), const Locale('hi'));
      expect(find.text('सेटिंग्स'), findsOneWidget);
    });

    testWidgets(
      'Today header stays put; the Aarti tab keeps search pinned on scroll',
      (WidgetTester tester) async {
        await tester.pumpWidget(app(locale: const Locale('en')));
        await pumpDashboard(tester);

        final context = tester.element(find.byType(MandirDashboardScreen));
        final l10n = AppLocalizations.of(context)!;
        expect(find.byType(SliverAppBar), findsNothing);
        expect(find.text(l10n.appTagline), findsNothing);
        expect(find.text(l10n.sacredCollection), findsNothing);

        // Today: the greeting with the bell and gear beside the date line.
        final greeting = find.byKey(const Key('today-greeting'));
        expect(greeting, findsOneWidget);
        final greetingTop = tester.getTopLeft(greeting).dy;
        expect(
          tester.getCenter(find.byType(HomeNotificationsButton)).dy,
          lessThan(tester.getBottomLeft(greeting).dy),
        );
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -600),
        );
        await pumpDashboard(tester);
        expect(tester.getTopLeft(greeting).dy, greetingTop);

        // Aarti: title, search and the 3-column deity grid.
        await tester.tap(find.byKey(const Key('nav-tab-aarti')));
        await settle(tester);
        expect(find.text('Aarti collection'), findsOneWidget);
        expect(find.byType(SliverGrid), findsOneWidget);
        final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          3,
        );
        expect(find.text('Read · Listen'), findsNothing);

        await tester.drag(
          find.byKey(const Key('aarti-tab')),
          const Offset(0, -900),
        );
        await pumpDashboard(tester);
        expect(find.text(l10n.searchHint), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Scroll to top button appears on the Aarti tab and scrolls back up',
      (WidgetTester tester) async {
        await tester.pumpWidget(app(locale: const Locale('mr')));
        await pumpDashboard(tester);
        await tester.tap(find.byKey(const Key('nav-tab-aarti')));
        await settle(tester);

        expect(find.byType(FloatingActionButton), findsNothing);

        await tester.drag(
          find.byKey(const Key('aarti-tab')),
          const Offset(0, -600),
        );
        await pumpDashboard(tester);

        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);

        await tester.tap(find.byType(FloatingActionButton));
        await settle(tester);
        await pumpDashboard(tester);

        expect(find.byType(FloatingActionButton), findsNothing);
      },
    );

    testWidgets('glass tab labels stay fully visible on a narrow phone', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() async => tester.binding.setSurfaceSize(null));

      Future<void> pumpLabels(List<String> labels) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                bottomNavigationBar: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: GlassTabBar(
                    selected: 2,
                    onSelect: (_) {},
                    items: [
                      for (final label in labels)
                        GlassTabItem(
                          icon: Icons.circle_outlined,
                          activeIcon: Icons.circle,
                          label: label,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await settle(tester);
        final tabWidth = (360 - 32 - 12) / labels.length;
        for (final label in labels) {
          final text = find.text(label);
          final paragraph = tester.renderObject<RenderParagraph>(text);
          expect(paragraph.didExceedMaxLines, isFalse, reason: label);
          final painted = tester.getSize(
            find.ancestor(of: text, matching: find.byType(FittedBox)),
          );
          expect(painted.width, lessThanOrEqualTo(tabWidth), reason: label);
        }
        expect(tester.takeException(), isNull);
      }

      await pumpLabels(['Today', 'Aarti', 'Mandir', 'Panchang', 'Granth']);
      await pumpLabels(['आज', 'आरती', 'मंदिर', 'पंचांग', 'ग्रंथ']);
    });
  });
}
