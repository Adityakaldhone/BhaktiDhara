import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nitya_aarti/features/mandir/physics/sanctum_fluid_field.dart';
import 'package:nitya_aarti/features/mandir/screens/real_garbhagriha_screen.dart';
import 'package:nitya_aarti/features/mandir/widgets/cymatic_mandala_painter.dart';
import 'package:nitya_aarti/features/mandir/widgets/mandir_murti.dart';
import 'package:nitya_aarti/features/mandir/widgets/mandir_painters.dart';
import 'package:nitya_aarti/features/mandir/widgets/sanctum_astronomy.dart';
import 'package:nitya_aarti/features/mandir/widgets/sanctum_lighting_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _frames(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'mandir_thali_coach_seen': true});
  });

  group('SanctumFluidField 2D Eulerian solver', () {
    test('advects directional impulses into flame lean and dissipates cleanly', () {
      final field = SanctumFluidField();
      field.injectImpulse(const Offset(0.41, 0.72), const Offset(1.2, -0.3), radius: 0.3);
      for (var i = 1; i <= 15; i++) {
        field.step(i / 60.0);
      }
      expect(field.diyaFlameLean, greaterThan(0.05));
      expect(field.sampleVelocity(0.41, 0.72).dx, greaterThan(0.0));
    });

    test('injectRadialPulse and spawnPranaBurst emit & decay without NaN', () {
      final field = SanctumFluidField();
      field.injectRadialPulse(const Offset(0.5, 0.5), 1.1, radius: 0.5);
      field.spawnPranaBurst(const Offset(0.5, 0.5), count: 12);
      for (var i = 1; i <= 90; i++) {
        field.step(i / 60.0);
      }
      final v = field.sampleVelocity(0.65, 0.5);
      expect(v.dx.isFinite && v.dy.isFinite, isTrue);
    });

    test('agarbatti smoke plume stays tightly cohesive instead of scattering widely', () {
      const anchor = Offset(0.215, 0.72);
      final field = SanctumFluidField();
      field.setSmokeAnchor(anchor);
      field.resetSmoke();
      field.injectImpulse(anchor, const Offset(1.4, -0.2), radius: 0.3);
      for (var i = 1; i <= 90; i++) {
        field.step(i / 60.0);
      }
      for (var i = 0; i < field.smokeNodeCount; i++) {
        final p = field.smokePoint(i);
        expect((p.dx - anchor.dx).abs(), lessThanOrEqualTo(0.04));
        expect(p.dy, lessThanOrEqualTo(anchor.dy + 0.001));
      }
      final top = field.smokePoint(field.smokeNodeCount - 1);
      expect(anchor.dy - top.dy, inInclusiveRange(0.08, 0.22));
    });
  });

  group('SanctumAstronomy & DhyanaBreath', () {
    test('computes real orbital day/night illumination and tithi range', () {
      final noon = SanctumAstronomy.compute(DateTime(2026, 12, 2, 12, 30));
      final night = SanctumAstronomy.compute(DateTime(2026, 12, 2, 23, 30));

      expect(noon.isDaylight, isTrue);
      expect(night.isDaylight, isFalse);
      expect(noon.moonIllumination, inInclusiveRange(0.0, 1.0));
      expect(noon.tithiIndex, inInclusiveRange(1, 30));
      expect(night.localizedSkyPhase('en'), contains('Moon'));
    });

    test('computeDhyanaBreath steps through all 4 pranayama phases', () {
      expect(computeDhyanaBreath(1.0).phase, DhyanaPhase.inhale);
      expect(computeDhyanaBreath(5.5).phase, DhyanaPhase.holdIn);
      expect(computeDhyanaBreath(5.5).expansion, 1.0);
      expect(computeDhyanaBreath(11.0).phase, DhyanaPhase.exhale);
      expect(computeDhyanaBreath(15.0).phase, DhyanaPhase.rest);
      expect(computeDhyanaBreath(15.0).expansion, 0.0);
    });
  });

  testWidgets('Garbhagriha mounts lighting, cymatics, sky oculus, and toggles Dhyana mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: RealGarbhagrihaScreen())),
    );
    await _frames(tester, 1400);

    expect(find.byType(SanctumLightingLayer), findsOneWidget);
    expect(find.byType(MandirMurti), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is DhoopSmokePainter,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is TrilokCosmosPainter,
      ),
      findsOneWidget,
    );

    final murtiBefore = tester.getCenter(find.byType(MandirMurti));
    final murtiRect = tester.getRect(find.byType(MandirMurti));
    final shadowRect = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is MurtiSeatShadowPainter,
      ),
    );
    final platformRect = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is AltarPainter,
      ),
    );
    final archRect = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is MandirAssetImage && w.asset == MandirAssets.prabhavaliArch,
      ),
    );
    expect(murtiRect.bottom, inInclusiveRange(shadowRect.top, shadowRect.bottom));
    expect(platformRect.top, lessThanOrEqualTo(archRect.bottom));

    // Interactive sanctum touch + swipe breeze keeps the installed Murti stationary.
    await tester.tapAt(const Offset(180, 260));
    await tester.drag(find.byType(RealGarbhagrihaScreen), const Offset(50, -30));
    await _frames(tester, 350);

    expect(tester.getCenter(find.byType(MandirMurti)), murtiBefore);

    // Enter Dhyana pranayama sanctuary mode.
    await tester.tap(find.byIcon(Icons.self_improvement_rounded));
    await _frames(tester, 450);
    expect(find.text('ध्यान समाप्त'), findsOneWidget);
    expect(find.text('श्वास लें · सोऽहम्'), findsOneWidget);

    // Exit Dhyana back to ritual controls.
    await tester.tap(find.text('ध्यान समाप्त'));
    await _frames(tester, 450);
    expect(find.text('ध्यान समाप्त'), findsNothing);
    expect(find.text('आरती थाली'), findsOneWidget);

    // Verify astronomical phase badge inside Sankalp sheet.
    await tester.tap(find.byTooltip('नित्य पूजा संकल्प'));
    await _frames(tester, 450);
    expect(find.textContaining('✨ '), findsOneWidget);

    expect(tester.takeException(), isNull);
  });
}
