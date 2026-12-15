import 'package:flutter/widgets.dart';

class ClarityService {
  static bool get enabled => false;

  static void setUserId(String userId) {
    // No-op on Web (or use Microsoft Clarity JS snippet)
  }

  static void setRemoteEnabled(bool on) {}

  static Widget wrapWithClarity({required Widget child, required String projectId}) {
    return child;
  }
}
