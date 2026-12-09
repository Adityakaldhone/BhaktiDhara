import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/features/voice_agent/presentation/widgets/floating_bhakti_orb.dart';
import 'package:nitya_aarti/l10n/app_localizations.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/presentation/screens/dashboard_screen.dart';
import 'package:nitya_aarti/presentation/widgets/nav_tab_icon.dart';
import 'package:nitya_aarti/presentation/widgets/remote_notices.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  // The voice orb continuously animates while the dashboard is visible.
  Future<void> pumpDashboard(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump();
  }

  group('Dashboard Navbar & Language Dropdown Tests', () {
    testWidgets(
      'Dashboard navbar has 5 tabs (Home, Mandir, Horoscope, Bhandar, More)',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('mr')),
            ],
            child: const MaterialApp(
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
              locale: Locale('mr'),
              home: MandirDashboardScreen(),
            ),
          ),
        );

        await pumpDashboard(tester);

        // Check BottomNavigationBar items
        final navBar = tester.widget<BottomNavigationBar>(
          find.byType(BottomNavigationBar),
        );
        expect(navBar.items.length, 5);
        expect((navBar.items[0].icon as NavTabIcon).asset, NavTabIcon.home);
        expect((navBar.items[1].icon as NavTabIcon).asset, NavTabIcon.mandir);
        expect((navBar.items[1].icon as NavTabIcon).label, 'मंदिर');
        expect((navBar.items[2].icon as NavTabIcon).asset, NavTabIcon.horoscope);
        expect((navBar.items[2].icon as NavTabIcon).label, 'राशीभविष्य');
        expect((navBar.items[3].icon as NavTabIcon).asset, NavTabIcon.bhandar);
        expect((navBar.items[3].icon as NavTabIcon).label, 'भांडार');
        expect((navBar.items[4].icon as NavTabIcon).asset, NavTabIcon.more);
        expect(
          (navBar.items[0].activeIcon as NavTabIcon).labelSize,
          NavTabIcon.selectedLabelSize,
        );
        expect(
          (navBar.items[0].icon as NavTabIcon).labelSize,
          NavTabIcon.unselectedLabelSize,
        );

        // Verify "See All" button is gone
        expect(find.text('सर्व पहा'), findsNothing);
        expect(find.text('See All'), findsNothing);

        // Verify Language dropdown is present with down arrow
        expect(find.text('भाषा: मराठी'), findsOneWidget);
        expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsWidgets);

        // Bhakti AI orb is hidden for this release
        expect(find.byType(FloatingBhaktiOrb), findsNothing);
      },
    );

    testWidgets(
      'Tapping language dropdown displays radio button options and switches locale',
      (WidgetTester tester) async {
        final container = ProviderContainer(
          overrides: [localeProvider.overrideWith((ref) => const Locale('mr'))],
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: Consumer(
              builder: (context, ref, _) {
                final locale = ref.watch(localeProvider);
                return MaterialApp(
                  localizationsDelegates: const [
                    AppLocalizations.delegate,
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                  ],
                  supportedLocales: const [
                    Locale('en'),
                    Locale('hi'),
                    Locale('mr'),
                  ],
                  locale: locale,
                  home: const MandirDashboardScreen(),
                );
              },
            ),
          ),
        );

        await pumpDashboard(tester);

        // Initial state is Marathi
        expect(find.text('भाषा: मराठी'), findsOneWidget);

        // Tap the dropdown button
        await tester.tap(find.text('भाषा: मराठी'));
        await pumpDashboard(tester);

        // Popup menu options with radio buttons should appear
        expect(find.text('हिंदी'), findsOneWidget);
        expect(find.text('English'), findsOneWidget);
        expect(
          find.byIcon(Icons.radio_button_checked),
          findsOneWidget,
        ); // Marathi is checked
        expect(
          find.byIcon(Icons.radio_button_off),
          findsNWidgets(2),
        ); // Hindi and English are unchecked

        // Select Hindi
        await tester.tap(find.text('हिंदी'));
        await pumpDashboard(tester);

        // Dropdown should now reflect Hindi
        expect(find.text('भाषा: हिंदी'), findsOneWidget);
        expect(container.read(localeProvider), const Locale('hi'));
      },
    );

    testWidgets(
      'Home uses simple compact AppBar while search stays pinned on scroll',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('en')),
            ],
            child: const MaterialApp(
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
              locale: Locale('en'),
              home: MandirDashboardScreen(),
            ),
          ),
        );
        await pumpDashboard(tester);

        final context = tester.element(find.byType(MandirDashboardScreen));
        final l10n = AppLocalizations.of(context)!;
        // Simple compact AppBar shows Om + भक्तिधारा + notifications + language without SliverAppBar or Sacred Collection title.
        expect(find.byType(SliverAppBar), findsNothing);
        expect(find.text(l10n.appTagline), findsNothing);
        expect(find.text(l10n.appSubtitle), findsNothing);
        expect(find.text(l10n.sacredCollection), findsNothing);
        expect(find.text('भक्तिधारा'), findsOneWidget);
        expect(find.byType(HomeNotificationsButton), findsOneWidget);
        expect(find.text('Language: English'), findsOneWidget);
        expect(find.byType(SliverGrid), findsOneWidget);
        final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          3,
        );
        expect(find.text('Read · Listen'), findsNothing);

        final titleCenterY = tester.getCenter(find.text('भक्तिधारा')).dy;
        final titleTop = tester.getTopLeft(find.text('भक्तिधारा')).dy;
        expect(
          (tester.getCenter(find.byType(HomeNotificationsButton)).dy -
                  titleCenterY)
              .abs(),
          lessThan(8),
        );
        expect(
          (tester.getCenter(find.text('Language: English')).dy - titleCenterY)
              .abs(),
          lessThan(8),
        );

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
        await pumpDashboard(tester);

        // AppBar title + controls and pinned search stay fixed after scrolling.
        expect(tester.getTopLeft(find.text('भक्तिधारा')).dy, titleTop);
        expect(find.byType(HomeNotificationsButton), findsOneWidget);
        expect(find.text('Language: English'), findsOneWidget);
        expect(find.text(l10n.searchHint), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Scroll to top FloatingActionButton appears on scroll and scrolls back up',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              localeProvider.overrideWith((ref) => const Locale('mr')),
            ],
            child: const MaterialApp(
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
              locale: Locale('mr'),
              home: MandirDashboardScreen(),
            ),
          ),
        );
        await pumpDashboard(tester);

        // At first entry / top: FAB should not be present
        expect(find.byType(FloatingActionButton), findsNothing);

        // Scroll down
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await pumpDashboard(tester);

        // FAB with upward arrow should now appear
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);

        // Tap FAB
        await tester.tap(find.byType(FloatingActionButton));
        await tester.pumpAndSettle();

        // Scrolled back to top: FAB hides
        expect(find.byType(FloatingActionButton), findsNothing);
      },
    );

    testWidgets('tab labels stay fully visible on a narrow phone', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() async => tester.binding.setSurfaceSize(null));

      Future<void> pumpLabels(List<String> labels) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              bottomNavigationBar: BottomNavigationBar(
                type: BottomNavigationBarType.fixed,
                currentIndex: 2,
                showSelectedLabels: false,
                showUnselectedLabels: false,
                selectedFontSize: 0,
                unselectedFontSize: 0,
                selectedLabelStyle: const TextStyle(fontSize: 0, height: 1),
                unselectedLabelStyle: const TextStyle(fontSize: 0, height: 1),
                items: [
                  for (final label in labels)
                    BottomNavigationBarItem(
                      icon: NavTabIcon(NavTabIcon.home, label: label),
                      activeIcon: NavTabIcon(
                        NavTabIcon.home,
                        label: label,
                        active: true,
                      ),
                      label: '',
                    ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < labels.length; i++) {
          final label = labels[i];
          final visible = find.byWidgetPredicate(
            (widget) =>
                widget is Text &&
                widget.data == label &&
                (widget.style?.fontSize ?? 0) > 0,
          );
          final paragraph = tester.renderObject<RenderParagraph>(visible);
          expect(paragraph.text.toPlainText(), label);
          expect(paragraph.didExceedMaxLines, isFalse, reason: label);
          final painted = tester.getSize(
            find.ancestor(of: visible, matching: find.byType(FittedBox)),
          );
          expect(painted.width, lessThanOrEqualTo(72), reason: label);
          expect(
            paragraph.text.style?.fontSize,
            i == 2
                ? NavTabIcon.selectedLabelSize
                : NavTabIcon.unselectedLabelSize,
            reason: label,
          );
        }
      }

      await pumpLabels(['Home', 'Mandir', 'Horoscope', 'Bhandar', 'More']);
      await pumpLabels(['मुख्य', 'मंदिर', 'राशीभविष्य', 'भांडार', 'अधिक']);
      await pumpLabels(['मुख्य', 'मंदिर', 'राशिफल', 'भंडार', 'अधिक']);
    });
  });
}
