import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// Runs [fn] on a short-lived background isolate so heavy parsing or hashing
/// never stalls a frame.
///
/// On the web, and in tests, it runs inline instead: widget tests run in fake
/// time, where a background isolate's reply would never arrive.
Future<R> offUiThread<Q, R>(ComputeCallback<Q, R> fn, Q message, {String? debugLabel}) async {
  if (kIsWeb || _inFlutterTest) return fn(message);
  return compute(fn, message, debugLabel: debugLabel);
}

final bool _inFlutterTest = () {
  try {
    return Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}();
