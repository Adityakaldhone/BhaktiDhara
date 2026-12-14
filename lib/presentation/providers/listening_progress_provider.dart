import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/listening_progress_repository.dart';

final listeningProgressRepositoryProvider = Provider<ListeningProgressRepository>(
  (ref) => ListeningProgressRepository(),
);

/// The last unfinished aarti and where it stopped; null when there is none.
class ListeningProgressNotifier extends StateNotifier<ListeningProgress?> {
  ListeningProgressNotifier(this._repo) : super(null) {
    _load();
  }

  final ListeningProgressRepository _repo;
  bool _touched = false;

  Future<void> _load() async {
    final saved = await _repo.load();
    // A position recorded while loading is newer than the stored one.
    if (mounted && !_touched) state = saved;
  }

  /// Called every few seconds while a video plays, and when it pauses.
  Future<void> record({
    required String aartiId,
    required String videoId,
    required int positionSec,
    required int durationSec,
    DateTime? now,
  }) async {
    if (aartiId.isEmpty || videoId.isEmpty || positionSec < 0) return;
    _touched = true;
    final next = ListeningProgress(
      aartiId: aartiId,
      videoId: videoId,
      positionSec: positionSec,
      durationSec: durationSec,
      updatedAt: now ?? DateTime.now(),
    );
    state = next;
    await _repo.save(next);
  }

  /// The aarti played to the end: nothing left to continue.
  Future<void> finished(String aartiId) async {
    final current = state ?? await _repo.load();
    if (current == null || current.aartiId != aartiId) return;
    _touched = true;
    state = null;
    await _repo.clear();
  }
}

final listeningProgressProvider =
    StateNotifierProvider<ListeningProgressNotifier, ListeningProgress?>(
      (ref) => ListeningProgressNotifier(ref.watch(listeningProgressRepositoryProvider)),
    );
