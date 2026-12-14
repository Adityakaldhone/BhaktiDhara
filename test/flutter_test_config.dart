import 'dart:async';

import 'package:package_info_plus/package_info_plus.dart';

/// Runs before every test file.
///
/// Widget tests run on a fake clock, so an unmocked platform channel such as
/// `PackageInfo.fromPlatform()` never answers and the test hangs. The mock has
/// no install time, which keeps install-scoped prefs (language choice,
/// permission prompts) behaving as they do when the time is unknown.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  PackageInfo.setMockInitialValues(
    appName: 'BhaktiDhara',
    packageName: 'com.kaldhone.bhaktidhara',
    version: '0.0.0',
    buildNumber: '0',
    buildSignature: '',
  );
  await testMain();
}
