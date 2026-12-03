import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/theme/theme.dart';
import '../../services/admob_service.dart';
import '../../services/app_open_ad_service.dart';
import '../../services/rewarded_interstitial_ad_service.dart';
import '../providers/ads_provider.dart';

/// Banner ad widget that waits for AdMob SDK initialization, avoids loading
/// underneath a full-screen App Open ad, retries transient load failures, and
/// collapses to zero size for VIP users or while loading.
class AppBannerAd extends ConsumerStatefulWidget {
  const AppBannerAd({
    super.key,
    required this.adUnitId,
    this.safeArea = true,
    this.adaptive = false,
    this.initialDelay = Duration.zero,
  });

  final String adUnitId;
  final bool safeArea;
  final bool adaptive;
  final Duration initialDelay;

  @override
  ConsumerState<AppBannerAd> createState() => _AppBannerAdState();
}

class _AppBannerAdState extends ConsumerState<AppBannerAd>
    with WidgetsBindingObserver {
  static const _retryDelays = [
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
  ];

  static final bool _isFlutterTest = () {
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }();

  BannerAd? _ad;
  bool _loaded = false;
  bool _loading = false;
  int _loadToken = 0;
  int _retryAttempt = 0;
  Timer? _retryTimer;
  Timer? _initialDelayTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppOpenAdService.instance.isShowingNotifier.addListener(_onFullScreenAdChanged);
    RewardedInterstitialAdService.instance.isShowingNotifier.addListener(_onFullScreenAdChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.initialDelay > Duration.zero && !AdMobService.instance.isInitialized) {
        _initialDelayTimer = Timer(widget.initialDelay, () {
          if (mounted) _scheduleLoad();
        });
      } else {
        _scheduleLoad();
      }
    });
  }

  @override
  void didUpdateWidget(covariant AppBannerAd oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adUnitId != widget.adUnitId ||
        oldWidget.adaptive != widget.adaptive) {
      _disposeAd();
      _retryAttempt = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scheduleLoad();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        _ad == null &&
        !_loading &&
        ref.read(showAdsProvider)) {
      _retryAttempt = 0;
      _scheduleLoad();
    }
  }

  void _onFullScreenAdChanged() {
    if (!AppOpenAdService.instance.isShowing &&
        !RewardedInterstitialAdService.instance.isShowing &&
        mounted &&
        _ad == null &&
        !_loading &&
        ref.read(showAdsProvider)) {
      _scheduleLoad();
    }
  }

  void _scheduleLoad() {
    if (kIsWeb || _isFlutterTest || !mounted || _loading || _ad != null) return;
    if (!ref.read(showAdsProvider)) return;
    if (AppOpenAdService.instance.isShowing ||
        RewardedInterstitialAdService.instance.isShowing) {
      return;
    }
    unawaited(_loadBanner());
  }

  Future<void> _loadBanner() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    _initialDelayTimer?.cancel();
    _initialDelayTimer = null;
    final token = ++_loadToken;
    _loading = true;

    await AdMobService.instance.ensureInitialized();
    if (token != _loadToken ||
        !mounted ||
        !ref.read(showAdsProvider) ||
        AppOpenAdService.instance.isShowing ||
        RewardedInterstitialAdService.instance.isShowing ||
        _ad != null) {
      if (token == _loadToken) _loading = false;
      return;
    }

    AdSize size = AdSize.banner;
    if (widget.adaptive) {
      final width = MediaQuery.sizeOf(context).width.truncate();
      if (width > 0) {
        try {
          final adaptiveSize =
              await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
          if (adaptiveSize != null) {
            size = adaptiveSize;
          }
        } catch (e) {
          debugPrint('Adaptive banner size lookup failed: $e');
        }
      }
      if (token != _loadToken ||
          !mounted ||
          !ref.read(showAdsProvider) ||
          AppOpenAdService.instance.isShowing ||
          RewardedInterstitialAdService.instance.isShowing ||
          _ad != null) {
        if (token == _loadToken) _loading = false;
        return;
      }
    }

    try {
      late final BannerAd banner;
      banner = BannerAd(
        adUnitId: widget.adUnitId,
        request: const AdRequest(),
        size: size,
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (token != _loadToken || !mounted || !ref.read(showAdsProvider)) {
              ad.dispose();
              if (identical(_ad, ad)) _ad = null;
              if (token == _loadToken) _loading = false;
              return;
            }
            setState(() {
              _loaded = true;
              _loading = false;
              _retryAttempt = 0;
            });
          },
          onAdFailedToLoad: (ad, error) {
            debugPrint(
              'BannerAd(${widget.adUnitId}) failed to load: ${error.message}',
            );
            ad.dispose();
            if (identical(_ad, ad)) _ad = null;
            if (token == _loadToken) _loading = false;
            if (token == _loadToken && mounted) {
              setState(() => _loaded = false);
              _scheduleRetry();
            }
          },
          onPaidEvent: AnalyticsService.onPaidEvent('banner'),
        ),
      );
      _ad = banner;
      await banner.load();
    } catch (e) {
      debugPrint('BannerAd(${widget.adUnitId}) load threw: $e');
      if (token == _loadToken) {
        _ad = null;
        _loading = false;
        if (mounted) _scheduleRetry();
      }
    }
  }

  void _scheduleRetry() {
    if (!mounted ||
        _retryAttempt >= _retryDelays.length ||
        !ref.read(showAdsProvider)) {
      return;
    }
    final delay = _retryDelays[_retryAttempt++];
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () {
      if (mounted) _scheduleLoad();
    });
  }

  void _disposeAd() {
    _loadToken++;
    _retryTimer?.cancel();
    _retryTimer = null;
    _initialDelayTimer?.cancel();
    _initialDelayTimer = null;
    _ad?.dispose();
    _ad = null;
    _loaded = false;
    _loading = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppOpenAdService.instance.isShowingNotifier.removeListener(_onFullScreenAdChanged);
    RewardedInterstitialAdService.instance.isShowingNotifier.removeListener(_onFullScreenAdChanged);
    _disposeAd();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(showAdsProvider, (prev, next) {
      if (!next) {
        if (mounted) setState(_disposeAd);
      } else if (_ad == null && !_loading) {
        _retryAttempt = 0;
        _scheduleLoad();
      }
    });

    final ad = _ad;
    final showAds = ref.watch(showAdsProvider);
    if (!_loaded || ad == null || !showAds) {
      return const SizedBox.shrink();
    }
    final banner = Container(
      color: MandirTheme.backgroundCream,
      alignment: Alignment.center,
      width: double.infinity,
      height: ad.size.height.toDouble(),
      child: SizedBox(
        width: ad.size.width.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
    if (!widget.safeArea) return banner;
    return SafeArea(top: false, child: banner);
  }
}
