import 'dart:async';
import 'dart:io' show Platform;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nitya_aarti/core/theme/app_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../core/theme/theme.dart';
import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/granth.dart';
import '../../features/voice_agent/domain/home_voice_commands.dart';
import '../providers/aarti_providers.dart';
import '../providers/bhakti_darshan_providers.dart';
import '../providers/deity_affinity_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/media_feed_providers.dart';
import '../providers/premium_provider.dart';
import '../providers/remote_config_provider.dart';
import '../providers/review_provider.dart';
import '../providers/subscription_provider.dart';
import '../widgets/app_banner_ad.dart';
import 'watch_screen.dart';
import '../widgets/akhand_jyot_bar.dart' show openGarbhagriha;
import '../../core/design/bhakti_tokens.dart';
import '../../core/design/glass_tab_bar.dart';
import '../../core/design/liquid_glass.dart';
import 'today/today_view.dart';
import 'today/hub_tabs.dart';
import 'today/settings_sheet.dart';
import '../widgets/bhakti/deity_cutout_image.dart';
import '../widgets/festive_offer_popup.dart';
import '../widgets/premium_blurred_gate.dart';
import '../widgets/remote_notices.dart';
import '../widgets/request_deity_section.dart';
import 'deferred_screens.dart';
import '../../services/ad_units.dart';
import '../../services/backend_service.dart';
import '../../services/app_permission_service.dart';
import '../providers/granth_providers.dart';

/// Order must match the [IndexedStack] children in the dashboard.
/// [mandir] never becomes the current tab: tapping it opens the Garbhagriha.
/// The five tabs of the redesign. [home] is आज (Today).
/// Five tabs show at a time: Watch takes Panchang's place while the
/// `watch_tab` flag is on (Panchang stays reachable from its card on Today).
enum _DashTab { home, aarti, mandir, panchang, watch, granth }

/// Screen 1 — BhaktiDhara Dashboard (pixel-perfect match to UI mockup)
/// Space below a tab's last row so it can scroll clear of the floating tab
/// bar: the bar, the gap under it, and some air above it.
const double _tabBarClearance = GlassTabBar.height + 16 + 24;

class MandirDashboardScreen extends ConsumerStatefulWidget {
  const MandirDashboardScreen({
    super.key,
    this.deferStartupPermissions = false,
  });

  final bool deferStartupPermissions;

  @override
  ConsumerState<MandirDashboardScreen> createState() =>
      _MandirDashboardScreenState();
}

class _MandirDashboardScreenState extends ConsumerState<MandirDashboardScreen> {
  static final _cardTitleStyle = AppFonts.notoSansDevanagari(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    color: MandirTheme.cardTitle,
    height: 1.12,
  );
  static final _cardSubtitleStyle = AppFonts.notoSans(
    fontSize: 10.5,
    fontWeight: FontWeight.w500,
    color: MandirTheme.cardSubtitle,
    height: 1.12,
  );
  // Temporarily unused while the Read · Listen button is commented out in the 3-column grid.
  // static final _cardButtonStyle = AppFonts.notoSans(
  //   color: MandirTheme.cardButtonText,
  //   fontSize: 11.5,
  //   fontWeight: FontWeight.w600,
  // );
  static final _chipSelectedStyle = AppFonts.mukta(
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    color: Colors.white,
  );
  static final _chipUnselectedStyle = AppFonts.mukta(
    fontSize: 14.5,
    fontWeight: FontWeight.w600,
    color: MandirTheme.textDark,
  );

  late final HomeVoiceBinding _voiceBinding;
  late final _voiceEntry = _activeVoiceHandler;
  MaterialPageRoute<void>? _voiceResultRoute;

  _DashTab _tab = _DashTab.home;
  final Set<_DashTab> _visitedTabs = {_DashTab.home};

  // Search and voice recognition controllers
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// Scrolls the Aarti tab (search and the deity grid).
  final ScrollController _homeScrollController = ScrollController();

  /// Scrolls the Today tab.
  final ScrollController _todayScrollController = ScrollController();
  final stt.SpeechToText _speechToText = stt.SpeechToText();
  bool _speechEnabled = false;
  bool _isListening = false;
  bool _isSearchFocused = false;
  bool _showScrollToTop = false;
  DateTime? _lastBackPressTime;

  /// Held back briefly so it doesn't stack on the startup permission prompts.
  bool _festivePopupReady = false;
  Timer? _festivePopupTimer;
  late final AppLifecycleListener _lifecycleListener;
  Timer? _searchDebounce;
  Timer? _searchLogDebounce;
  String _lastLoggedSearchQuery = '';
  Timer? _deityWarmupTimer;
  bool _deityImagesWarmed = false;

  @override
  void initState() {
    super.initState();
    _voiceBinding = ref.read(homeVoiceBindingProvider)
      ..homeHandler = _homeVoice
      ..activeHandler = _voiceEntry;
    _lifecycleListener = AppLifecycleListener(
      onResume: () => ref.read(deityAffinityProvider.notifier).refreshTop(),
    );
    _homeScrollController.addListener(_onHomeScroll);
    _searchFocusNode.addListener(_onSearchFocusChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Speech is initialized on the first mic tap: initializing here shows the
      // microphone prompt at launch, and Android then drops the notification prompt.
      if (!widget.deferStartupPermissions &&
          (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST'))) {
        AppPermissionService.checkAndRequestStartupPermissions(ref);
      }
      // Record the session now so first-launch paywall gating is accurate
      // before the festive popup timer fires.
      ref.read(reviewServiceProvider);
    });
    if (kIsWeb || !Platform.environment.containsKey('FLUTTER_TEST')) {
      _festivePopupTimer = Timer(const Duration(seconds: 4), () {
        _festivePopupReady = true;
        _maybeShowFestivePopup();
      });
    }
    ref.listenManual(remoteConfigProvider, (_, _) => _maybeShowFestivePopup());
  }

  void _maybeShowFestivePopup() {
    if (!mounted || !_festivePopupReady || _tab != _DashTab.home) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
    FestiveOfferPopup.maybeShow(
      context,
      ref,
      ref.read(localeProvider).languageCode,
    );
  }

  /// Pre-warms only the first few visible portraits at thumbnail size so
  /// initial scroll is smooth without flooding low-RAM devices with ~80 bitmaps.
  void _scheduleDeityImageWarmup(List<AartiItem> catalog) {
    if (_deityImagesWarmed || catalog.isEmpty) return;
    _deityImagesWarmed = true;
    final deities = ref.read(allBhaktiDeitiesProvider);
    final portraits = <({String asset, String url})>[];
    final seen = <({String asset, String url})>{};
    for (final item in catalog) {
      final portrait = resolveDeityPortrait(item.deity, deities: deities);
      if (seen.add(portrait)) {
        portraits.add(portrait);
        if (portraits.length >= 6) break;
      }
    }
    _deityWarmupTimer = Timer(const Duration(milliseconds: 2800), () async {
      for (final portrait in portraits) {
        if (!mounted) return;
        if (portrait.url.isNotEmpty) {
          await precacheImage(
            ResizeImage.resizeIfNeeded(
              null,
              240,
              CachedNetworkImageProvider(portrait.url),
            ),
            context,
            onError: (_, _) {},
          );
        } else {
          await precacheImage(
            ResizeImage.resizeIfNeeded(null, 240, AssetImage(portrait.asset)),
            context,
            onError: (_, _) {},
          );
        }
        if (!mounted) return;
        // Yield briefly between decodes so UI frames stay responsive on older devices.
        await Future<void>.delayed(const Duration(milliseconds: 32));
        if (!mounted) return;
      }
    });
  }

  void _onSearchFocusChanged() {
    final focused = _searchFocusNode.hasFocus;
    if (focused != _isSearchFocused) {
      setState(() => _isSearchFocused = focused);
    }
    if (focused && _homeScrollController.hasClients) {
      // Jump the scroll view back to the top after pre-search banners collapse
      // so the search bar sits at the top and results show above the keyboard.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _homeScrollController.hasClients &&
            _homeScrollController.offset > 0) {
          _homeScrollController.jumpTo(0);
        }
      });
    }
  }

  void _onHomeScroll() {
    final show =
        _homeScrollController.hasClients && _homeScrollController.offset > 320;
    if (show != _showScrollToTop) {
      setState(() => _showScrollToTop = show);
    }
  }

  void _scrollToTop() {
    if (_homeScrollController.hasClients) {
      _homeScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    if (_voiceBinding.activeHandler == _voiceEntry) {
      _voiceBinding.activeHandler = null;
      _voiceBinding.homeHandler = null;
    }
    _lifecycleListener.dispose();
    _searchDebounce?.cancel();
    _searchLogDebounce?.cancel();
    _deityWarmupTimer?.cancel();
    _festivePopupTimer?.cancel();
    _homeScrollController.removeListener(_onHomeScroll);
    _searchFocusNode.removeListener(_onSearchFocusChanged);
    _searchFocusNode.dispose();
    _searchController.dispose();
    _homeScrollController.dispose();
    _todayScrollController.dispose();
    _speechToText.stop();
    super.dispose();
  }

  HomeVoiceHandler? _activeVoiceHandler() {
    final detail = _voiceResultRoute;
    if (detail?.isCurrent == true) {
      return (text, lang, {prediction}) {
        if (!RegExp(
          r'^(?:go back|back to home|वापस जाओ|मागे जा|wapas jao)[.!।]?$',
          caseSensitive: false,
        ).hasMatch(text.trim()))
          return null;
        return voiceReply(
          lang == 'en'
              ? 'Going back.'
              : lang == 'hi'
              ? 'वापस जा रही हूँ।'
              : 'मागे जात आहे.',
          apply: () {
            if (mounted && detail!.isCurrent) Navigator.of(context).pop();
          },
        );
      };
    }
    if ((_tab != _DashTab.home && _tab != _DashTab.aarti) ||
        ModalRoute.of(context)?.isCurrent != true) {
      return null;
    }
    return _homeVoice;
  }

  HomeVoiceReply? _homeVoice(
    String text,
    String lang, {
    HomeCommand? prediction,
  }) {
    if (!mounted) return null;
    final cmd = prediction ?? HomeCommand.parse(text);
    String say(String en, String hi, String mr) => lang == 'en'
        ? en
        : lang == 'hi'
        ? hi
        : mr;
    HomeVoiceReply reply(String message, VoidCallback apply) => voiceReply(
      message,
      apply: () {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        // Search, filters and results live on the Aarti tab.
        if (_tab != _DashTab.aarti) _selectTab(_DashTab.aarti);
        apply();
      },
    );
    switch (cmd) {
      case null:
        return null;
      case CancelHomeCommand():
        return voiceReply(say('Okay.', 'ठीक है।', 'ठीक आहे.'));
      case HomeExplanation(:final text):
        return voiceReply(text);
      case ReadHomeRegion():
        final name =
            ref.read(selectedRegionProvider)?.label(lang) ??
            say('All', 'सभी', 'सर्व');
        return (
          text: say(
            'Selected region: $name.',
            'चुना हुआ क्षेत्र: $name।',
            'निवडलेला प्रदेश: $name.',
          ),
          apply: null,
          pendingAction: null,
        );
      case ReadHomeSearch():
        final text = _searchController.text.trim();
        return (
          text: text.isEmpty
              ? say(
                  'The search box is empty.',
                  'खोज खाली है।',
                  'शोधपेटी रिकामी आहे.',
                )
              : text,
          apply: null,
          pendingAction: null,
        );
      case SearchHome(:final query):
        return reply(
          query.isEmpty
              ? say(
                  'Clearing search.',
                  'खोज साफ कर रही हूँ।',
                  'शोध साफ करत आहे.',
                )
              : say(
                  'Searching for $query.',
                  '$query खोज रही हूँ।',
                  '$query शोधत आहे.',
                ),
          () {
            _searchDebounce?.cancel();
            _searchLogDebounce?.cancel();
            _searchController.value = TextEditingValue(
              text: query,
              selection: TextSelection.collapsed(offset: query.length),
            );
            ref.read(searchQueryProvider.notifier).state = query;
            if (query.trim().isEmpty) {
              _lastLoggedSearchQuery = '';
            } else {
              _logHomeSearch(query, lang, source: 'voice', minLength: 1);
            }
            _scrollToTop();
          },
        );
      case FilterHome(:final region):
        final name = region?.label(lang) ?? say('All', 'सभी', 'सर्व');
        return reply(
          say('Selecting $name.', '$name चुन रही हूँ।', '$name निवडत आहे.'),
          () {
            ref.read(selectedRegionProvider.notifier).state = region;
            _scrollToTop();
          },
        );
      case OpenHomeResult(:final position, :final section):
        final books = section == 'aartis'
            ? <GranthBook>[]
            : _matchingBooks(lang);
        final items = section == 'books'
            ? <AartiItem>[]
            : ref.read(filteredCatalogProvider).asData?.value ?? <AartiItem>[];
        final count = books.length + items.length;
        if (position < 1 || position > count) {
          final catalog = ref.read(filteredCatalogProvider);
          if (section != 'books' && catalog.isLoading) {
            return (
              text: say(
                'The collection is loading.',
                'संग्रह लोड हो रहा है।',
                'संग्रह लोड होत आहे.',
              ),
              apply: null,
              pendingAction: null,
            );
          }
          if (section != 'books' && catalog.hasError) {
            return (
              text: say(
                'The collection could not be loaded.',
                'संग्रह लोड नहीं हो पाया।',
                'संग्रह लोड झाला नाही.',
              ),
              apply: null,
              pendingAction: null,
            );
          }
          if (section != 'aartis' &&
              ref.read(searchQueryProvider).isNotEmpty &&
              ref.read(granthBooksProvider).isLoading) {
            return (
              text: say(
                'The book results are loading.',
                'ग्रंथ लोड हो रहे हैं।',
                'ग्रंथ लोड होत आहेत.',
              ),
              apply: null,
              pendingAction: null,
            );
          }
          return (
            text: say(
              'There are $count results in that list.',
              'उस सूची में $count परिणाम हैं।',
              'त्या यादीत $count निकाल आहेत.',
            ),
            apply: null,
            pendingAction: null,
          );
        }
        // Capture the item before speaking so a catalog refresh cannot change the selection.
        if (position <= books.length) {
          final book = books[position - 1];
          return reply(book.titleFor(lang), () => _openBook(book));
        }
        final item = items[position - books.length - 1];
        return reply(item.localizedTitle(lang), () => _openAarti(item));
    }
  }

  List<GranthBook> _matchingBooks(String lang) {
    final query = ref.read(searchQueryProvider).trim().toLowerCase();
    if (query.isEmpty) return [];
    return ref
            .read(granthBooksProvider)
            .asData
            ?.value
            .where(
              (book) =>
                  book.titleFor(lang).toLowerCase().contains(query) ||
                  book.subtitleFor(lang).toLowerCase().contains(query) ||
                  book.slug.toLowerCase().contains(query),
            )
            .toList() ??
        [];
  }

  void _openBook(GranthBook book) {
    _flushActiveSearchLog(ref.read(localeProvider).languageCode);
    final route = MaterialPageRoute<void>(
      builder: (_) => DeferredScreens.granthChapters(book),
    );
    _voiceResultRoute = route;
    Navigator.of(context).push(route);
  }

  void _openAarti(AartiItem item) {
    _flushActiveSearchLog(ref.read(localeProvider).languageCode);
    ref.read(recentDeitiesProvider.notifier).recordDeityOpened(item.deity);
    final route = MaterialPageRoute<void>(
      builder: (_) =>
          DeferredScreens.deityAartiList(deity: item.deity, initialItem: item),
    );
    _voiceResultRoute = route;
    Navigator.of(context).push(route);
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(filteredCatalogProvider);
    _scheduleDeityImageWarmup(catalogAsync.valueOrNull ?? const []);
    final l10n = AppLocalizations.of(context)!;
    final localeCode = ref.watch(localeProvider).languageCode;

    // Five tabs. Remote flags hide rows inside a tab; the one exception is
    // Watch, which replaces Panchang once the admin switches it on.
    final watchOn = ref.watch(watchTabEnabledProvider);
    final tabs = [
      _DashTab.home,
      _DashTab.aarti,
      _DashTab.mandir,
      watchOn ? _DashTab.watch : _DashTab.panchang,
      _DashTab.granth,
    ];
    final currentTab = tabs.contains(_tab) ? _tab : _DashTab.home;
    final navIndex = tabs.indexOf(currentTab);

    final tabStack = IndexedStack(
      index: currentTab.index,
      children: [
        for (final (tab, child) in [
          (_DashTab.home, _buildTodayTab(l10n, localeCode)),
          (
            _DashTab.aarti,
            _visitedTabs.contains(_DashTab.aarti)
                ? _buildAartiTab(catalogAsync, l10n, localeCode)
                : const SizedBox.shrink(),
          ),
          (_DashTab.mandir, const SizedBox.shrink()),
          (
            _DashTab.panchang,
            _visitedTabs.contains(_DashTab.panchang)
                ? const PanchangHubTab()
                : const SizedBox.shrink(),
          ),
          (
            _DashTab.watch,
            _visitedTabs.contains(_DashTab.watch)
                ? WatchScreen(
                    active: currentTab == _DashTab.watch,
                    bottomInset:
                        MediaQuery.paddingOf(context).bottom + _tabBarClearance,
                  )
                : const SizedBox.shrink(),
          ),
          (
            _DashTab.granth,
            _visitedTabs.contains(_DashTab.granth)
                ? const GranthHubTab()
                : const SizedBox.shrink(),
          ),
        ])
          // IndexedStack keeps hidden tabs' animations ticking; mute them.
          TickerMode(enabled: tab == currentTab, child: child),
      ],
    );

    // The one banner ad sits inside Today, below its cards.
    final tabBody = tabStack;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        // 1. If not on Home tab, switch to Home tab first
        if (_tab != _DashTab.home) {
          setState(() {
            _tab = _DashTab.home;
            _showScrollToTop =
                _homeScrollController.hasClients &&
                _homeScrollController.offset > 320;
          });
          return;
        }

        // 2. If search has text or focus, clear/exit search first
        if (_searchController.text.trim().isNotEmpty ||
            _searchFocusNode.hasFocus) {
          _searchDebounce?.cancel();
          _searchLogDebounce?.cancel();
          _lastLoggedSearchQuery = '';
          _searchFocusNode.unfocus();
          setState(() {
            _searchController.clear();
          });
          ref.read(searchQueryProvider.notifier).state = '';
          return;
        }

        // 3. Double back press to exit within 2 seconds
        final now = DateTime.now();
        if (_lastBackPressTime == null ||
            now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          final msg = localeCode == 'mr'
              ? 'बाहेर पडण्यासाठी पुन्हा एकदा मागे दाबा'
              : (localeCode == 'hi'
                    ? 'बाहर निकलने के लिए फिर से बैक दबाएं'
                    : 'Press back again to exit');

          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                msg,
                textAlign: TextAlign.center,
                style: AppFonts.mukta(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              backgroundColor: const Color(0xFF3E2723),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              margin: const EdgeInsets.fromLTRB(40, 0, 40, 24),
            ),
          );
          return;
        }

        SystemNavigator.pop();
      },
      child: Scaffold(
        backgroundColor: BhaktiColors.ground,
        // Content scrolls under the floating glass tab bar.
        extendBody: true,
        body: ref.watch(appNoticesVisibleProvider)
            ? Column(
                children: [
                  const SafeArea(bottom: false, child: AppNoticeBanners()),
                  Expanded(
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: true,
                      child: tabBody,
                    ),
                  ),
                ],
              )
            : tabBody,

        // ── Floating Bhakti AI Orb & Scroll-to-Top ───────────────────────────
        floatingActionButton:
            (kEnableBhaktiAi ||
                (currentTab == _DashTab.aarti && _showScrollToTop))
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (currentTab == _DashTab.aarti && _showScrollToTop) ...[
                    FloatingActionButton(
                      onPressed: _scrollToTop,
                      mini: true,
                      backgroundColor: MandirTheme.primarySaffron,
                      foregroundColor: Colors.white,
                      elevation: 4,
                      shape: const CircleBorder(),
                      tooltip: localeCode == 'mr'
                          ? 'वर जा'
                          : (localeCode == 'hi' ? 'ऊपर जाएं' : 'Scroll to top'),
                      child: const Icon(Icons.arrow_upward_rounded, size: 22),
                    ),
                    if (kEnableBhaktiAi) const SizedBox(height: 12),
                  ],
                  if (kEnableBhaktiAi)
                    DeferredScreens.floatingVoiceOrb(
                      () => DeferredScreens.showVoiceModal(context, ref),
                    ),
                ],
              )
            : null,

        // ── Floating Liquid Glass tab bar ─────────────────────────────────
        bottomNavigationBar: Stack(
          clipBehavior: Clip.none,
          children: [
            // Soft scroll edge: content fades as it goes under the clear
            // bar, so text behind never fights the tab labels.
            Positioned(
              left: 0,
              right: 0,
              top: -44,
              bottom: 0,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        BhaktiColors.ground.withValues(alpha: 0),
                        BhaktiColors.ground.withValues(alpha: .6),
                        BhaktiColors.ground.withValues(alpha: .6),
                      ],
                      stops: const [0, .42, 1],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: GlassTabBar(
                  selected: navIndex,
                  onSelect: (index) => _selectTab(tabs[index]),
                  items: [
                    for (final tab in tabs) _tabItem(tab, l10n, localeCode),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  TABS: selection and the glass tab bar items
  // ═══════════════════════════════════════════════════════════════════════════
  void _selectTab(_DashTab tapped) {
    if (tapped == _DashTab.mandir) {
      // The Mandir is a full-screen experience; the tab opens it.
      openGarbhagriha(context, ref, source: 'nav_tab');
      return;
    }
    // Re-tapping a tab scrolls it back to the top.
    if (tapped == _tab) {
      final controller = switch (tapped) {
        _DashTab.home => _todayScrollController,
        _DashTab.aarti => _homeScrollController,
        _ => null,
      };
      if (controller != null && controller.hasClients) {
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
        );
      }
    }
    setState(() {
      _tab = tapped;
      _visitedTabs.add(tapped);
      _showScrollToTop =
          tapped == _DashTab.aarti &&
          _homeScrollController.hasClients &&
          _homeScrollController.offset > 320;
    });
    if (tapped == _DashTab.home) _maybeShowFestivePopup();
  }

  GlassTabItem _tabItem(_DashTab tab, AppLocalizations l10n, String lang) {
    String t(String mr, String hi, String en) =>
        lang == 'en' ? en : (lang == 'hi' ? hi : mr);
    return switch (tab) {
      _DashTab.home => GlassTabItem(
        key: const Key('nav-tab-home'),
        icon: Icons.wb_sunny_outlined,
        activeIcon: Icons.wb_sunny_rounded,
        label: t('आज', 'आज', 'Today'),
      ),
      _DashTab.aarti => GlassTabItem(
        key: const Key('nav-tab-aarti'),
        icon: Icons.menu_book_outlined,
        activeIcon: Icons.menu_book_rounded,
        label: t('आरती', 'आरती', 'Aarti'),
      ),
      _DashTab.mandir => GlassTabItem(
        key: const Key('nav-tab-mandir'),
        icon: Icons.temple_hindu_outlined,
        activeIcon: Icons.temple_hindu_rounded,
        label: l10n.navMandir,
      ),
      _DashTab.panchang => GlassTabItem(
        key: const Key('nav-tab-panchang'),
        icon: Icons.calendar_month_outlined,
        activeIcon: Icons.calendar_month_rounded,
        label: t('पंचांग', 'पंचांग', 'Panchang'),
      ),
      _DashTab.watch => GlassTabItem(
        key: const Key('nav-tab-watch'),
        icon: Icons.smart_display_outlined,
        activeIcon: Icons.smart_display_rounded,
        label: t('पहा', 'देखें', 'Watch'),
      ),
      _DashTab.granth => GlassTabItem(
        key: const Key('nav-tab-granth'),
        icon: Icons.auto_stories_outlined,
        activeIcon: Icons.auto_stories_rounded,
        label: t('ग्रंथ', 'ग्रंथ', 'Granth'),
      ),
    };
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  TODAY TAB (redesign B1): sadhana, greeting, aarti, day, festivals
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildTodayTab(AppLocalizations l10n, String localeCode) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: BhaktiColors.ground,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TodayHeader(
              actions: [
                const HomeNotificationsButton(glass: true),
                const SizedBox(width: 10),
                LiquidGlass(
                  key: const Key('today-settings'),
                  kind: GlassKind.dockButton,
                  width: 52,
                  height: 52,
                  semanticsLabel: localeCode == 'en'
                      ? 'Settings'
                      : (localeCode == 'hi' ? 'सेटिंग्स' : 'सेटिंग्ज'),
                  onTap: () => showBhaktiSettingsSheet(context),
                  child: const Icon(
                    Icons.settings_outlined,
                    size: 25,
                    color: Color(0xFF3E2723),
                  ),
                ),
              ],
            ),
            Expanded(
              child: CustomScrollView(
                controller: _todayScrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: TodayContent(
                      onShowAllDeities: () => _selectTab(_DashTab.aarti),
                    ),
                  ),
                  // ── The one ad on Today, below its cards ──────────────────
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
                      child: AppBannerAd(
                        key: ValueKey(_DashTab.home),
                        adUnitId: AdUnits.homeBanner,
                        adaptive: true,
                        safeArea: false,
                        initialDelay: Duration(milliseconds: 1600),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(height: bottom + _tabBarClearance),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  AARTI TAB: title, pinned search, request card, state chips, deity grid
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildAartiTab(
    AsyncValue<List<AartiItem>> catalogAsync,
    AppLocalizations l10n,
    String localeCode,
  ) {
    final currentSearchQuery = ref.watch(searchQueryProvider);
    final isSearchActive =
        _isSearchFocused ||
        currentSearchQuery.trim().isNotEmpty ||
        _searchController.text.trim().isNotEmpty;

    final bottom = MediaQuery.paddingOf(context).bottom;

    return ColoredBox(
      color: BhaktiColors.ground,
      child: SafeArea(
        bottom: false,
        child: CustomScrollView(
          key: const Key('aarti-tab'),
          controller: _homeScrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            if (!isSearchActive)
              SliverToBoxAdapter(
                child: TabTitle(
                  title: localeCode == 'en'
                      ? 'Aarti collection'
                      : (localeCode == 'hi' ? 'आरती संग्रह' : 'आरती संग्रह'),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 4)),

            // ── Search Bar ───────────────────────────────────────────
            SliverPersistentHeader(
              pinned: true,
              delegate: _PinnedSearchBarDelegate(
                hasQuery: _searchController.text.isNotEmpty,
                hasFocus: _isSearchFocused,
                isListening: _isListening,
                localeCode: localeCode,
                child: _buildSearchBar(l10n, localeCode),
              ),
            ),

            // ── 24-Hour Deity / Aarti Request Quick Banner ───────────
            if (!isSearchActive)
              SliverToBoxAdapter(child: _buildDeityRequestBanner(localeCode)),

            // ── Multi-Category Search: Matching Scriptures ───────────
            if (currentSearchQuery.trim().isNotEmpty)
              ..._buildMatchingGranthsSlivers(context, ref, localeCode),

            // ── State Filter Chips ───────────────────────────────────
            SliverToBoxAdapter(child: _buildRegionChips(localeCode)),

            // ── Catalog List ─────────────────────────────────────────
            ...catalogAsync.when(
              loading: () => [
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: MandirTheme.primarySaffron,
                    ),
                  ),
                ),
              ],
              error: (err, stack) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      l10n.loadingError,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                ),
              ],
              data: (catalog) => [
                if (catalog.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEmptyCatalog(l10n, localeCode),
                  )
                else ...[
                  Builder(
                    builder: (context) {
                      final deities = ref.watch(allBhaktiDeitiesProvider);
                      final portraitCache =
                          <String, ({String asset, String url})>{};
                      return SliverPadding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 0.72,
                              ),
                          itemCount: catalog.length,
                          itemBuilder: (context, index) {
                            final item = catalog[index];
                            final portrait = portraitCache.putIfAbsent(
                              item.deity,
                              () => resolveDeityPortrait(
                                item.deity,
                                deities: deities,
                              ),
                            );
                            return _buildAartiCard(
                              item,
                              l10n,
                              localeCode,
                              portrait: portrait,
                            );
                          },
                        ),
                      );
                    },
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      child: DeityAartiRequestSection(
                        key: const Key('home-request-deity-section'),
                        lang: localeCode,
                        source: 'home_bottom_section',
                        inputKey: const Key('home-request-name-input'),
                        submitKey: const Key('home-request-submit'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SliverToBoxAdapter(
              child: SizedBox(height: bottom + _tabBarClearance),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegionChips(String localeCode) {
    final selected = ref.watch(selectedRegionProvider);
    final allLabel = switch (localeCode) {
      'hi' => 'सभी',
      'mr' => 'सर्व',
      _ => 'All',
    };
    final options = <(AartiRegion?, String)>[
      (null, allLabel),
      for (final region in AartiRegion.values)
        (region, region.label(localeCode)),
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (region, label) = options[index];
          final isSelected = region == selected;
          return GestureDetector(
            onTap: () {
              if (isSelected) return;
              HapticFeedback.selectionClick();
              ref.read(selectedRegionProvider.notifier).state = region;
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: ShapeDecoration(
                color: isSelected
                    ? MandirTheme.primarySaffron
                    : MandirTheme.surfaceWhite,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: isSelected
                        ? MandirTheme.primarySaffron
                        : const Color(0xFFE2B04F).withValues(alpha: 0.5),
                    width: 1.1,
                  ),
                ),
              ),
              child: Text(
                label,
                style: isSelected ? _chipSelectedStyle : _chipUnselectedStyle,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDeityRequestBanner(String localeCode) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Material(
        key: const Key('home-request-section-card'),
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            final query = ref.read(searchQueryProvider).trim();
            _openRequestDeityAartiScreen(
              context,
              initialText: query,
              source: 'home_top_section',
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFF4DC), Color(0xFFFFE5BA)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: MandirTheme.primarySaffron.withValues(alpha: 0.55),
                width: 1.3,
              ),
              boxShadow: [
                BoxShadow(
                  color: MandirTheme.primarySaffron.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        MandirTheme.primarySaffron,
                        MandirTheme.secondaryMaroon,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.temple_hindu_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (localeCode) {
                          'hi' => 'नया देवता या आरती जोड़ें',
                          'mr' => 'नवीन देव किंवा आरती जोडा',
                          _ => 'Add Your Deity or Aarti',
                        },
                        style: AppFonts.mukta(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: MandirTheme.secondaryMaroon,
                          height: 1.15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        switch (localeCode) {
                          'hi' => 'नाम भेजें · २४ घंटे में जोड़ देंगे 🙏',
                          'mr' => 'नाव पाठवा · २४ तासांत जोडून देऊ 🙏',
                          _ => 'Write name — added within 24 hours 🙏',
                        },
                        style: AppFonts.mukta(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: MandirTheme.textDark,
                          height: 1.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: MandirTheme.secondaryMaroon,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    switch (localeCode) {
                      'hi' => 'नाम लिखें',
                      'mr' => 'नाव लिहा',
                      _ => 'Write Name',
                    },
                    style: AppFonts.mukta(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openRequestDeityAartiScreen(
    BuildContext context, {
    String initialText = '',
    DeityRequestKind initialKind = DeityRequestKind.deity,
    String source = 'home_screen',
  }) {
    _flushActiveSearchLog(ref.read(localeProvider).languageCode);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeferredScreens.requestDeityAarti(
          initialText: initialText,
          initialKind: initialKind,
          source: source,
        ),
      ),
    );
  }

  Widget _buildEmptyCatalog(AppLocalizations l10n, String localeCode) {
    final query = ref.watch(searchQueryProvider).trim();
    final keyboardUp = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Align(
      alignment: keyboardUp ? Alignment.topCenter : Alignment.center,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: keyboardUp ? 12 : 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(keyboardUp ? 10 : 16),
              decoration: BoxDecoration(
                color: MandirTheme.primarySaffron.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.temple_hindu_rounded,
                size: keyboardUp ? 32 : 48,
                color: MandirTheme.secondaryMaroon,
              ),
            ),
            SizedBox(height: keyboardUp ? 8 : 16),
            Text(
              query.isNotEmpty
                  ? (switch (localeCode) {
                      'hi' => '’$query’ की आरती अभी नहीं मिली',
                      'mr' => '’$query’ ची आरती अजून सापडली नाही',
                      _ => 'No Aarti found for "$query"',
                    })
                  : l10n.noAartiFound,
              textAlign: TextAlign.center,
              style: AppFonts.mukta(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: MandirTheme.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              switch (localeCode) {
                'hi' =>
                  'चिंता न करें! हम २४ घंटे में यह आरती ऐप में जोड़ देंगे।',
                'mr' => 'काळजी करू नका! आम्ही २४ तासांत ही आरती ॲपमध्ये जोडू.',
                _ => 'Don’t worry! We will add this aarti within 24 hours.',
              },
              textAlign: TextAlign.center,
              style: AppFonts.mukta(fontSize: 14, color: MandirTheme.textMuted),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () {
                final low = query.toLowerCase();
                final kind = (low.contains('bhajan') || query.contains('भजन'))
                    ? DeityRequestKind.bhajan
                    : (low.contains('aarti') || query.contains('आरती'))
                    ? DeityRequestKind.aarti
                    : DeityRequestKind.deity;
                _openRequestDeityAartiScreen(
                  context,
                  initialText: query,
                  initialKind: kind,
                  source: 'home_empty_search',
                );
              },
              icon: const Icon(Icons.add_task_rounded, size: 20),
              label: Text(
                query.isNotEmpty
                    ? (switch (localeCode) {
                        'hi' => '’$query’ जोड़ने का अनुरोध भेजें (२४ घंटे)',
                        'mr' => '’$query’ जोडण्याची विनंती पाठवा (२४ तास)',
                        _ => 'Request "$query" (24h turnaround)',
                      })
                    : (switch (localeCode) {
                        'hi' => 'नई आरती / देवता का अनुरोध भेजें',
                        'mr' => 'नवीन आरती / दैवत विनंती पाठवा',
                        _ => 'Request Deity / Aarti',
                      }),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: MandirTheme.secondaryMaroon,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            if (query.isNotEmpty) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () {
                  _searchDebounce?.cancel();
                  _searchLogDebounce?.cancel();
                  _lastLoggedSearchQuery = '';
                  _searchController.clear();
                  ref.read(searchQueryProvider.notifier).state = '';
                  setState(() {});
                },
                icon: const Icon(Icons.clear, size: 16),
                label: Text(l10n.clearSearch),
                style: TextButton.styleFrom(
                  foregroundColor: MandirTheme.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildMatchingGranthsSlivers(
    BuildContext context,
    WidgetRef ref,
    String localeCode,
  ) {
    final booksAsync = ref.watch(granthBooksProvider);
    return booksAsync.maybeWhen(
      data: (_) {
        final matches = _matchingBooks(localeCode);
        if (matches.isEmpty) return const [];

        return [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(
                children: [
                  const Text('📖', style: TextStyle(fontSize: 15)),
                  const SizedBox(width: 8),
                  Text(
                    localeCode == 'hi'
                        ? 'पवित्र ग्रंथ (${matches.length})'
                        : (localeCode == 'en'
                              ? 'Scriptures (${matches.length})'
                              : 'पवित्र ग्रंथ (${matches.length})'),
                    style: AppFonts.mukta(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: MandirTheme.textDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 82,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: matches.length,
                separatorBuilder: (context, index) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final b = matches[i];
                  return Container(
                    width: 220,
                    decoration: BoxDecoration(
                      color: MandirTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFE2B04F).withValues(alpha: 0.5),
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _openBook(b),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: MandirTheme.primarySaffron.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    b.coverImage ?? '📖',
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      b.titleFor(localeCode),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppFonts.mukta(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: MandirTheme.textDark,
                                        height: 1.2,
                                      ),
                                    ),
                                    Text(
                                      b.subtitleFor(localeCode),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppFonts.mukta(
                                        fontSize: 11,
                                        color: MandirTheme.primarySaffron,
                                        fontWeight: FontWeight.w600,
                                        height: 1.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: MandirTheme.primarySaffron,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 8)),
        ];
      },
      orElse: () => const [],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  VIP CROWN BADGE & SETTINGS BOTTOM SHEET
  // ═══════════════════════════════════════════════════════════════════════════

  // ignore: unused_element
  Widget _buildVipHeaderBadge(String localeCode) {
    final isPremium = ref.watch(isPremiumProvider);
    final sub = ref.watch(subscriptionProvider);

    if (isPremium) {
      return GestureDetector(
        onTap: () => _showMembershipDetails(context, ref, localeCode),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFD54F), Color(0xFFD4AF37)],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('👑', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 4),
              Text(
                sub.isTrial ? 'TRIAL' : 'VIP',
                style: AppFonts.mukta(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF5D120B),
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => showPremiumPaywallSheet(context, ref, localeCode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3DC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('👑', style: TextStyle(fontSize: 12)),
            const SizedBox(width: 4),
            Text(
              localeCode == 'en' ? 'VIP' : 'प्रीमियम',
              style: AppFonts.mukta(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF8B1D18),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMembershipDetails(
    BuildContext context,
    WidgetRef ref,
    String localeCode,
  ) {
    final sub = ref.watch(subscriptionProvider);
    final expiryFormatted = sub.expiresAt != null
        ? '${sub.expiresAt!.day}/${sub.expiresAt!.month}/${sub.expiresAt!.year}'
        : 'Active';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFFFFBF2),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('👑', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 8),
                  Text(
                    localeCode == 'en'
                        ? 'BhaktiDhara VIP Member'
                        : (localeCode == 'hi'
                              ? 'भक्तिधारा वीआईपी सदस्य'
                              : 'भक्तिधारा व्हीआयपी सदस्य'),
                    style: AppFonts.yatraOne(
                      fontSize: 20,
                      color: const Color(0xFF5D120B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF5D120B), Color(0xFF8B1D18)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFD4AF37),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sub.isTrial
                              ? (localeCode == 'en'
                                    ? '7-Day Free Trial'
                                    : '७-दिवसीय मोफत ट्रायल')
                              : (localeCode == 'en'
                                    ? 'Annual VIP Plan'
                                    : 'वार्षिक व्हीआयपी योजना'),
                          style: AppFonts.mukta(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFFD54F),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2E7D32),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            localeCode == 'en' ? 'ACTIVE' : 'सक्रिय',
                            style: AppFonts.mukta(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      localeCode == 'en'
                          ? 'Valid until: $expiryFormatted'
                          : 'वैधता: $expiryFormatted',
                      style: AppFonts.mukta(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildBenefitRow(
                '🚫',
                localeCode == 'en'
                    ? 'Completely Ad-Free Experience'
                    : 'पूर्णपणे जाहिरातमुक्त अनुभव',
              ),
              _buildBenefitRow(
                '🔮',
                localeCode == 'en'
                    ? 'Full Horoscope (All Periods Unlocked)'
                    : 'संपूर्ण साप्ताहिक व मासिक राशीभविष्य',
              ),
              _buildBenefitRow(
                '⏳',
                localeCode == 'en'
                    ? 'Deep Panchang & Shubh Muhurta Timings'
                    : 'सर्व शुभ मुहूर्त व सखोल पंचांग',
              ),
              _buildBenefitRow(
                '🖼️',
                localeCode == 'en'
                    ? 'Unlimited Watermark-Free Greeting Cards'
                    : 'वॉटरमार्कशिवाय अमर्याद शुभेच्छा पत्रे',
              ),
              const SizedBox(height: 20),
              // 1. Primary Action: Manage / Cancel on Google Play
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    ref
                        .read(subscriptionProvider.notifier)
                        .openManageSubscription();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B1D18),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    elevation: 2,
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(
                    localeCode == 'en'
                        ? 'Manage / Cancel on Google Play'
                        : (localeCode == 'hi'
                              ? 'Google Play पर सदस्यता प्रबंधित / रद्द करें'
                              : 'Google Play वर सदस्यता व्यवस्थापित / रद्द करा'),
                    style: AppFonts.mukta(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Transparent legal disclosure
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: Text(
                  localeCode == 'en'
                      ? 'ℹ️ To cancel auto-renewal or update billing, manage your subscription directly in Google Play. Cancellation takes effect at the end of the billing cycle; your VIP access remains active until then.'
                      : (localeCode == 'hi'
                            ? 'ℹ️ ऑटो-पे रद्द करने या भुगतान बदलने के लिए Google Play में सदस्यता प्रबंधित करें। बिलिंग चक्र समाप्त होने तक आपकी वीआईपी सुविधाएं सक्रिय रहेंगी।'
                            : 'ℹ️ ऑटो-पे रद्द करण्यासाठी Google Play मध्ये सदस्यता व्यवस्थापित करा. बिलिंग सायकल संपेपर्यंत तुमचे व्हीआयपी सदस्यत्व सुरू राहील.'),
                  textAlign: TextAlign.center,
                  style: AppFonts.mukta(
                    fontSize: 11.5,
                    color: MandirTheme.textMuted,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 2. Secondary: View All Plans
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    showPremiumPaywallSheet(context, ref, localeCode);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF8B1D18),
                    side: const BorderSide(color: Color(0xFFD4AF37)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    localeCode == 'en' ? 'View All Plans' : 'सर्व योजना पहा',
                    style: AppFonts.mukta(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),

              // 3. Subscription Terms & Policy Link
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  showSubscriptionTermsDialog(context, localeCode);
                },
                child: Text(
                  localeCode == 'en'
                      ? 'Subscription Terms & Policy'
                      : (localeCode == 'hi'
                            ? 'सदस्यता नियम व नीतियां'
                            : 'सदस्यता नियम व धोरण'),
                  style: AppFonts.mukta(
                    fontSize: 12.5,
                    color: MandirTheme.textMuted,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBenefitRow(String icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(icon, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppFonts.mukta(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF2C2416),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  void _showSettingsSheet(
    BuildContext context,
    WidgetRef ref,
    String localeCode,
  ) {
    final isPremium = ref.watch(isPremiumProvider);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFFFFBF2),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Image.asset(
                    'assets/decorations/om.webp',
                    height: 26,
                    width: 26,
                    cacheWidth: 96,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    localeCode == 'en'
                        ? 'Settings & Preferences'
                        : (localeCode == 'hi'
                              ? 'सेटिंग्स व प्राथमिकताएं'
                              : 'सेटिंग्ज व प्राधान्ये'),
                    style: AppFonts.yatraOne(
                      fontSize: 19,
                      color: const Color(0xFF5D120B),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Membership banner
              InkWell(
                onTap: () {
                  Navigator.pop(ctx);
                  if (isPremium) {
                    _showMembershipDetails(context, ref, localeCode);
                  } else {
                    showPremiumPaywallSheet(context, ref, localeCode);
                  }
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isPremium
                          ? [const Color(0xFF5D120B), const Color(0xFF8B1D18)]
                          : [const Color(0xFFFFF3DC), const Color(0xFFFFE8B8)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFD4AF37),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        isPremium ? '👑' : '⭐',
                        style: const TextStyle(fontSize: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isPremium
                                  ? (localeCode == 'en'
                                        ? 'BhaktiDhara VIP Active'
                                        : 'भक्तिधारा व्हीआयपी सक्रिय')
                                  : (localeCode == 'en'
                                        ? 'Upgrade to BhaktiDhara VIP'
                                        : 'भक्तिधारा व्हीआयपी व्हा'),
                              style: AppFonts.mukta(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: isPremium
                                    ? const Color(0xFFFFD54F)
                                    : const Color(0xFF5D120B),
                              ),
                            ),
                            Text(
                              isPremium
                                  ? (localeCode == 'en'
                                        ? 'Tap to view membership details'
                                        : 'तपशील पाहण्यासाठी टॅप करा')
                                  : (localeCode == 'en'
                                        ? 'View plans & offer terms • Cancel anytime'
                                        : 'प्लान व ऑफर अटी पहा • कधीही रद्द करा'),
                              style: AppFonts.mukta(
                                fontSize: 12,
                                color: isPremium
                                    ? Colors.white.withValues(alpha: 0.85)
                                    : const Color(0xFF8B1D18),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isPremium
                            ? const Color(0xFFFFD54F)
                            : const Color(0xFF8B1D18),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Restore Purchases
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.restore_rounded,
                    color: Color(0xFF8B1D18),
                    size: 22,
                  ),
                ),
                title: Text(
                  localeCode == 'en'
                      ? 'Restore Purchases'
                      : 'खरेदी पुनर्संचयित करा',
                  style: AppFonts.mukta(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2C2416),
                  ),
                ),
                subtitle: Text(
                  localeCode == 'en'
                      ? 'Sync Play Store or previous subscription'
                      : 'प्ले स्टोअर सदस्यता सिंक करा',
                  style: AppFonts.mukta(
                    fontSize: 12,
                    color: MandirTheme.textMuted,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  Navigator.pop(ctx);
                  final restored = await ref
                      .read(subscriptionProvider.notifier)
                      .restorePurchase();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFF5D120B),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        content: Text(
                          restored
                              ? (localeCode == 'en'
                                    ? '✅ Purchases restored successfully!'
                                    : '✅ सदस्यता यशस्वीरीत्या पुनर्संचयित केली!')
                              : (localeCode == 'en'
                                    ? 'No active subscription found.'
                                    : 'कोणतीही सक्रिय सदस्यता आढळली नाही.'),
                          style: AppFonts.mukta(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    );
                  }
                },
              ),

              // ── Manage / Cancel Subscription (Mandatory for FTC / Play Store) ──
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.manage_accounts_rounded,
                    color: Color(0xFF8B1D18),
                    size: 22,
                  ),
                ),
                title: Text(
                  localeCode == 'en'
                      ? 'Manage / Cancel Subscription'
                      : (localeCode == 'hi'
                            ? 'सदस्यता प्रबंधित / रद्द करें'
                            : 'सदस्यता व्यवस्थापित / रद्द करा'),
                  style: AppFonts.mukta(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2C2416),
                  ),
                ),
                subtitle: Text(
                  localeCode == 'en'
                      ? 'Google Play auto-renewal & cancellations'
                      : (localeCode == 'hi'
                            ? 'Google Play ऑटो-पे व रद्दीकरण'
                            : 'Google Play ऑटो-पे व रद्द करणे'),
                  style: AppFonts.mukta(
                    fontSize: 12,
                    color: MandirTheme.textMuted,
                  ),
                ),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                onTap: () {
                  Navigator.pop(ctx);
                  ref
                      .read(subscriptionProvider.notifier)
                      .openManageSubscription();
                },
              ),

              // ── Rate BhaktiDhara ─────────────────────────────────────
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFF3DC), Color(0xFFFFE8B8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Icon(
                    Icons.star_rounded,
                    color: Color(0xFFD4AF37),
                    size: 22,
                  ),
                ),
                title: Text(
                  localeCode == 'en'
                      ? 'Rate BhaktiDhara'
                      : (localeCode == 'hi'
                            ? 'भक्तिधारा को रेटिंग दें'
                            : 'भक्तिधारा ला रेटिंग द्या'),
                  style: AppFonts.mukta(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2C2416),
                  ),
                ),
                subtitle: Text(
                  localeCode == 'en'
                      ? 'Share your blessings on Play Store'
                      : (localeCode == 'hi'
                            ? 'Play Store पर अपना आशीर्वाद दें'
                            : 'Play Store वर तुमचा आशीर्वाद द्या'),
                  style: AppFonts.mukta(
                    fontSize: 12,
                    color: MandirTheme.textMuted,
                  ),
                ),
                trailing: const Icon(
                  Icons.open_in_new_rounded,
                  size: 18,
                  color: Color(0xFFD4AF37),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(reviewServiceProvider).openStoreListing();
                },
              ),

              // Terms of Use & Subscription Policy Link
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.gavel_rounded,
                    color: Color(0xFF8B1D18),
                    size: 22,
                  ),
                ),
                title: Text(
                  localeCode == 'en'
                      ? 'Terms of Use & Subscription Policy'
                      : (localeCode == 'hi'
                            ? 'नियम व शर्तें एवं सदस्यता नीति'
                            : 'वापर नियम व सदस्यता धोरण'),
                  style: AppFonts.mukta(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2C2416),
                  ),
                ),
                subtitle: Text(
                  localeCode == 'en'
                      ? 'Trial terms, auto-renewal & cancellation policy'
                      : (localeCode == 'hi'
                            ? 'ट्रायल, स्वतः नवीनीकरण एवं रद्दीकरण नियम'
                            : 'ट्रायल, स्वयं-नूतनीकरण व रद्द करण्याचे नियम'),
                  style: AppFonts.mukta(
                    fontSize: 12,
                    color: MandirTheme.textMuted,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, size: 18),
                onTap: () {
                  Navigator.pop(ctx);
                  showSubscriptionTermsDialog(context, localeCode);
                },
              ),

              // Privacy Policy Link
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.privacy_tip_outlined,
                    color: Color(0xFF8B1D18),
                    size: 22,
                  ),
                ),
                title: Text(
                  localeCode == 'en' ? 'Privacy Policy' : 'गोपनीयता धोरण',
                  style: AppFonts.mukta(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF2C2416),
                  ),
                ),
                subtitle: Text(
                  'Privacy-first • Zero tracking',
                  style: AppFonts.mukta(
                    fontSize: 12,
                    color: MandirTheme.textMuted,
                  ),
                ),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                onTap: () async {
                  final uri = Uri.parse(
                    'https://adityakaldhone.github.io/BhaktiDhara/privacy.html',
                  );
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } else {
                    if (context.mounted) {
                      showSubscriptionTermsDialog(context, localeCode);
                    }
                  }
                },
              ),

              const SizedBox(height: 12),
              Center(
                child: Text(
                  'BhaktiDhara Aarti Sangrah v1.2.3\nHetzner Mandir Cloud • Powered by Gemini AI',
                  textAlign: TextAlign.center,
                  style: AppFonts.mukta(
                    fontSize: 11,
                    color: MandirTheme.textMuted,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  SEARCH BAR & VOICE SEARCH
  // ═══════════════════════════════════════════════════════════════════════════
  void _scheduleSearchLog(String rawQuery, String localeCode) {
    _searchLogDebounce?.cancel();
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      _lastLoggedSearchQuery = '';
      return;
    }
    if (trimmed.length < 2) return;
    _searchLogDebounce = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      _logHomeSearch(trimmed, localeCode, source: 'typed');
    });
  }

  void _flushActiveSearchLog(String localeCode) {
    final pending = _searchController.text.trim();
    if (pending.isEmpty) return;
    _searchDebounce?.cancel();
    _searchLogDebounce?.cancel();
    if (ref.read(searchQueryProvider) != _searchController.text) {
      ref.read(searchQueryProvider.notifier).state = _searchController.text;
    }
    _logHomeSearch(pending, localeCode, source: 'result_tap', minLength: 1);
  }

  void _submitSearch(String value, String localeCode) {
    _searchDebounce?.cancel();
    _searchLogDebounce?.cancel();
    if (ref.read(searchQueryProvider) != value) {
      ref.read(searchQueryProvider.notifier).state = value;
    }
    _logHomeSearch(value, localeCode, source: 'submit', minLength: 1);
    if (_homeScrollController.hasClients && _homeScrollController.offset > 0) {
      _homeScrollController.jumpTo(0);
    }
  }

  void _logHomeSearch(
    String rawQuery,
    String localeCode, {
    required String source,
    int minLength = 2,
  }) {
    final trimmed = rawQuery.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.length < minLength) return;
    final normalized = trimmed.toLowerCase();
    if (normalized == _lastLoggedSearchQuery) return;

    final catalogMatches = ref.read(filteredCatalogProvider).asData?.value;
    if (catalogMatches == null) return;
    _lastLoggedSearchQuery = normalized;

    final granthMatches = _matchingBooks(localeCode);
    final region = ref.read(selectedRegionProvider)?.name ?? '';

    BackendService.trackHomeSearch(
      trimmed,
      resultsCount: catalogMatches.length,
      granthCount: granthMatches.length,
      locale: localeCode,
      source: source,
      region: region,
    );
  }

  Widget _buildSearchBar(AppLocalizations l10n, String localeCode) {
    final query = ref.watch(searchQueryProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: MandirTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFEBE3D5), // Subtle warm beige
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: TextField(
          key: const Key('home-search-textfield'),
          controller: _searchController,
          focusNode: _searchFocusNode,
          textInputAction: TextInputAction.search,
          textAlignVertical: TextAlignVertical.center,
          style: AppFonts.notoSans(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: MandirTheme.textDark,
          ),
          onSubmitted: (value) => _submitSearch(value, localeCode),
          onChanged: (value) {
            _searchDebounce?.cancel();
            _searchDebounce = Timer(const Duration(milliseconds: 250), () {
              if (!mounted) return;
              ref.read(searchQueryProvider.notifier).state = value;
              if (_homeScrollController.hasClients &&
                  _homeScrollController.offset > 0) {
                _homeScrollController.jumpTo(0);
              }
            });
            _scheduleSearchLog(value, localeCode);
          },
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            hintStyle: AppFonts.notoSans(
              color: MandirTheme.textMuted,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
            prefixIcon: const Icon(
              Icons.search,
              color: MandirTheme.textMuted,
              size: 21,
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (query.isNotEmpty || _searchController.text.isNotEmpty)
                  IconButton(
                    icon: const Icon(
                      Icons.clear,
                      color: MandirTheme.textMuted,
                      size: 20,
                    ),
                    tooltip: l10n.clearSearch,
                    splashRadius: 18,
                    onPressed: () {
                      _searchDebounce?.cancel();
                      _searchLogDebounce?.cancel();
                      _lastLoggedSearchQuery = '';
                      _searchController.clear();
                      ref.read(searchQueryProvider.notifier).state = '';
                      setState(() {});
                    },
                  ),
                IconButton(
                  icon: Icon(
                    (!kEnableBhaktiAi && _isListening)
                        ? Icons.mic
                        : Icons.mic_none,
                    color: (!kEnableBhaktiAi && _isListening)
                        ? MandirTheme.primarySaffron
                        : MandirTheme.textMuted,
                    size: 21,
                  ),
                  tooltip: l10n.voiceSearch,
                  splashRadius: 18,
                  onPressed: () {
                    if (kEnableBhaktiAi) {
                      DeferredScreens.showVoiceModal(context, ref);
                    } else {
                      _handleVoiceSearch(l10n, localeCode);
                    }
                  },
                ),
                const SizedBox(width: 4),
              ],
            ),
            border: InputBorder.none,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleVoiceSearch(
    AppLocalizations l10n,
    String localeCode,
  ) async {
    if (!_speechEnabled) {
      final available = await _speechToText.initialize(
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
      );
      _speechEnabled = available;
      if (!available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.speechNotAvailable),
              backgroundColor: MandirTheme.secondaryMaroon,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
    }

    String targetLocaleId = 'en_IN';
    try {
      final locales = await _speechToText.locales();
      if (localeCode == 'hi') {
        final match = locales
            .where((l) => l.localeId.toLowerCase().startsWith('hi'))
            .toList();
        if (match.isNotEmpty) {
          targetLocaleId = match.first.localeId;
        }
      } else if (localeCode == 'mr') {
        final match = locales
            .where((l) => l.localeId.toLowerCase().startsWith('mr'))
            .toList();
        if (match.isNotEmpty) {
          targetLocaleId = match.first.localeId;
        } else {
          final hiMatch = locales
              .where((l) => l.localeId.toLowerCase().startsWith('hi'))
              .toList();
          if (hiMatch.isNotEmpty) {
            targetLocaleId = hiMatch.first.localeId;
          }
        }
      } else {
        final match = locales
            .where((l) => l.localeId.toLowerCase().startsWith('en'))
            .toList();
        if (match.isNotEmpty) {
          targetLocaleId = match.first.localeId;
        }
      }
    } catch (_) {}

    if (!mounted) return;
    _openVoiceSearchModal(l10n, targetLocaleId);
  }

  void _openVoiceSearchModal(AppLocalizations l10n, String targetLocaleId) {
    String recognizedQuery = '';
    bool isListeningNow = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: MandirTheme.backgroundCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final cancelLabel = MaterialLocalizations.of(
              context,
            ).cancelButtonLabel;
            final searchLabel = MaterialLocalizations.of(
              context,
            ).searchFieldLabel;

            void startListening() async {
              try {
                if (mounted) setState(() => _isListening = true);
                await _speechToText.listen(
                  onResult: (result) {
                    setModalState(() {
                      recognizedQuery = result.recognizedWords;
                    });
                    if (result.finalResult &&
                        recognizedQuery.trim().isNotEmpty) {
                      _applyVoiceQuery(recognizedQuery);
                      if (modalContext.mounted &&
                          Navigator.of(modalContext).canPop()) {
                        Navigator.of(modalContext).pop();
                      }
                    }
                  },
                  listenOptions: stt.SpeechListenOptions(
                    localeId: targetLocaleId,
                    listenMode: stt.ListenMode.search,
                    cancelOnError: false,
                    partialResults: true,
                  ),
                );
              } catch (_) {}
            }

            if (!_speechToText.isListening && isListeningNow) {
              startListening();
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.brown.shade200,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      l10n.voiceSearch,
                      style: AppFonts.mukta(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: MandirTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isListeningNow ? l10n.listening : l10n.speakNow,
                      style: AppFonts.mukta(
                        fontSize: 16,
                        color: MandirTheme.primarySaffron,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 24),
                    GestureDetector(
                      onTap: () async {
                        if (_speechToText.isListening) {
                          await _speechToText.stop();
                          setModalState(() => isListeningNow = false);
                          if (recognizedQuery.trim().isNotEmpty) {
                            _applyVoiceQuery(recognizedQuery);
                            if (modalContext.mounted &&
                                Navigator.of(modalContext).canPop()) {
                              Navigator.of(modalContext).pop();
                            }
                          }
                        } else {
                          setModalState(() => isListeningNow = true);
                          startListening();
                        }
                      },
                      child: Container(
                        width: 86,
                        height: 86,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: MandirTheme.primarySaffron,
                          boxShadow: [
                            BoxShadow(
                              color: MandirTheme.primarySaffron.withValues(
                                alpha: 0.35,
                              ),
                              blurRadius: 20,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: Icon(
                          isListeningNow ? Icons.mic : Icons.mic_none,
                          color: Colors.white,
                          size: 42,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 56),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: MandirTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFEBE3D5)),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        recognizedQuery.isNotEmpty
                            ? recognizedQuery
                            : l10n.speakNow,
                        textAlign: TextAlign.center,
                        style: AppFonts.mukta(
                          fontSize: 19,
                          fontWeight: recognizedQuery.isNotEmpty
                              ? FontWeight.bold
                              : FontWeight.w400,
                          color: recognizedQuery.isNotEmpty
                              ? MandirTheme.textDark
                              : MandirTheme.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              await _speechToText.stop();
                              if (modalContext.mounted &&
                                  Navigator.of(modalContext).canPop()) {
                                Navigator.of(modalContext).pop();
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: MandirTheme.textMuted,
                              side: const BorderSide(color: Color(0xFFEBE3D5)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              cancelLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        if (recognizedQuery.trim().isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                await _speechToText.stop();
                                _applyVoiceQuery(recognizedQuery);
                                if (modalContext.mounted &&
                                    Navigator.of(modalContext).canPop()) {
                                  Navigator.of(modalContext).pop();
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MandirTheme.primarySaffron,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.search, size: 18),
                                  const SizedBox(width: 6),
                                  Text(
                                    searchLabel,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() async {
      if (_speechToText.isListening) {
        await _speechToText.stop();
      }
      if (mounted) setState(() => _isListening = false);
    });
  }

  void _applyVoiceQuery(String query) {
    final clean = query.trim();
    if (clean.isNotEmpty) {
      _searchDebounce?.cancel();
      _searchLogDebounce?.cancel();
      _searchController.text = clean;
      ref.read(searchQueryProvider.notifier).state = clean;
      _logHomeSearch(
        clean,
        ref.read(localeProvider).languageCode,
        source: 'voice',
        minLength: 1,
      );
      setState(() {});
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  AARTI CARD
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildAartiCard(
    AartiItem item,
    AppLocalizations l10n,
    String localeCode, {
    ({String asset, String url})? portrait,
  }) {
    final query = ref.read(searchQueryProvider).trim();
    final bool isSearch = query.isNotEmpty;

    // In Sacred Collection browsing:
    // Display the canonical Deity Aarti collection title!
    // E.g., for English: "Shri Gondavlekar Maharaj Aarti", subtitle: "श्री गोंदवलेकर महाराज आरती"
    // E.g., for Marathi/Hindi: "श्री गोंदवलेकर महाराज आरती", subtitle: "Shri Gondavlekar Maharaj Aarti"
    // If a search query is active, display the matched aarti title.
    final String primaryTitle;
    final String subtitle;

    if (isSearch) {
      primaryTitle = item.localizedTitle(localeCode);
      subtitle = item.title;
    } else {
      if (localeCode == 'en') {
        primaryTitle = item.deityAartiTitle('en');
        subtitle = item.deityAartiTitle('mr');
      } else {
        primaryTitle = item.deityAartiTitle(localeCode);
        subtitle = item.deityAartiTitle('en');
      }
    }

    final resolvedPortrait = portrait ?? _resolveDeityPortrait(item.deity);

    return Container(
      decoration: BoxDecoration(
        color: MandirTheme.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MandirTheme.cardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8A5A2B).withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _openAarti(item),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                // 1. Right-side decorative mandala
                Positioned(
                  right: -12,
                  bottom: -12,
                  child: Image.asset(
                    'assets/decorations/card_right_design.webp',
                    width: 56,
                    height: 56,
                    cacheWidth: 120,
                    fit: BoxFit.contain,
                    opacity: const AlwaysStoppedAnimation(0.20),
                  ),
                ),

                // 2. Main vertical grid card content
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: MandirTheme.imageSurface,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: Center(
                            child: DeityPortraitImage(
                              imageAsset: resolvedPortrait.asset,
                              imageUrl: resolvedPortrait.url,
                              fit: BoxFit.contain,
                              cacheHeight: 240,
                              errorBuilder: (context, error, stackTrace) {
                                return Image.asset(
                                  'assets/decorations/om.webp',
                                  fit: BoxFit.contain,
                                  cacheWidth: 160,
                                  errorBuilder: (_, _, _) => Center(
                                    child: Text(
                                      item.deityEmoji,
                                      style: const TextStyle(fontSize: 30),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Primary Title (Deity Aarti Title)
                      Text(
                        primaryTitle,
                        style: _cardTitleStyle,
                        maxLines: 3,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),

                      // Subtitle (English or Marathi counterpart)
                      Text(
                        subtitle,
                        style: _cardSubtitleStyle,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                      ),

                      /* Temporarily hidden in 2-column grid layout:
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            height: 30,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                            ),
                            decoration: BoxDecoration(
                              color: MandirTheme.cardPrimaryButton,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.hasPlayableMedia
                                      ? Icons.play_arrow
                                      : Icons.menu_book_rounded,
                                  color: MandirTheme.cardButtonText,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(switch ((
                                  item.lyrics.isNotEmpty,
                                  item.hasPlayableMedia,
                                )) {
                                  (true, false) => switch (localeCode) {
                                    'hi' => 'पढ़ें',
                                    'mr' => 'वाचा',
                                    _ => 'Read',
                                  },
                                  (false, true) => switch (localeCode) {
                                    'hi' => 'सुनें',
                                    'mr' => 'ऐका',
                                    _ => 'Listen',
                                  },
                                  _ => switch (localeCode) {
                                    'hi' => 'पढ़ें · सुनें',
                                    'mr' => 'वाचा · ऐका',
                                    _ => 'Read · Listen',
                                  },
                                }, style: _cardButtonStyle),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Container(
                            width: 30,
                            height: 30,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: const BoxDecoration(
                              color: MandirTheme.arrowBackground,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chevron_right,
                              color: MandirTheme.arrowIcon,
                              size: 19,
                            ),
                          ),
                        ],
                      ),
                      */
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  LANGUAGE DROPDOWN & SELECTOR
  // ═══════════════════════════════════════════════════════════════════════════
  // ═══════════════════════════════════════════════════════════════════════════
  //  DEITY IMAGE ASSETS
  // ═══════════════════════════════════════════════════════════════════════════
  ({String asset, String url}) _resolveDeityPortrait(String deity) {
    return resolveDeityPortrait(
      deity,
      deities: ref.read(allBhaktiDeitiesProvider),
    );
  }
}

/// Keeps the dashboard search bar pinned below the collapsed header.
class _PinnedSearchBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final bool hasQuery;
  final bool hasFocus;
  final bool isListening;
  final String localeCode;

  const _PinnedSearchBarDelegate({
    required this.child,
    required this.hasQuery,
    required this.hasFocus,
    required this.isListening,
    required this.localeCode,
  });

  // 48px field + 4px vertical padding on each side.
  static const double _height = 56;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: MandirTheme.backgroundCream,
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedSearchBarDelegate oldDelegate) =>
      hasQuery != oldDelegate.hasQuery ||
      hasFocus != oldDelegate.hasFocus ||
      isListening != oldDelegate.isListening ||
      localeCode != oldDelegate.localeCode;
}
