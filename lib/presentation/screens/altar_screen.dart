import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nitya_aarti/core/theme/app_fonts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_android/webview_flutter_android.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/youtube_embed_guard.dart';
import '../../domain/entities/aarti_item.dart';
import '../../domain/rights/content_rights_policy.dart';
import '../../services/audio_service.dart';
import '../../services/backend_service.dart';
import '../providers/aarti_favorites_provider.dart';
import '../providers/content_rights_provider.dart';
import '../providers/deity_affinity_provider.dart';
import '../providers/review_provider.dart';
import '../widgets/devotional_review_dialog.dart';
import '../widgets/lyric_card.dart';
import '../widgets/nitya_pin_sheet.dart';
import '../widgets/request_deity_section.dart';
import '../widgets/youtube_web_iframe.dart';
import 'copyright_report_screen.dart';
import 'request_deity_aarti_screen.dart';

/// App origin used as Referer so YouTube embeds avoid Error 153 /
/// "Watch on YouTube" interstitial.
const String _kYoutubeEmbedOrigin = 'https://com.kaldhone.bhaktidhara';

/// Opens an aarti that was already in the collection when a devotee tried to request it.
void openAartiAltar(BuildContext context, AartiItem aarti) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => AartiAltarScreen(aarti: aarti)),
  );
}

/// Screen 2 — Chanting Altar (In-App Embedded Video Player & Devotional Manuscript).
///
/// Top area (Header, Video, Pooja Tools) is fixed.
/// Lyrics below are manually scrollable (no audio sync).
class AartiAltarScreen extends ConsumerStatefulWidget {
  final AartiItem aarti;

  /// Opened from the first-launch Ishta Devta picker: offer the Nitya Aarti
  /// pin + reminder sheet when the aarti ends or the devotee leaves.
  final bool fromOnboarding;
  final bool autoplay;

  const AartiAltarScreen({
    super.key,
    required this.aarti,
    this.fromOnboarding = false,
    this.autoplay = true,
  });

  @override
  ConsumerState<AartiAltarScreen> createState() => _AartiAltarScreenState();
}

class _AartiAltarScreenState extends ConsumerState<AartiAltarScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  WebViewController? _webController;
  bool _isLoading = true;
  // ignore: unused_field
  bool _isScreenAwake = true;
  bool _isDeepakLit = false;
  bool _showUnmuteHint = false;
  int _videoFallbackIndex = 0;
  bool _webViewDetached = false;

  /// Foreground time on this screen that counts as a completed aarti when the
  /// video's end isn't observed (user reads lyrics only, or video errors).
  static const _completionDwell = Duration(minutes: 3);
  final Stopwatch _dwell = Stopwatch();
  Timer? _completionTimer;
  bool _completionLogged = false;
  late final DeityAffinityNotifier _affinity;

  // Accessibility font scaler for 50+ demographic (1.0x, 1.25x, 1.5x)
  static const _fontScales = [1.0, 1.25, 1.5];
  int _fontScaleIndex = 0;
  double get _fontScale => _fontScales[_fontScaleIndex];

  void _cycleFontScale() {
    HapticFeedback.lightImpact();
    setState(() {
      _fontScaleIndex = (_fontScaleIndex + 1) % _fontScales.length;
    });
    final label = _fontScaleIndex == 0
        ? 'सामान्य (1.0x)'
        : (_fontScaleIndex == 1 ? 'मोठा (1.25x)' : 'खूप मोठा (1.5x)');
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'अक्षर आकार: $label',
          style: AppFonts.mukta(fontWeight: FontWeight.bold),
        ),
        duration: const Duration(milliseconds: 900),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  final AudioService _audio = AudioService();

  // Animations for pooja tools
  late final AnimationController _bellController;
  late final AnimationController _shankhController;
  late final AnimationController _deepakController;
  late final AnimationController _petalsController;

  final List<_FlowerParticle> _petals = [];
  final math.Random _random = math.Random();
  Timer? _pushpaTimer;
  ui.Image? _pushpaImage;

  /// The page as the copyright policy allows it: withheld text and paused
  /// video are removed; prayer controls and layout stay the same.
  AartiItem get _aarti {
    if (_disposed) return _gated ?? widget.aarti;
    final policy = ref.read(contentRightsProvider);
    if (!identical(policy, _gatedPolicy) ||
        !identical(widget.aarti, _gatedSource)) {
      _gatedPolicy = policy;
      _gatedSource = widget.aarti;
      _gated = policy.gateItem(widget.aarti);
    }
    return _gated!;
  }

  ContentRightsPolicy? _gatedPolicy;
  AartiItem? _gatedSource;
  AartiItem? _gated;
  bool _playerStopped = false;
  bool _disposed = false;

  String get _activeVideoId =>
      _aarti.videoIdWithFallback(_videoFallbackIndex);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _affinity = ref.read(deityAffinityProvider.notifier);
    BackendService.trackEvent(
      'aarti_open',
      item: _aarti.title,
      props: {'id': _aarti.id, 'deity': _aarti.deity},
    );
    AnalyticsService.logFunnelEvent(
      FunnelEvent.aartiOpen,
      parameters: {'item_id': _aarti.id, 'deity': _aarti.deity},
    );
    _resumeCompletionTimer();
    try {
      WakelockPlus.enable().catchError((_) {});
    } catch (_) {}
    _loadPushpaAsset();

    // 1. Tool animations
    _bellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _shankhController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    // Tools keep animating for as long as their sound is playing.
    _audio.bellPlaying.addListener(
      () => _syncToolAnimation(_bellController, _audio.bellPlaying.value),
    );
    _audio.conchPlaying.addListener(
      () => _syncToolAnimation(_shankhController, _audio.conchPlaying.value),
    );

    // Continuous breathing flame flicker for diya
    _deepakController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _petalsController =
        AnimationController(
          vsync: this,
          duration: const Duration(seconds: 1),
        )..addListener(() {
          // Particles are repainted by the controller; rebuilding the screen here
          // would also rebuild the YouTube platform view on every frame.
          for (var p in _petals) {
            p.update();
          }
          _petals.removeWhere((p) => p.y > 1.15);
          if (_petals.isEmpty && _pushpaTimer == null) {
            _petalsController.stop();
          }
        });

    // 2. Embedded YouTube Player (only when media is genuinely available)
    if (!kIsWeb && _aarti.hasPlayableMedia) {
      _initMobileWebViewController();
    } else {
      _isLoading = false;
    }
  }

  void _initMobileWebViewController() {
    try {
      final videoId = _activeVideoId;
      final embedHtml =
          '''
<!DOCTYPE html>
<html>
  <head>
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
    <meta name="referrer" content="strict-origin-when-cross-origin">
    <style>
      * { margin: 0; padding: 0; box-sizing: border-box; }
      html, body { width: 100%; height: 100%; background: #000; overflow: hidden; }
      #player { width: 100%; height: 100%; }
    </style>
  </head>
  <body>
    <div id="player"></div>
    <script>
      var tag = document.createElement('script');
      tag.src = 'https://www.youtube.com/iframe_api';
      document.head.appendChild(tag);

      var player;
      var reportedMuted = false;
      var playerCreated = false;

      function post(msg) {
        try {
          if (window.PlayerBridge && PlayerBridge.postMessage) {
            PlayerBridge.postMessage(String(msg));
          }
        } catch (e) {}
      }

      function reportMuteState() {
        if (!player || !player.isMuted) return;
        try {
          if (player.isMuted()) {
            if (!reportedMuted) {
              reportedMuted = true;
              post('muted');
            }
          } else if (reportedMuted) {
            reportedMuted = false;
            post('unmuted');
          }
        } catch (e) {}
      }

      function onYouTubeIframeAPIReady() {
        if (playerCreated) return;
        playerCreated = true;
        player = new YT.Player('player', {
          height: '100%',
          width: '100%',
          videoId: '$videoId',
          host: 'https://www.youtube.com',
          playerVars: {
            autoplay: ${widget.autoplay ? 1 : 0},
            mute: 0,
            playsinline: 1,
            rel: 0,
            controls: 1,
            fs: 0,
            iv_load_policy: 3,
            enablejsapi: 1,
            origin: '$_kYoutubeEmbedOrigin'
          },
          events: {
            onReady: function () {
              try {
                player.unMute();
                player.setVolume(100);
                if (${widget.autoplay}) player.playVideo();
              } catch (e) {}
              reportMuteState();
            },
            onStateChange: function (event) {
              reportMuteState();
              if (event && event.data === 0) post('ended');
            },
            onError: function (event) {
              post('error:' + event.data);
            }
          }
        });
      }

      window.onYouTubeIframeAPIReady = onYouTubeIframeAPIReady;
      if (window.YT && window.YT.Player) {
        onYouTubeIframeAPIReady();
      }
    </script>
  </body>
</html>
''';

      late final PlatformWebViewControllerCreationParams params;
      if (WebViewPlatform.instance is WebKitWebViewPlatform) {
        params = WebKitWebViewControllerCreationParams(
          allowsInlineMediaPlayback: true,
          mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
        );
      } else {
        params = const PlatformWebViewControllerCreationParams();
      }

      final controller = WebViewController.fromPlatformCreationParams(params);

      if (controller.platform is AndroidWebViewController) {
        final android = controller.platform as AndroidWebViewController;
        android.setMediaPlaybackRequiresUserGesture(false);
      }

      controller
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..addJavaScriptChannel(
          'PlayerBridge',
          onMessageReceived: _onPlayerBridgeMessage,
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (mounted) setState(() => _isLoading = false);
            },
            onNavigationRequest: (request) {
              final url = request.url;
              if (isSignInUrl(url)) return NavigationDecision.prevent;
              if (url.startsWith('https://www.youtube.com/embed') ||
                  url.startsWith('https://www.youtube-nocookie.com/embed') ||
                  url.startsWith('about:') ||
                  url.startsWith('https://www.youtube.com/iframe_api') ||
                  url.contains('youtube.com/s/player') ||
                  url.contains('googlevideo.com') ||
                  url.contains('google.com') ||
                  url.contains('ytimg.com') ||
                  url.contains('gstatic.com')) {
                return NavigationDecision.navigate;
              }
              if (url.contains('youtube.com/watch') ||
                  url.contains('youtu.be/') ||
                  url.contains('youtube.com/@') ||
                  url.contains('youtube.com/channel')) {
                final uri = Uri.tryParse(url);
                if (uri != null) {
                  launchUrl(uri, mode: LaunchMode.externalApplication);
                }
                return NavigationDecision.prevent;
              }
              return NavigationDecision.navigate;
            },
          ),
        )
        ..loadHtmlString(embedHtml, baseUrl: '$_kYoutubeEmbedOrigin/');

      _webController = controller;
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onPlayerBridgeMessage(JavaScriptMessage message) {
    if (!mounted) return;
    final data = message.message;

    if (data == 'muted') {
      if (!_showUnmuteHint) setState(() => _showUnmuteHint = true);
      return;
    }
    if (data == 'unmuted') {
      if (_showUnmuteHint) setState(() => _showUnmuteHint = false);
      return;
    }
    if (data == 'ended') {
      _logAartiCompleted('video_ended');
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        NityaPinSheet.maybeShow(
          context,
          ref,
          _aarti,
          fromOnboarding: widget.fromOnboarding,
          trigger: 'finished',
        );
      }
      return;
    }
    if (data.startsWith('error:')) {
      final code = int.tryParse(data.substring(6)) ?? 0;
      if (code == 100 || code == 101 || code == 150 || code == 153) {
        _tryNextBackupVideo();
      }
    }
  }

  void _tryNextBackupVideo() {
    final maxIndex = _aarti.backupVideoIds.length;
    if (_videoFallbackIndex >= maxIndex) return;
    setState(() {
      _videoFallbackIndex += 1;
      _isLoading = true;
      _showUnmuteHint = false;
    });
    _initMobileWebViewController();
  }

  // ignore: unused_element
  Future<void> _unmuteFromUserTap() async {
    setState(() => _showUnmuteHint = false);
    await _webController?.runJavaScript('''
      if (player) {
        try {
          player.unMute();
          player.playVideo();
        } catch (e) {}
      }
    ''');
  }

  Future<void> _loadPushpaAsset() async {
    try {
      final byteData = await rootBundle.load('assets/aarti_screen/pushpa.webp');
      final bytes = byteData.buffer.asUint8List();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 80,
        targetHeight: 80,
      );
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() {
          _pushpaImage = frame.image;
        });
      }
    } catch (_) {}
  }

  void _resumeCompletionTimer() {
    if (_completionLogged) return;
    _dwell.start();
    _completionTimer?.cancel();
    final remaining = _completionDwell - _dwell.elapsed;
    _completionTimer = Timer(
      remaining.isNegative ? Duration.zero : remaining,
      () => _logAartiCompleted('dwell'),
    );
  }

  void _pauseCompletionTimer() {
    _dwell.stop();
    _completionTimer?.cancel();
  }

  void _logAartiCompleted(String trigger) {
    if (_completionLogged) return;
    _completionLogged = true;
    _pauseCompletionTimer();
    AnalyticsService.logFunnelEvent(
      FunnelEvent.aartiCompleted,
      parameters: {
        'item_id': _aarti.id,
        'deity': _aarti.deity,
        'trigger': trigger,
        'seconds': _dwell.elapsed.inSeconds,
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resumeCompletionTimer();
      // Recreate the platform view after background/foreground transitions
      // where Android may destroy the underlying surface.
      if (!kIsWeb &&
          _aarti.hasPlayableMedia &&
          (_webViewDetached || _webController == null)) {
        _webViewDetached = false;
        if (mounted) setState(() => _isLoading = true);
        _initMobileWebViewController();
      } else {
        _webViewDetached = false;
      }
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _pauseCompletionTimer();
      if (!kIsWeb && _webController != null) {
        _detachWebViewForLifecycle();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _completionTimer?.cancel();
    _detachWebViewForLifecycle();
    _affinity.recordSession(
      _aarti.deity,
      _dwell.elapsed,
      completed: _completionLogged,
    );
    try {
      WakelockPlus.disable().catchError((_) {});
    } catch (_) {}
    _pushpaTimer?.cancel();
    _audio.dispose();
    _bellController.dispose();
    _shankhController.dispose();
    _deepakController.dispose();
    _petalsController.dispose();
    super.dispose();
  }

  void _detachWebViewForLifecycle() {
    if (_webController == null || _webViewDetached) return;
    _webViewDetached = true;
    try {
      _webController?.runJavaScript(
        'try{if(window.player&&player.pauseVideo){player.pauseVideo();}}catch(e){}',
      );
    } catch (_) {}
    try {
      // Avoid RenderThread drawing on a destroyed surface on older Android/OEM builds.
      _webController?.loadHtmlString(
        '<!doctype html><html><body style="margin:0;background:#000"></body></html>',
      );
    } catch (_) {}
    _webController = null;
  }

  // ── Pooja Tool Handlers ──────────────────────────────────────────────────

  // ignore: unused_element
  void _toggleScreenAwake(bool value) {
    setState(() => _isScreenAwake = value);
    try {
      if (value) {
        WakelockPlus.enable().catchError((_) {});
      } else {
        WakelockPlus.disable().catchError((_) {});
      }
    } catch (_) {}
  }

  void _onGhantiTap() {
    _audio.toggleBell();
  }

  void _onShankhTap() {
    _audio.toggleConch();
  }

  void _syncToolAnimation(AnimationController controller, bool playing) {
    if (playing) {
      controller.repeat();
    } else {
      controller
        ..stop()
        ..value = 0.0;
    }
  }

  void _onDeepakTap() {
    HapticFeedback.mediumImpact();
    setState(() {
      _isDeepakLit = !_isDeepakLit;
      if (_isDeepakLit) {
        _deepakController.repeat(reverse: true);
      } else {
        _deepakController.stop();
        _deepakController.reset();
      }
    });
  }

  /// First tap starts a continuous flower shower, the next tap stops it.
  void _onPushpaTap() {
    HapticFeedback.mediumImpact();
    if (_pushpaTimer != null) {
      _pushpaTimer!.cancel();
      _pushpaTimer = null;
      _petals.clear();
      _petalsController
        ..stop()
        ..value = 0.0;
      return;
    }
    _spawnPetals(36, spread: 0.45);
    _pushpaTimer = Timer.periodic(
      const Duration(milliseconds: 700),
      (_) => _spawnPetals(8, spread: 0.15),
    );
  }

  void _spawnPetals(int count, {required double spread}) {
    for (int i = 0; i < count; i++) {
      final typeIndex = i % 5;
      final type = FlowerType.values[typeIndex];
      final baseSize =
          (type == FlowerType.blossom || type == FlowerType.marigoldFlower)
          ? 26.0 + _random.nextDouble() * 12.0
          : 18.0 + _random.nextDouble() * 10.0;

      _petals.add(
        _FlowerParticle(
          x: _random.nextDouble(),
          y: -_random.nextDouble() * spread,
          size: baseSize,
          speedY: 0.0035 + _random.nextDouble() * 0.0045,
          swingSpeed: 0.02 + _random.nextDouble() * 0.035,
          swingAmplitude: 0.015 + _random.nextDouble() * 0.03,
          rotation: _random.nextDouble() * 2 * math.pi,
          rotationSpeed: (_random.nextDouble() - 0.5) * 0.05,
          flipProgress: _random.nextDouble() * math.pi,
          flipSpeed: 0.03 + _random.nextDouble() * 0.04,
          type: type,
        ),
      );
    }
    if (!_petalsController.isAnimating) {
      _petalsController.repeat();
    }
  }

  String _toDevanagariNumeral(int number) {
    const digits = ['०', '१', '२', '३', '४', '५', '६', '७', '८', '९'];
    return number
        .toString()
        .split('')
        .map((ch) => digits[int.parse(ch)])
        .join();
  }

  Future<void> _handleBack(BuildContext context) async {
    // 1. Immediately pause video playback
    try {
      _webController?.runJavaScript(
        'if (window.player && player.pauseVideo) { player.pauseVideo(); }',
      );
    } catch (_) {}

    // 2. Offer Nitya Aarti pin + reminder after the onboarding aarti or any
    //    completed aarti; it takes the place of the review prompt this time.
    var offeredPin = false;
    if (widget.fromOnboarding || _completionLogged) {
      offeredPin = await NityaPinSheet.maybeShow(
        context,
        ref,
        _aarti,
        fromOnboarding: widget.fromOnboarding,
        trigger: 'back',
      );
    }
    if (!context.mounted) return;

    // 3. Automatically prompt for review on Aarti back press if eligible
    final reviewService = ref.read(reviewServiceProvider);
    if (!offeredPin && reviewService.isEligibleForAartiExitPrompt()) {
      reviewService.markPromptShownThisSession();
      final localeCode = Localizations.localeOf(context).languageCode;
      await showDevotionalReviewDialog(
        context,
        reviewService: reviewService,
        localeCode: localeCode,
      );
    }

    // 4. Complete navigation pop
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  void _stopPlayerForPause() {
    if (_playerStopped || _webController == null) return;
    _playerStopped = true;
    try {
      _webController!.loadHtmlString(
        '<!DOCTYPE html><html><body style="background:#000;"></body></html>',
      );
    } catch (_) {}
  }

  Widget _buildPageUnavailable(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFBEBD2),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFBEBD2),
        foregroundColor: const Color(0xFF5D2E0C),
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'This page is unavailable\nयह पेज अभी उपलब्ध नहीं है',
            key: const Key('altar-page-unavailable'),
            textAlign: TextAlign.center,
            style: AppFonts.mukta(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF5D2E0C),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLyricsWithheld() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.lock_clock_rounded, size: 34, color: Color(0xFFFFD54F)),
        const SizedBox(height: 10),
        Text(
          'Lyrics unavailable\nबोल उपलब्ध नहीं हैं',
          key: const Key('altar-lyrics-unavailable'),
          textAlign: TextAlign.center,
          style: AppFonts.mukta(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFFFFF3E0),
          ),
        ),
        const SizedBox(height: 8),
        _reportLink(),
      ],
    );
  }

  Widget _reportLink() => CopyrightReportLink(
    pageId: songPageId(widget.aarti),
    songId: widget.aarti.id,
    videoId: widget.aarti.youtubeVideoId,
    pageTitle: widget.aarti.title,
    color: Colors.black,
  );

  @override
  Widget build(BuildContext context) {
    final rights = ref.watch(contentRightsProvider);
    if (rights.isPagePaused(songPageId(widget.aarti))) {
      _stopPlayerForPause();
      return _buildPageUnavailable(context);
    }
    if (!_aarti.hasPlayableMedia) _stopPlayerForPause();
    final locale = Localizations.localeOf(context).languageCode;
    final titleText = _aarti.localizedTitle(locale);
    // ignore: unused_local_variable
    final aboutText = _aarti.localizedAbout(locale);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBack(context);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFFBEBD2),
        body: Stack(
          children: [
            // 1. Full Temple Background
            Positioned.fill(
              child: Image.asset(
                'assets/aarti_screen/bg.webp',
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                cacheWidth: 720,
              ),
            ),

            // 2. Main Content inside SafeArea
            SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final availableHeight = constraints.maxHeight;
                      final videoMaxHeight = (availableHeight * 0.30).clamp(
                        150.0,
                        240.0,
                      );

                      return Column(
                        children: [
                          const SizedBox(height: 4),

                          // ── FIXED TOP SECTION ───────────────────────────────────
                          // Header Bar
                          _buildHeaderBar(context, titleText),

                          if (_aarti.hasPlayableMedia) ...[
                            const SizedBox(height: 6),

                            // Video Card
                            _buildVideoCard(maxHeight: videoMaxHeight),
                          ],

                          const SizedBox(height: 6),

                          // Pooja Controls Card (Compact, perfect background match)
                          _buildPoojaToolsCard(locale),

                          const SizedBox(height: 6),

                          // ── SCROLLABLE SECTION (manual scroll only) ─────────────
                          Expanded(
                            child: _aarti.lyrics.isEmpty
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        24,
                                        12,
                                        24,
                                        88,
                                      ),
                                      child: _aarti.lyricsWithheld
                                          ? _buildLyricsWithheld()
                                          : Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.menu_book_rounded,
                                            size: 36,
                                            color: Color(0xFFFFD54F),
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            switch (locale) {
                                              'hi' =>
                                                'लिखित पाठ अभी उपलब्ध नहीं है। ऊपर दिए गए प्लेयर से सुन सकते हैं।',
                                              'mr' =>
                                                'लिखित मजकूर अजून उपलब्ध नाही. तुम्ही वरील प्लेअरवरून ऐकू शकता.',
                                              _ =>
                                                'Written lyrics are not published yet. Listen using the player above.',
                                            },
                                            textAlign: TextAlign.center,
                                            style: AppFonts.mukta(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFFFFF3E0),
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          OutlinedButton.icon(
                                            key: const Key(
                                              'altar-request-lyrics-btn',
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(
                                                0xFFFFE082,
                                              ),
                                              side: const BorderSide(
                                                color: Color(0xFFFFD54F),
                                              ),
                                            ),
                                            onPressed: () =>
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        RequestDeityAartiScreen(
                                                          initialText: widget
                                                              .aarti
                                                              .localizedTitle(
                                                                locale,
                                                              ),
                                                          initialKind: widget
                                                                  .aarti
                                                                  .isAarti
                                                              ? DeityRequestKind
                                                                    .aarti
                                                              : DeityRequestKind
                                                                    .bhajan,
                                                          source:
                                                              'altar_empty_lyrics',
                                                        ),
                                                  ),
                                                ),
                                            icon: const Icon(
                                              Icons.playlist_add_rounded,
                                              size: 18,
                                            ),
                                            label: Text(
                                              switch (locale) {
                                                'hi' => 'पाठ जोड़ने का अनुरोध करें',
                                                'mr' => 'मजकूर जोडण्याची विनंती करा',
                                                _ => 'Request Written Lyrics',
                                              },
                                              style: AppFonts.mukta(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          _reportLink(),
                                        ],
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    physics: const BouncingScrollPhysics(),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      2,
                                      16,
                                      88,
                                    ),
                                    itemCount: _aarti.lyrics.length + 1,
                                    itemBuilder: (context, index) {
                                      if (index == _aarti.lyrics.length) {
                                        return _reportLink();
                                      }
                                      final stanza = _aarti.lyrics[index];
                                      return LyricCard(
                                        devanagari: stanza.devanagari,
                                        transliteration:
                                            stanza.transliteration,
                                        fontScale: _fontScale,
                                        stanzaNumber: _toDevanagariNumeral(
                                          index + 1,
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),

            // 3. Flower Petals Shower Particle Layer
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _PetalsPainter(
                      petals: _petals,
                      pushpaImage: _pushpaImage,
                      repaint: _petalsController,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header Bar ─────────────────────────────────────────────────────────────

  Widget _buildHeaderBar(BuildContext context, String titleText) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: 64,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Center Title & Om
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/aarti_screen/om.webp',
                  width: 120,
                  height: 48,
                  cacheWidth: 288,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 2),
                Image.asset(
                  'assets/decorations/horizontal_bar.webp',
                  width: 140,
                  height: 10,
                  cacheWidth: 336,
                  fit: BoxFit.contain,
                ),
              ],
            ),

            // Left Back Button
            Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                onTap: () => _handleBack(context),
                child: Image.asset(
                  'assets/aarti_screen/back_button.webp',
                  width: 60,
                  height: 60,
                  fit: BoxFit.contain,
                ),
              ),
            ),

            // Right Controls: Font Zoom (A±) and Daily Aarti Favorite (Heart)
            Align(
              alignment: Alignment.centerRight,
              child: Consumer(
                builder: (context, ref, _) {
                  final isFav = ref
                      .watch(aartiFavoritesProvider)
                      .contains(_aarti.id);
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Font Size Scaler Button
                      GestureDetector(
                        onTap: _cycleFontScale,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF8E8),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFDCA65D),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            _fontScaleIndex == 0
                                ? 'A'
                                : (_fontScaleIndex == 1 ? 'A+' : 'A++'),
                            style: AppFonts.mukta(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF7B1E1E),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Favorite / Nitya Aarti Toggle
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          ref
                              .read(aartiFavoritesProvider.notifier)
                              .toggle(_aarti.id);
                          if (!isFav) {
                            BackendService.trackEvent(
                              'nitya_pinned',
                              item: _aarti.id,
                              props: {'source': 'heart'},
                            );
                          }
                          ScaffoldMessenger.of(context).clearSnackBars();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                !isFav
                                    ? 'नित्य आरती मध्ये जोडले 🙏'
                                    : 'नित्य आरती मधून काढले',
                                style: AppFonts.mukta(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              duration: const Duration(milliseconds: 900),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF8E8),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFDCA65D),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            isFav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            color: isFav
                                ? const Color(0xFFE53935)
                                : const Color(0xFF7B1E1E),
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Video Card ─────────────────────────────────────────────────────────────

  Widget _buildVideoCard({double? maxHeight}) {
    return Center(
      key: const Key('altar-video-card'),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxHeight ?? 240),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFDCA65D), width: 1.8),
            boxShadow: const [
              BoxShadow(
                color: Color(0x332E1104),
                blurRadius: 14,
                spreadRadius: 1,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                children: [
                  if (kIsWeb)
                    buildYoutubeWebIframe(
                      videoId: _activeVideoId,
                      autoplay: widget.autoplay,
                      showFullscreen: false,
                      enableJsApi: true,
                    )
                  else if (_webController != null)
                    _buildWebViewWidget()
                  else
                    const SizedBox.shrink(),
                  if (!kIsWeb && _isLoading)
                    Container(
                      color: Colors.black,
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: Color(0xFFE9B170),
                        ),
                      ),
                    ),
                  /* Unmute hint disabled: the video now autoplays unmuted.
                  if (!kIsWeb && _showUnmuteHint && !_isLoading)
                    Positioned(
                      top: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: GestureDetector(
                          onTap: _unmuteFromUserTap,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE9B170).withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(28),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black26,
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.volume_up_rounded,
                                  color: Color(0xFF2E1104),
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Tap video to unmute',
                                  style: AppFonts.inter(
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF2E1104),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  */
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWebViewWidget() {
    final controller = _webController!;
    if (controller.platform is AndroidWebViewController) {
      final params = AndroidWebViewWidgetCreationParams(
        controller: controller.platform as AndroidWebViewController,
        // Hybrid composition is more stable on some Android 8/9/11 devices.
        displayWithHybridComposition: true,
      );
      return WebViewWidget.fromPlatformCreationParams(
        key: ValueKey('yt_$_activeVideoId'),
        params: params,
      );
    }
    return WebViewWidget(
      key: ValueKey('yt_$_activeVideoId'),
      controller: controller,
    );
  }

  // ── Pooja Tools Card ───────────────────────────────────────────────────────

  Widget _buildPoojaToolsCard(String locale) {
    // ignore: unused_local_variable
    final awakeLabel = locale == 'mr'
        ? 'स्क्रीन चालू ठेवा'
        : 'स्क्रीन चालू रखें';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage(
                'assets/aarti_screen/ghanti_card_container_bg.webp',
              ),
              fit: BoxFit.fill,
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x182E1104),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 4 Pooja Tools
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildToolItem(
                    label: 'पूजा घंटी',
                    onTap: _onGhantiTap,
                    iconWidget: AnimatedBuilder(
                      animation: _bellController,
                      builder: (context, child) {
                        final angle =
                            math.sin(_bellController.value * 6 * math.pi) *
                            (1.0 - _bellController.value) *
                            0.22;
                        return Transform.rotate(angle: angle, child: child);
                      },
                      child: Image.asset(
                        'assets/aarti_screen/ghanti.webp',
                        width: 30,
                        height: 30,
                        cacheWidth: 96,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  _buildToolItem(
                    label: 'शंख',
                    onTap: _onShankhTap,
                    iconWidget: AnimatedBuilder(
                      animation: _shankhController,
                      builder: (context, child) {
                        final scale =
                            1.0 +
                            math.sin(_shankhController.value * math.pi) * 0.08;
                        return Transform.scale(scale: scale, child: child);
                      },
                      child: Image.asset(
                        'assets/aarti_screen/shankh.webp',
                        width: 28,
                        height: 28,
                        cacheWidth: 96,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  _buildToolItem(
                    label: 'दीपक',
                    onTap: _onDeepakTap,
                    iconWidget: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _deepakController,
                        builder: (context, child) {
                          if (!_isDeepakLit) return child!;
                          final glow =
                              0.72 +
                              0.28 * math.sin(_deepakController.value * math.pi);
                          return Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFFB300,
                                  ).withValues(alpha: 0.75 * glow),
                                  blurRadius: 18 * glow,
                                  spreadRadius: 4 * glow,
                                ),
                                BoxShadow(
                                  color: const Color(
                                    0xFFFF6D00,
                                  ).withValues(alpha: 0.55 * glow),
                                  blurRadius: 8 * glow,
                                  spreadRadius: 2 * glow,
                                ),
                                BoxShadow(
                                  color: const Color(
                                    0xFFFFF9C4,
                                  ).withValues(alpha: 0.85 * glow),
                                  blurRadius: 3,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: child,
                          );
                        },
                        child: Image.asset(
                          'assets/aarti_screen/deepak.webp',
                          width: 28,
                          height: 28,
                          cacheWidth: 96,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  _buildToolItem(
                    label: 'पुष्प',
                    onTap: _onPushpaTap,
                    iconWidget: Image.asset(
                      'assets/aarti_screen/pushpa.webp',
                      width: 28,
                      height: 28,
                      cacheWidth: 96,
                      fit: BoxFit.contain,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolItem({
    required String label,
    required VoidCallback onTap,
    required Widget iconWidget,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Circular Flower Badge with Icon
          SizedBox(
            width: 68,
            height: 68,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Image.asset(
                  'assets/aarti_screen/icons_bg.webp',
                  width: 68,
                  height: 68,
                  cacheWidth: 168,
                  fit: BoxFit.contain,
                ),
                iconWidget,
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppFonts.notoSansDevanagari(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF9B0B08),
            ),
          ),
        ],
      ),
    );
  }

  // ── About this Aarti Card ──────────────────────────────────────────────────

  // ignore: unused_element
  Widget _buildAboutAartiCard(String aboutText) {
    return GestureDetector(
      onTap: () {
        // Show full description dialog on tap if user wants to read more
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFFFDF3E1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Color(0xFFD9A052), width: 1.5),
            ),
            title: Row(
              children: [
                Image.asset(
                  'assets/aarti_screen/book.webp',
                  width: 32,
                  height: 32,
                  cacheWidth: 96,
                ),
                const SizedBox(width: 8),
                Text(
                  'About this Aarti',
                  style: AppFonts.cormorantGaramond(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF9B0B08),
                  ),
                ),
              ],
            ),
            content: Text(
              aboutText,
              style: AppFonts.notoSansDevanagari(
                fontSize: 15,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF5C2C0A),
                height: 1.5,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'OK',
                  style: AppFonts.notoSansDevanagari(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF9B0B08),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage(
              'assets/aarti_screen/about_this_aarti_card_bg.webp',
            ),
            fit: BoxFit.fill,
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x182E1104),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Image.asset(
                  'assets/aarti_screen/book.webp',
                  width: 28,
                  height: 28,
                  cacheWidth: 84,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'About this Aarti',
                    style: AppFonts.cormorantGaramond(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF9B0B08),
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  color: Color(0xFF9B0B08),
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              aboutText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.notoSansDevanagari(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: const Color(0xFF6E6257),
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Lyrics Header ──────────────────────────────────────────────────────────

  // ignore: unused_element
  Widget _buildLyricsHeader() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/aarti_screen/book.webp',
              width: 20,
              height: 20,
              cacheWidth: 64,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 6),
            Text(
              'Lyrics',
              style: AppFonts.cormorantGaramond(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF9B0B08),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Image.asset(
          'assets/decorations/horizontal_bar.webp',
          width: 120,
          height: 10,
          cacheWidth: 288,
          fit: BoxFit.contain,
        ),
      ],
    );
  }
}

// ── Diverse Realistic Flower Types ───────────────────────────────────────────

enum FlowerType {
  blossom, // Sacred whole red/gold pushpa blossom
  marigoldFlower, // Full golden genda blossom
  rosePetal, // Velvety red rose petal
  marigoldPetal, // Saffron/gold marigold petal
  jasmineBud, // Ivory white mogra flower
}

class _FlowerParticle {
  double x;
  double y;
  final double size;
  final double speedY;
  final double swingSpeed;
  final double swingAmplitude;
  double rotation;
  final double rotationSpeed;
  double flipProgress;
  final double flipSpeed;
  final FlowerType type;
  double swingProgress = 0;

  _FlowerParticle({
    required this.x,
    required this.y,
    required this.size,
    required this.speedY,
    required this.swingSpeed,
    required this.swingAmplitude,
    required this.rotation,
    required this.rotationSpeed,
    required this.flipProgress,
    required this.flipSpeed,
    required this.type,
  });

  void update() {
    y += speedY;
    swingProgress += swingSpeed;
    x += math.sin(swingProgress) * swingAmplitude * 0.08;
    rotation += rotationSpeed;
    flipProgress += flipSpeed;
  }
}

// ── Realistic Flower Shower Custom Painter ───────────────────────────────────

class _PetalsPainter extends CustomPainter {
  final List<_FlowerParticle> petals;
  final ui.Image? pushpaImage;

  _PetalsPainter({required this.petals, this.pushpaImage, super.repaint});

  @override
  void paint(Canvas canvas, Size size) {
    for (var p in petals) {
      if (p.y < -0.1 || p.y > 1.15) continue;

      final px = p.x * size.width;
      final py = p.y * size.height;

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.rotation);

      switch (p.type) {
        case FlowerType.blossom:
          _drawPushpaBlossom(canvas, p);
          break;
        case FlowerType.marigoldFlower:
          _drawMarigoldFlower(canvas, p);
          break;
        case FlowerType.rosePetal:
          _drawRosePetal(canvas, p);
          break;
        case FlowerType.marigoldPetal:
          _drawMarigoldPetal(canvas, p);
          break;
        case FlowerType.jasmineBud:
          _drawJasmineFlower(canvas, p);
          break;
      }

      canvas.restore();
    }
  }

  void _drawPushpaBlossom(Canvas canvas, _FlowerParticle p) {
    final flipScale = math.cos(p.flipProgress).abs().clamp(0.25, 1.0);
    canvas.scale(flipScale, 1.0);

    if (pushpaImage != null) {
      final src = Rect.fromLTWH(
        0,
        0,
        pushpaImage!.width.toDouble(),
        pushpaImage!.height.toDouble(),
      );
      final dst = Rect.fromCenter(
        center: Offset.zero,
        width: p.size,
        height: p.size,
      );
      canvas.drawImageRect(pushpaImage!, src, dst, Paint());
    } else {
      // Fallback layered blossom
      final r = p.size * 0.45;
      final paint = Paint()..color = const Color(0xFFD32F2F);
      canvas.drawCircle(Offset.zero, r, paint);
    }
  }

  void _drawMarigoldFlower(Canvas canvas, _FlowerParticle p) {
    final r = p.size * 0.5;
    final flipScale = math.cos(p.flipProgress).abs().clamp(0.35, 1.0);
    canvas.scale(flipScale, 1.0);

    // Outer golden petal layer (12 petals)
    final outerPaint = Paint()..color = const Color(0xFFFFB300);
    for (int i = 0; i < 12; i++) {
      final angle = i * (2 * math.pi / 12);
      canvas.save();
      canvas.translate(math.cos(angle) * r * 0.55, math.sin(angle) * r * 0.55);
      canvas.drawCircle(Offset.zero, r * 0.40, outerPaint);
      canvas.restore();
    }

    // Middle saffron petal layer (8 petals)
    final midPaint = Paint()..color = const Color(0xFFFF8F00);
    for (int i = 0; i < 8; i++) {
      final angle = i * (2 * math.pi / 8) + 0.25;
      canvas.save();
      canvas.translate(math.cos(angle) * r * 0.32, math.sin(angle) * r * 0.32);
      canvas.drawCircle(Offset.zero, r * 0.34, midPaint);
      canvas.restore();
    }

    // Center rich core
    final centerPaint = Paint()..color = const Color(0xFFE65100);
    canvas.drawCircle(Offset.zero, r * 0.26, centerPaint);

    final dotPaint = Paint()..color = const Color(0xFFBF360C);
    canvas.drawCircle(Offset.zero, r * 0.12, dotPaint);
  }

  void _drawRosePetal(Canvas canvas, _FlowerParticle p) {
    final flipScale = math.cos(p.flipProgress).clamp(-1.0, 1.0);
    canvas.scale(flipScale, 1.0);

    final halfW = p.size * 0.42;
    final halfH = p.size * 0.65;

    final path = Path()
      ..moveTo(0, -halfH)
      ..cubicTo(halfW * 1.15, -halfH * 0.4, halfW * 0.9, halfH * 0.5, 0, halfH)
      ..cubicTo(
        -halfW * 0.9,
        halfH * 0.5,
        -halfW * 1.15,
        -halfH * 0.4,
        0,
        -halfH,
      )
      ..close();

    final gradient = ui.Gradient.radial(
      Offset(0, -halfH * 0.2),
      halfH * 1.1,
      const [Color(0xFFE53935), Color(0xFFB71C1C), Color(0xFF880E4F)],
      [0.0, 0.65, 1.0],
    );

    final paint = Paint()..shader = gradient;
    canvas.drawPath(path, paint);

    // Subtle satin highlight sheen
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawPath(path, highlightPaint);
  }

  void _drawMarigoldPetal(Canvas canvas, _FlowerParticle p) {
    final flipScale = math.cos(p.flipProgress).clamp(-1.0, 1.0);
    canvas.scale(1.0, flipScale);

    final w = p.size * 0.32;
    final h = p.size * 0.70;

    final path = Path()
      ..moveTo(0, -h * 0.5)
      ..lineTo(w * 0.45, -h * 0.42)
      ..lineTo(w * 0.5, -h * 0.32)
      ..quadraticBezierTo(w * 0.7, 0, 0, h * 0.5)
      ..quadraticBezierTo(-w * 0.7, 0, -w * 0.5, -h * 0.32)
      ..lineTo(-w * 0.45, -h * 0.42)
      ..close();

    final gradient = ui.Gradient.linear(
      Offset(0, h * 0.5),
      Offset(0, -h * 0.5),
      const [Color(0xFFE65100), Color(0xFFFF9800), Color(0xFFFFEB3B)],
      [0.0, 0.45, 1.0],
    );

    final paint = Paint()..shader = gradient;
    canvas.drawPath(path, paint);
  }

  void _drawJasmineFlower(Canvas canvas, _FlowerParticle p) {
    final r = p.size * 0.45;
    final flipScale = math.cos(p.flipProgress).abs().clamp(0.35, 1.0);
    canvas.scale(flipScale, 1.0);

    final petalPaint = Paint()..color = const Color(0xFFFFFDE7);
    for (int i = 0; i < 5; i++) {
      final angle = i * (2 * math.pi / 5);
      canvas.save();
      canvas.translate(math.cos(angle) * r * 0.5, math.sin(angle) * r * 0.5);
      final petalPath = Path()
        ..moveTo(0, -r * 0.45)
        ..quadraticBezierTo(r * 0.25, 0, 0, r * 0.45)
        ..quadraticBezierTo(-r * 0.25, 0, 0, -r * 0.45)
        ..close();
      canvas.drawPath(petalPath, petalPaint);
      canvas.restore();
    }

    // Soft green center
    final centerPaint = Paint()..color = const Color(0xFFAED581);
    canvas.drawCircle(Offset.zero, r * 0.22, centerPaint);

    final dotPaint = Paint()..color = const Color(0xFFFFF59D);
    canvas.drawCircle(Offset.zero, r * 0.10, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _PetalsPainter oldDelegate) =>
      oldDelegate.pushpaImage != pushpaImage || oldDelegate.petals != petals;
}
