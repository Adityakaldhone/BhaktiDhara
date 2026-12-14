import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Where the devotee stopped in the last aarti / mantra they played.
class ListeningProgress {
  final String aartiId;
  final String videoId;
  final int positionSec;
  final int durationSec;
  final DateTime updatedAt;

  const ListeningProgress({
    required this.aartiId,
    required this.videoId,
    required this.positionSec,
    required this.durationSec,
    required this.updatedAt,
  });

  /// Worth offering: started properly, not nearly finished, and recent.
  bool isResumableAt(DateTime now) =>
      positionSec >= minPlayedSec &&
      (durationSec <= 0 || durationSec - positionSec >= nearEndSec) &&
      now.difference(updatedAt) <= maxAge;

  static const minPlayedSec = 10;
  static const nearEndSec = 20;
  static const maxAge = Duration(days: 14);

  Map<String, Object> toJson() => {
    'aartiId': aartiId,
    'videoId': videoId,
    'positionSec': positionSec,
    'durationSec': durationSec,
    'updatedAt': updatedAt.millisecondsSinceEpoch,
  };

  static ListeningProgress? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['aartiId'];
    final video = json['videoId'];
    final pos = json['positionSec'];
    final dur = json['durationSec'];
    final at = json['updatedAt'];
    if (id is! String || id.isEmpty || video is! String || pos is! int || dur is! int || at is! int) {
      return null;
    }
    return ListeningProgress(
      aartiId: id,
      videoId: video,
      positionSec: pos,
      durationSec: dur,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// Keeps only the most recent unfinished track, like a "continue" shelf.
class ListeningProgressRepository {
  static const key = 'listening_progress_v1';

  Future<ListeningProgress?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null) return null;
      return ListeningProgress.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(ListeningProgress progress) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, jsonEncode(progress.toJson()));
    } catch (_) {}
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    } catch (_) {}
  }
}
