import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/remote_devotional_catalog.dart';
import '../../services/backend_service.dart';

typedef CatalogLoader = Future<RemoteDevotionalCatalog> Function();

/// Server-published aartis + deities: emits disk cache immediately, refreshes
/// in the background, coalesces overlapping refreshes, and keeps the last
/// valid snapshot on failure or malformed responses.
class RemoteCatalogNotifier extends StateNotifier<RemoteDevotionalCatalog> {
  RemoteCatalogNotifier({
    RemoteDevotionalCatalog? initialState,
    CatalogLoader? loadCached,
    CatalogLoader? fetchRemote,
  }) : _loadCached = loadCached ?? BackendService.loadCachedRemoteCatalog,
       _fetchRemote = fetchRemote ?? BackendService.fetchRemoteCatalog,
       super(initialState ?? BackendService.remoteCatalog) {
    unawaited(_init());
  }

  final CatalogLoader _loadCached;
  final CatalogLoader _fetchRemote;
  Future<void>? _refreshInFlight;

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
      if (prev.aartis[i].id != next.aartis[i].id ||
          prev.aartis[i].sortOrder != next.aartis[i].sortOrder) {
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

final remoteCatalogProvider =
    StateNotifierProvider<RemoteCatalogNotifier, RemoteDevotionalCatalog>(
      (ref) => RemoteCatalogNotifier(),
    );
