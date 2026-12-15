import 'package:clarity_flutter/clarity_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../device_tier.dart';

class ClarityService {
  /// Whether this phone records Clarity sessions.
  ///
  /// Session replay copies every image on screen into bytes, runs three
  /// background isolates and injects scripts into WebViews. On 32-bit
  /// processes and low-memory phones that work is behind native crashes
  /// (image encoding, GPU texture allocation, WebView) and isolate lock
  /// ANRs, so those phones skip it.
  static bool get enabled => DeviceTier.current.canRecordSessions;

  static void setUserId(String userId) {
    if (!enabled) return;
    Clarity.setCustomUserId(userId);
  }

  /// Applies the admin's `session_replay` switch: pauses recording when the
  /// server turns it off, without needing an app update.
  static void setRemoteEnabled(bool on) {
    if (!enabled) return;
    try {
      if (on && Clarity.isPaused()) {
        Clarity.resume();
      } else if (!on && !Clarity.isPaused()) {
        Clarity.pause();
      }
    } catch (_) {}
  }

  static Widget wrapWithClarity({required Widget child, required String projectId}) {
    if (!enabled) return child;
    return ClarityWidget(
      clarityConfig: ClarityConfig(
        projectId: projectId,
        logLevel: kDebugMode ? LogLevel.Info : LogLevel.None,
      ),
      app: child,
    );
  }
}
