import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/rights/content_rights_policy.dart';
import '../../services/backend_service.dart';
import '../../services/content_rights_service.dart';

typedef RightsPolicyLoader = Future<ContentRightsPolicy> Function();
typedef RightsPolicyFetcher = Future<ContentRightsPolicy?> Function();
typedef RightsCacheScrubber = Future<void> Function(ContentRightsPolicy);

/// The 29 unverified/oral-folk/short-intro song pages controlled by the `/admin`
/// toggle. Default-ON until the backend returns an explicit policy decision.
const Set<String> kDefaultHeldLyricsPages = {
  'song:khatushyam_aarti_02',
  'song:mahakal_aarti_01',
  'song:mahakal_aarti_02',
  'song:mahakal_aarti_05',
  'song:swami_samarth_swami_raja_aarti',
  'song:guj_ashapura_mata_ashapura_aarti',
  'song:guj_mahudi_ghantakarna_mahavir_ghantakarna_chalisa',
  'song:rj_salasar_balaji_0FrdS21iQa8',
  'song:rj_brahma_ji_NIV3Zy16Ffw',
  'song:rj_brahma_ji_irvls6Fhczw',
  'song:rj_jeen_mata_vOJVCT5U3dg',
  'song:rj_kaila_devi_Sf4ZRZiIWOQ',
  'song:rj_ashapura_mata_i212quHc20Y',
  'song:rj_gogaji_R_HytySSO7g',
  'song:rj_pabuji_BvuqFmLmFBU',
  'song:rj_ramdevji_zJspgM2fWCc',
  'song:rj_ramdevji_v_iqaLhRkUM',
  'song:rj_rani_sati_dadi_X_vvNRPms88',
  'song:uk_kedarnath_L_t1V35G_HY',
  'song:uk_yamunotri_T9qBYe0kF9k',
  'song:uk_yamunotri_Qi23pxtWc1A',
  'song:uk_narsingh_devta_2TWYZumGZcA',
  'song:shiv_kailasho_ke_vasi_plio',
  'song:karma_mata_aarti_1',
  'song:karma_mata_aarti_2',
  'song:krishna_main_aarti_teri_gaun',
  'song:karma_mata_jeevan_katha',
  'song:vishnu_anant_chaturdashi_katha_mr',
  'song:vishnu_anant_chaturdashi_katha_hi',
};

const ContentRightsPolicy kDefaultUnverifiedHoldPolicy = ContentRightsPolicy(
  version: 'default-held-v1',
  heldLyricsPages: kDefaultHeldLyricsPages,
);

/// Current copyright policy for the app. Starts from the cached copy, then
/// refetches on launch, on resume, every `refreshAfterSeconds`, and (after a
/// failed fetch) with backoff until the device is back online, so offline
/// copies are rechecked on reconnect.
class ContentRightsNotifier extends StateNotifier<ContentRightsPolicy>
    with WidgetsBindingObserver {
  ContentRightsNotifier({
    RightsPolicyLoader? loadCached,
    RightsPolicyFetcher? fetch,
    RightsCacheScrubber? scrubCache,
    ContentRightsPolicy? fallbackPolicy,
    bool? scheduleRefreshes,
  }) : _loadCached = loadCached ?? ContentRightsService.loadCached,
       _fetch = fetch ?? (() => ContentRightsService.fetch()),
       _scrubCache = scrubCache ?? BackendService.scrubCachedRemoteCatalog,
       _fallbackPolicy = fallbackPolicy,
       _schedule = scheduleRefreshes ?? !BackendService.networkCallsDisabled,
       super(fallbackPolicy ?? ContentRightsPolicy.empty) {
    try {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    } catch (_) {}
    unawaited(_init());
  }

  final RightsPolicyLoader _loadCached;
  final RightsPolicyFetcher _fetch;
  final RightsCacheScrubber _scrubCache;
  final ContentRightsPolicy? _fallbackPolicy;
  final bool _schedule;
  bool _observing = false;
  Timer? _timer;
  int _failures = 0;
  Future<void>? _inFlight;

  static const _minRetry = Duration(seconds: 30);
  static const _maxRetry = Duration(minutes: 15);

  Future<void> _init() async {
    try {
      final cached = await _loadCached();
      if (mounted) {
        if (_fallbackPolicy == null) {
          if (state.version.isEmpty) state = cached;
        } else if (cached.version.isNotEmpty &&
            state.version == _fallbackPolicy.version) {
          state = cached;
        }
      }
    } catch (_) {}
    await refresh();
  }

  Future<void> refresh() => _inFlight ??= _refresh().whenComplete(() {
    _inFlight = null;
  });

  Future<void> _refresh() async {
    ContentRightsPolicy? fresh;
    try {
      fresh = await _fetch();
    } catch (_) {}
    if (!mounted) return;
    if (fresh == null) {
      _failures++;
      _scheduleNext(_backoff());
      return;
    }
    _failures = 0;
    if (fresh.version != state.version ||
        fresh.enforcement != state.enforcement) {
      state = fresh;
    }
    try {
      await _scrubCache(fresh);
    } catch (_) {}
    _scheduleNext(Duration(seconds: fresh.refreshAfterSeconds));
  }

  Duration _backoff() {
    final seconds = _minRetry.inSeconds * math.pow(2, _failures - 1);
    return Duration(seconds: math.min(seconds.toInt(), _maxRetry.inSeconds));
  }

  void _scheduleNext(Duration delay) {
    if (!_schedule) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(refresh()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final contentRightsProvider =
    StateNotifierProvider<ContentRightsNotifier, ContentRightsPolicy>(
      (ref) => ContentRightsNotifier(),
    );
