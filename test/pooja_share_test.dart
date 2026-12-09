import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/data/datasources/bhakti_deity_catalog.dart';
import 'package:nitya_aarti/domain/entities/bhakti_deity.dart';
import 'package:nitya_aarti/features/mandir/screens/real_garbhagriha_screen.dart';
import 'package:nitya_aarti/features/mandir/share/bhakti_dhara_share_link.dart';
import 'package:nitya_aarti/features/mandir/share/pooja_share_copy.dart';
import 'package:nitya_aarti/features/mandir/share/pooja_share_preview.dart';
import 'package:nitya_aarti/features/mandir/share/pooja_share_renderer.dart';
import 'package:nitya_aarti/features/mandir/share/pooja_status_card.dart';
import 'package:nitya_aarti/presentation/providers/locale_provider.dart';
import 'package:nitya_aarti/services/app_update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  BhaktiDeity deity(String key) => kBhaktiDeities.firstWhere((d) => d.key == key);

  group('deity names and captions', () {
    test('uses catalog names for the app language, including a long name', () {
      final ganesh = deity('Lord Ganesha');
      final swami = deity('Swaminarayan');
      final ghanta = deity('Mahudi Ghantakarna Mahavir');

      expect(PoojaShareCopy.resolve(ganesh, 'en').displayName, 'Shri Ganesh');
      expect(PoojaShareCopy.resolve(ganesh, 'hi').displayName, 'श्री गणेश');
      expect(PoojaShareCopy.resolve(ganesh, 'mr').displayName, 'श्री गणेश');
      expect(PoojaShareCopy.resolve(swami, 'en').displayName, 'Bhagwan Swaminarayan');
      expect(PoojaShareCopy.resolve(swami, 'hi').displayName, 'भगवान स्वामिनारायण');
      expect(PoojaShareCopy.resolve(swami, 'mr').displayName, 'भगवान स्वामिनारायण');
      expect(PoojaShareCopy.resolve(ghanta, 'hi').displayName, 'घंटाकर्ण महावीर');
      expect(PoojaShareCopy.resolve(deity('Lord Vitthal'), 'mr').displayName, 'श्री विठ्ठल');

      for (final lang in ['en', 'hi', 'mr']) {
        final name = PoojaShareCopy.resolve(swami, lang).displayName!;
        expect(name, isNot(swami.key));
        expect(name.contains('_'), isFalse);
      }
    });

    test('a later share uses the newly selected deity and app language', () {
      final link = BhaktiDharaShareLink.downloadUrl;
      final first = PoojaShareCopy('en').caption(
        PoojaShareCopy.resolve(deity('Lord Ganesha'), 'en').displayName!,
        link,
      );
      final second = PoojaShareCopy('hi').caption(
        PoojaShareCopy.resolve(deity('Swaminarayan'), 'hi').displayName!,
        link,
      );
      final third = PoojaShareCopy('mr').caption(
        PoojaShareCopy.resolve(deity('Mahudi Ghantakarna Mahavir'), 'mr').displayName!,
        link,
      );

      expect(first, contains('Shri Ganesh'));
      expect(first, isNot(contains('स्वामिनारायण')));
      expect(second, contains('आज के दर्शन: भगवान स्वामिनारायण'));
      expect(second, isNot(contains('Shri Ganesh')));
      expect(third, contains('आजचे दर्शन: घंटाकर्ण महावीर'));
      expect(second.split('\n').last, link);
      expect(third.split('\n').last, link);
    });

    test('caption templates keep the download link on the last line', () {
      const link = 'https://example.test/bhakti';
      expect(
        PoojaShareCopy('en').caption('Shri Ganesh', link),
        "🙏 My Nitya Pooja\n"
        "Today's darshan: Shri Ganesh\n"
        'Create your own mandir in BhaktiDhara.\n'
        '$link',
      );
      expect(
        PoojaShareCopy('hi').caption('श्री गणेश', link),
        '🙏 मेरी नित्य पूजा\n'
        'आज के दर्शन: श्री गणेश\n'
        'भक्तिधारा में अपना मंदिर सजाएँ।\n'
        '$link',
      );
      expect(
        PoojaShareCopy('mr').caption('श्री विठ्ठल', link),
        '🙏 माझी नित्य पूजा\n'
        'आजचे दर्शन: श्री विठ्ठल\n'
        'भक्तिधारामध्ये तुमचे देवघर सजवा.\n'
        '$link',
      );
    });

    test('missing translations fall back to the catalog and are flagged', () {
      const remote = BhaktiDeity(
        key: 'remote_deity_1',
        nameEn: 'Shri Example',
        nameHi: '',
        nameMr: '',
        imageAsset: 'assets/bhakti/ganesh.webp',
      );
      final hi = PoojaShareCopy.resolve(remote, 'hi');
      expect(hi.displayName, 'Shri Example');
      expect(hi.usedFallback, isTrue);
      expect(hi.missingLocales, containsAll(['hi', 'mr']));
      expect(hi.displayName, isNot('remote_deity_1'));

      final parsed = BhaktiDeity.fromJson({
        'key': 'example_baba',
        'nameEn': 'Shri Example',
        'imageAsset': 'assets/bhakti/ganesh.webp',
      });
      final parsedHi = PoojaShareCopy.resolve(parsed, 'hi');
      expect(parsedHi.displayName, 'Shri Example');
      expect(parsedHi.missingLocales, contains('hi'));
    });

    test('refuses an internal id instead of guessing a name', () {
      const raw = BhaktiDeity(
        key: 'remote_deity_1',
        nameEn: 'remote_deity_1',
        nameHi: 'remote_deity_1',
        nameMr: '',
        imageAsset: 'assets/bhakti/ganesh.webp',
      );
      expect(PoojaShareCopy.resolve(raw, 'en').displayName, isNull);
      expect(PoojaShareCopy.resolve(raw, 'hi').displayName, isNull);
      expect(PoojaShareCopy.resolve(raw, 'mr').displayName, isNull);
    });

    test('bundled catalog has an approved name in English, Hindi, and Marathi', () {
      final gaps = <String>[];
      for (final entry in kBhaktiDeities) {
        final missing = PoojaShareCopy.missingLocales(entry);
        if (missing.isNotEmpty) gaps.add('${entry.key}: ${missing.join(', ')}');
        for (final lang in ['en', 'hi', 'mr']) {
          final name = PoojaShareCopy.resolve(entry, lang).displayName;
          expect(name, isNotNull, reason: '${entry.key} $lang');
          expect(RegExp(r'^[a-z0-9_.]+$').hasMatch(name!), isFalse, reason: name);
        }
      }
      expect(gaps, isEmpty, reason: 'Missing deity share names:\n${gaps.join('\n')}');
    });

    test('share URL is the configured Play listing until a universal link is set', () {
      expect(BhaktiDharaShareLink.downloadUrl, AppUpdateService.playStoreWebUrl);
      expect(BhaktiDharaShareLink.downloadUrl, contains('com.kaldhone.bhaktidhara'));
      expect(BhaktiDharaShareLink.needsReleaseReview, isTrue);
    });
  });

  group('status card layout', () {
    Future<ui.Image> solidImage(int width, int height) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint()..color = const Color(0xFF7B1E1E),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(width, height);
      picture.dispose();
      return image;
    }

    testWidgets('fits a long Hindi name and Marathi conjuncts, with only the deity name', (tester) async {
      final shrine = await tester.runAsync(() => solidImage(40, 64));
      addTearDown(() => shrine!.dispose());
      tester.view.physicalSize = const Size(1200, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      Future<void> pumpCard({
        required String lang,
        required String name,
      }) async {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.noScaling),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: SizedBox(
                  width: PoojaStatusCard.logicalWidth,
                  height: PoojaStatusCard.logicalHeight,
                  child: PoojaStatusCard(
                    shrine: shrine!,
                    deityName: name,
                    lang: lang,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final shrineSize = tester.getSize(find.byKey(const Key('pooja-card-shrine')));
        final nameSize = tester.getSize(find.byKey(const Key('pooja-card-deity-name')));
        expect(shrineSize.height, greaterThan(nameSize.height * 2));
        expect(shrineSize.width, greaterThan(280));
        final nameParagraph = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byKey(const Key('pooja-card-deity-name')),
            matching: find.byType(Text),
          ),
        );
        expect(nameParagraph.didExceedMaxLines, isFalse, reason: name);
        expect(find.text(name), findsOneWidget);
        expect(find.text('मेरी नित्य पूजा'), findsNothing);
        expect(find.text('माझी नित्य पूजा'), findsNothing);
        expect(find.text('My Nitya Pooja'), findsNothing);
        expect(find.text('BhaktiDhara'), findsNothing);
        expect(find.text(BhaktiDharaShareLink.downloadUrl), findsNothing);
      }

      await pumpCard(lang: 'hi', name: 'भगवान स्वामिनारायण');
      await pumpCard(lang: 'mr', name: 'घंटाकर्ण महावीर');
      await pumpCard(lang: 'mr', name: 'श्री विठ्ठल');
      await pumpCard(lang: 'en', name: 'Bhagwan Swaminarayan');
    });

    testWidgets('export is a 1080 by 1920 image of the approved card', (tester) async {
      final shrine = await tester.runAsync(() => solidImage(30, 48));
      addTearDown(() => shrine!.dispose());
      tester.view.physicalSize = const Size(1200, 2200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey();

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.noScaling),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox(
                  width: PoojaStatusCard.logicalWidth,
                  height: PoojaStatusCard.logicalHeight,
                  child: PoojaStatusCard(
                    shrine: shrine!,
                    deityName: 'भगवान स्वामिनारायण',
                    lang: 'hi',
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final bytes = await tester.runAsync(() => PoojaShareRenderer.captureCard(key));
      final decoded = await tester.runAsync(() => decodeImageFromList(bytes!));
      expect(decoded!.width, 1080);
      expect(decoded.height, 1920);
      decoded.dispose();
    });
  });

  group('preview', () {
    late Uint8List png;

    setUp(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(const Rect.fromLTWH(0, 0, 8, 14), Paint()..color = const Color(0xFF7B1E1E));
      final picture = recorder.endRecording();
      final image = await picture.toImage(8, 14);
      picture.dispose();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      png = data!.buffer.asUint8List();
    });

    Widget host({
      required PoojaShareCopy copy,
      required String deityName,
      required String caption,
      PoojaImageShare? shareImage,
      TextScaler scaler = TextScaler.noScaling,
    }) {
      return MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: scaler),
          child: PoojaSharePreviewPage(
            copy: copy,
            deityName: deityName,
            caption: caption,
            shrinePng: png,
            readyPng: png,
            shareImage: shareImage,
          ),
        ),
      );
    }

    testWidgets('shares the frozen image with its caption and ignores a second tap', (tester) async {
      final calls = <({Uint8List bytes, String caption})>[];
      final gate = Completer<void>();
      const caption = '🙏 मेरी नित्य पूजा\nआज के दर्शन: भगवान स्वामिनारायण\nhttps://play.example/app';
      await tester.pumpWidget(
        host(
          copy: const PoojaShareCopy('hi'),
          deityName: 'भगवान स्वामिनारायण',
          caption: caption,
          shareImage: ({required bytes, required caption, origin}) async {
            calls.add((bytes: bytes, caption: caption));
            await gate.future;
          },
        ),
      );
      await tester.pump();

      expect(find.text(caption), findsOneWidget);
      expect(find.text('शेयर करें'), findsOneWidget);
      expect(find.text('कैप्शन और लिंक कॉपी करें'), findsOneWidget);

      await tester.tap(find.byKey(const Key('pooja-share-button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('pooja-share-button')));
      await tester.pump();
      expect(calls, hasLength(1));
      expect(calls.single.caption, caption);
      expect(calls.single.bytes, png);

      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
    });

    testWidgets('copies the caption and keeps the preview open', (tester) async {
      const caption = "🙏 My Nitya Pooja\nToday's darshan: Shri Ganesh\nhttps://play.example/app";
      await tester.pumpWidget(
        host(copy: const PoojaShareCopy('en'), deityName: 'Shri Ganesh', caption: caption),
      );
      await tester.pump();

      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments;
          if (args is Map && args['text'] is String) copied.add(args['text'] as String);
        }
        return null;
      });
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      await tester.tap(find.byKey(const Key('pooja-copy-caption-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(copied, [caption]);
      expect(find.text('Caption and link copied'), findsOneWidget);
      expect(find.byKey(const Key('pooja-share-image')), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('stays usable on a small phone with larger text', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        host(
          copy: const PoojaShareCopy('mr'),
          deityName: 'घंटाकर्ण महावीर',
          caption: '🙏 माझी नित्य पूजा\nआजचे दर्शन: घंटाकर्ण महावीर\nhttps://play.example/app',
          scaler: const TextScaler.linear(1.6),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('शेअर करा'), findsOneWidget);
      expect(find.text('कॅप्शन आणि लिंक कॉपी करा'), findsOneWidget);
      final shareSize = tester.getSize(find.byKey(const Key('pooja-share-button')));
      expect(shareSize.height, greaterThanOrEqualTo(24));
      final button = tester.getSize(find.byType(FilledButton));
      expect(button.height, greaterThanOrEqualTo(48));
    });
  });

  testWidgets('Mandir shows a labeled share action and keeps it in the app language', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    final container = ProviderContainer(
      overrides: [localeProvider.overrideWith((ref) => const Locale('en'))],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RealGarbhagrihaScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('share-my-pooja-button')), findsOneWidget);
    expect(find.text('Share my pooja'), findsOneWidget);

    container.read(localeProvider.notifier).state = const Locale('hi');
    await tester.pump();
    expect(find.text('मेरी पूजा शेयर करें'), findsOneWidget);

    container.read(localeProvider.notifier).state = const Locale('mr');
    await tester.pump();
    expect(find.text('माझी पूजा शेअर करा'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
