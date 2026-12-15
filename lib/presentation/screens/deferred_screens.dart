import 'package:flutter/widgets.dart';

import '../../core/widgets/deferred_view.dart';
import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/granth.dart';
import '../../features/mandir/screens/real_garbhagriha_screen.dart'
    deferred as garbhagriha_lib;
import '../../features/voice_agent/presentation/widgets/bhakti_voice_modal.dart'
    deferred as voice_modal_lib;
import '../../features/voice_agent/presentation/widgets/floating_bhakti_orb.dart'
    deferred as voice_orb_lib;
import '../widgets/request_deity_section.dart';
import 'altar_screen.dart' deferred as altar_lib;
import 'bhajan_screen.dart' deferred as bhajan_lib;
import 'bhandar_screen.dart' deferred as bhandar_lib;
import 'calendar/calendar_screen.dart' deferred as calendar_lib;
import 'dashboard_screen.dart' deferred as dashboard_lib;
import 'deity_aarti_list_screen.dart' deferred as aarti_list_lib;
import 'grahan_screen.dart' deferred as grahan_lib;
import 'granth_catalog_screen.dart' deferred as granth_catalog_lib;
import 'granth_chapter_list_screen.dart' deferred as granth_chapter_lib;
import 'greetings_screen.dart' deferred as greetings_lib;
import 'horoscope_screen.dart' deferred as horoscope_lib;
import 'ishta_devta_screen.dart' deferred as ishta_lib;
import 'jaap_counter_screen.dart' deferred as jaap_counter_lib;
import 'kundali_screen.dart' deferred as kundali_lib;
import 'milan_screen.dart' deferred as milan_lib;
import 'more_screen.dart' deferred as more_lib;
import 'panchang_screen.dart' deferred as panchang_lib;
import 'puja_book_screen.dart' deferred as puja_lib;
import 'request_deity_aarti_screen.dart' deferred as request_deity_lib;
import 'wallpapers_screen.dart' deferred as wallpapers_lib;

/// Canonical deferred library loaders & builders so multiple call sites share
/// one `deferred as` prefix per screen.
abstract final class DeferredScreens {
  static Future<void> loadDashboard() => dashboard_lib.loadLibrary();
  static Widget buildDashboard() => dashboard_lib.MandirDashboardScreen();

  static Widget ishtaDevta() => DeferredWidget(
    loader: ishta_lib.loadLibrary,
    builder: () => ishta_lib.IshtaDevtaScreen(),
  );

  static Widget dashboard() => DeferredWidget(
    loader: dashboard_lib.loadLibrary,
    builder: () => dashboard_lib.MandirDashboardScreen(),
  );

  static Widget horoscope() => DeferredWidget(
    loader: horoscope_lib.loadLibrary,
    builder: () => horoscope_lib.HoroscopeScreen(),
  );

  static Widget bhandar() => DeferredWidget(
    loader: bhandar_lib.loadLibrary,
    builder: () => bhandar_lib.BhandarScreen(),
  );

  static Widget more() => DeferredWidget(
    loader: more_lib.loadLibrary,
    builder: () => more_lib.MoreScreen(),
  );

  static Widget pujaBook() => DeferredWidget(
    loader: puja_lib.loadLibrary,
    builder: () => puja_lib.PujaBookScreen(),
  );

  static Widget panchang() => DeferredWidget(
    loader: panchang_lib.loadLibrary,
    builder: () => panchang_lib.PanchangScreen(),
  );

  static Widget calendar() => DeferredWidget(
    loader: calendar_lib.loadLibrary,
    builder: () => calendar_lib.CalendarScreen(),
  );

  static Widget kundali() => DeferredWidget(
    loader: kundali_lib.loadLibrary,
    builder: () => kundali_lib.KundaliScreen(),
  );

  static Widget milan() => DeferredWidget(
    loader: milan_lib.loadLibrary,
    builder: () => milan_lib.MilanScreen(),
  );

  static Widget granthCatalog() => DeferredWidget(
    loader: granth_catalog_lib.loadLibrary,
    builder: () => granth_catalog_lib.GranthCatalogScreen(),
  );

  static Widget granthChapters(GranthBook book) => DeferredWidget(
    loader: granth_chapter_lib.loadLibrary,
    builder: () => granth_chapter_lib.GranthChapterListScreen(book: book),
  );

  static Widget grahan() => DeferredWidget(
    loader: grahan_lib.loadLibrary,
    builder: () => grahan_lib.GrahanScreen(),
  );

  static Widget bhajan() => DeferredWidget(
    loader: bhajan_lib.loadLibrary,
    builder: () => bhajan_lib.BhajanScreen(),
  );

  static Widget greetings() => DeferredWidget(
    loader: greetings_lib.loadLibrary,
    builder: () => greetings_lib.GreetingsScreen(),
  );

  static Widget garbhagriha() => DeferredWidget(
    loader: garbhagriha_lib.loadLibrary,
    builder: () => garbhagriha_lib.RealGarbhagrihaScreen(),
  );

  static Widget jaapCounter() => DeferredWidget(
    loader: jaap_counter_lib.loadLibrary,
    builder: () => jaap_counter_lib.JaapCounterScreen(),
  );

  static Widget altar(AartiItem aarti) => DeferredWidget(
    loader: altar_lib.loadLibrary,
    builder: () => altar_lib.AartiAltarScreen(aarti: aarti),
  );

  static Widget deityAartiList({required String deity, AartiItem? initialItem}) =>
      DeferredWidget(
        loader: aarti_list_lib.loadLibrary,
        builder: () => aarti_list_lib.DeityAartiListScreen(
          deity: deity,
          initialItem: initialItem,
        ),
      );

  static Widget wallpapers({String source = 'today'}) => DeferredWidget(
    loader: wallpapers_lib.loadLibrary,
    builder: () => wallpapers_lib.WallpaperCategoriesScreen(source: source),
  );

  static Widget requestDeityAarti({
    required String initialText,
    required DeityRequestKind initialKind,
    required String source,
  }) =>
      DeferredWidget(
        loader: request_deity_lib.loadLibrary,
        builder: () => request_deity_lib.RequestDeityAartiScreen(
          initialText: initialText,
          initialKind: initialKind,
          source: source,
        ),
      );

  static Future<void> loadVoiceModal() => voice_modal_lib.loadLibrary();
  static Future<void> showVoiceModal(BuildContext context, dynamic ref) async {
    await voice_modal_lib.loadLibrary();
    if (context.mounted) {
      await voice_modal_lib.BhaktiVoiceModal.show(context, ref);
    }
  }

  static Widget floatingVoiceOrb(VoidCallback onTap) => DeferredWidget(
    loader: voice_orb_lib.loadLibrary,
    placeholder: const SizedBox.shrink(),
    builder: () => voice_orb_lib.FloatingBhaktiOrb(onTap: onTap),
  );
}
