import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/remote_devotional_catalog.dart';
import '../../domain/rights/content_rights_policy.dart';
import '../../services/backend_service.dart';
import 'content_rights_provider.dart';

typedef CatalogLoader = Future<RemoteDevotionalCatalog> Function();

/// Server-published aartis + deities: emits disk cache immediately, refreshes
/// in the background, coalesces overlapping refreshes, and keeps the last
/// valid snapshot on failure or malformed responses.
class RemoteCatalogNotifier extends StateNotifier<RemoteDevotionalCatalog>
    with WidgetsBindingObserver {
  RemoteCatalogNotifier({
    RemoteDevotionalCatalog? initialState,
    CatalogLoader? loadCached,
    CatalogLoader? fetchRemote,
    bool? observeLifecycle,
  }) : _loadCached = loadCached ?? BackendService.loadCachedRemoteCatalog,
       _fetchRemote = fetchRemote ?? BackendService.fetchRemoteCatalog,
       super(initialState ?? BackendService.remoteCatalog) {
    if (observeLifecycle ?? !BackendService.networkCallsDisabled) {
      try {
        WidgetsBinding.instance.addObserver(this);
        _observing = true;
      } catch (_) {}
    }
    unawaited(_init());
  }

  final CatalogLoader _loadCached;
  final CatalogLoader _fetchRemote;
  bool _observing = false;
  Future<void>? _refreshInFlight;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  @override
  void dispose() {
    if (_observing) WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final cached = await _loadCached();
      if (mounted && _catalogChanged(state, cached)) {
        state = cached;
      }
    } catch (_) {}
    await refresh();
  }

  Future<void> refresh() {
    if (_refreshInFlight != null) return _refreshInFlight!;
    final future = () async {
      try {
        final fresh = await _fetchRemote();
        if (mounted && _catalogChanged(state, fresh)) {
          state = fresh;
        }
      } catch (_) {
        // Keep last valid snapshot on error or timeout.
      }
    }();
    _refreshInFlight = future;
    return future.whenComplete(() {
      if (identical(_refreshInFlight, future)) {
        _refreshInFlight = null;
      }
    });
  }

  static bool _catalogChanged(
    RemoteDevotionalCatalog prev,
    RemoteDevotionalCatalog next,
  ) {
    if (identical(prev, next)) return false;
    if (prev.version != next.version ||
        prev.aartis.length != next.aartis.length ||
        prev.deities.length != next.deities.length ||
        prev.aartiSort.length != next.aartiSort.length ||
        prev.deitySort.length != next.deitySort.length) {
      return true;
    }
    for (var i = 0; i < prev.aartis.length; i++) {
      final a = prev.aartis[i];
      final b = next.aartis[i];
      if (a.id != b.id ||
          a.sortOrder != b.sortOrder ||
          a.lyricsWithheld != b.lyricsWithheld ||
          a.videoWithheld != b.videoWithheld ||
          a.youtubeVideoId != b.youtubeVideoId ||
          a.backupVideoIds.join('\n') != b.backupVideoIds.join('\n') ||
          _lyricStamp(a) != _lyricStamp(b)) {
        return true;
      }
    }
    for (var i = 0; i < prev.deities.length; i++) {
      if (prev.deities[i].key != next.deities[i].key ||
          prev.deities[i].sortOrder != next.deities[i].sortOrder ||
          prev.deities[i].imageUrl != next.deities[i].imageUrl) {
        return true;
      }
    }
    return false;
  }
}

String _lyricStamp(AartiItem item) => [
  for (final stanza in item.lyrics) '${stanza.devanagari}\n${stanza.transliteration}',
].join('\u0001');

final remoteCatalogProvider =
    StateNotifierProvider<RemoteCatalogNotifier, RemoteDevotionalCatalog>((
      ref,
    ) {
      final notifier = RemoteCatalogNotifier();
      ref.listen<ContentRightsPolicy>(contentRightsProvider, (prev, next) {
        if (prev != null &&
            next.version.isNotEmpty &&
            prev.version != next.version) {
          unawaited(notifier.refresh());
        }
      });
      return notifier;
    });
