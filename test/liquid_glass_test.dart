import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/core/design/glass_tab_bar.dart';
import 'package:nitya_aarti/core/design/liquid_glass.dart';
import 'package:nitya_aarti/presentation/providers/display_prefs_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Widget host(Widget child, {ProviderContainer? container}) {
    final app = MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.orange,
        body: Center(child: child),
      ),
    );
    return container == null
        ? ProviderScope(child: app)
        : UncontrolledProviderScope(container: container, child: app);
  }

  testWidgets('simple display is on by default; turning it off shows glass', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      host(
        const LiquidGlass(width: 120, height: 52, child: Text('काच')),
        container: container,
      ),
    );
    await tester.pump();
    expect(container.read(plainGlassProvider), isTrue);
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.text('काच'), findsOneWidget);

    await container.read(plainGlassProvider.notifier).set(false);
    await tester.pump();
    expect(find.byType(BackdropFilter), findsWidgets);
    expect(
      (await SharedPreferences.getInstance()).getBool(kPlainGlassKey),
      isFalse,
    );
  });

  testWidgets('a saved choice of glass is kept over the default', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kPlainGlassKey: false});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(plainGlassProvider);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(container.read(plainGlassProvider), isFalse);
  });

  test('the tab bar glass is clear, like the Dock, with a graded lens', () {
    final dock = GlassStyle.of(GlassKind.dock, GlassTone.warm);
    final bar = GlassStyle.of(GlassKind.bar, GlassTone.warm);
    expect(dock.blur, lessThan(1));
    expect(dock.tintTop.a, lessThan(bar.tintTop.a));
    expect(dock.lensBand, greaterThan(bar.lensBand));
    // A smooth bend: enough rings that each step is under 2 px.
    expect(dock.lensDepth, isNotNull);
    expect(dock.lensDepth! / dock.lensRings, lessThan(2));
    expect(bar.lensDepth, isNull);
    // The round header buttons use the same clear glass, with a smaller lens.
    final button = GlassStyle.of(GlassKind.dockButton, GlassTone.warm);
    expect(button.blur, lessThan(1));
    expect(button.tintTop, dock.tintTop);
    expect(button.lensDepth!, lessThan(dock.lensDepth!));
  });

  testWidgets('pressing glass swells it with a spring, then it settles', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        LiquidGlass(
          width: 120,
          height: 52,
          onTap: () => taps++,
          child: const Text('दाबा'),
        ),
      ),
    );
    double scale() => tester
        .widget<Transform>(
          find
              .ancestor(of: find.text('दाबा'), matching: find.byType(Transform))
              .first,
        )
        .transform
        .getMaxScaleOnAxis();

    expect(scale(), 1);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('दाबा')),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 200));
    expect(scale(), greaterThan(1.05));

    await gesture.up();
    await settle(tester);
    expect(scale(), closeTo(1, .001));
    expect(taps, 1);
  });

  testWidgets('the tab bar picks the tab under a tap or the end of a drag', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) => host(
          SizedBox(
            width: 360,
            child: GlassTabBar(
              selected: selected,
              onSelect: (i) => setState(() => selected = i),
              items: [
                for (final l in ['आज', 'आरती', 'मंदिर', 'पंचांग', 'ग्रंथ'])
                  GlassTabItem(
                    key: Key('tab-$l'),
                    icon: Icons.circle_outlined,
                    activeIcon: Icons.circle,
                    label: l,
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('tab-पंचांग')));
    await settle(tester);
    expect(selected, 3);

    // Drag the droplet from पंचांग back to आरती and let go.
    await tester.dragFrom(
      tester.getCenter(find.byKey(const Key('tab-पंचांग'))),
      tester.getCenter(find.byKey(const Key('tab-आरती'))) -
          tester.getCenter(find.byKey(const Key('tab-पंचांग'))),
    );
    await settle(tester);
    expect(selected, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a tab that opens a screen does not stick: the next tap picks its own tab',
    (tester) async {
      var selected = 0;
      final picks = <int>[];
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => host(
            SizedBox(
              width: 360,
              child: GlassTabBar(
                selected: selected,
                onSelect: (i) {
                  picks.add(i);
                  // Like the Mandir tab: opens a screen, selection unchanged.
                  if (i != 2) setState(() => selected = i);
                },
                items: [
                  for (final l in ['आज', 'आरती', 'मंदिर', 'पंचांग', 'ग्रंथ'])
                    GlassTabItem(
                      key: Key('tab-$l'),
                      icon: Icons.circle_outlined,
                      activeIcon: Icons.circle,
                      label: l,
                    ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('tab-मंदिर')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('tab-आरती')));
      await settle(tester);

      expect(picks, [2, 1]);
      expect(selected, 1);
    },
  );

  test('text size steps are kept within range', () async {
    SharedPreferences.setMockInitialValues({kTextScaleKey: 3.0});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(textScaleProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(textScaleProvider), kTextScaleSteps.last);
  });
}
