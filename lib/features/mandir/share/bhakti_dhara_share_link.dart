import '../../../services/app_update_service.dart';

/// Download link printed on a shared pooja card and placed on the last line
/// of the caption.
///
/// The only official public download URL checked into this project is the
/// Google Play listing ([AppUpdateService.playStoreWebUrl]), already used for
/// greeting shares. There is no App Store id and no cross-platform landing
/// page in config.
///
/// Before release, set a single iOS-and-Android link with
/// `--dart-define=BHAKTIDHARA_SHARE_URL=https://...` if one is published.
/// Do not invent a production URL. While this override is empty, the Play
/// listing is what devotees see.
abstract final class BhaktiDharaShareLink {
  static const String configuredUrl = String.fromEnvironment(
    'BHAKTIDHARA_SHARE_URL',
    defaultValue: '',
  );

  static const String playStoreUrl = AppUpdateService.playStoreWebUrl;

  /// Link written on the image and on the last line of the caption.
  static String get downloadUrl {
    final override = configuredUrl.trim();
    if (override.isNotEmpty) return override;
    return playStoreUrl;
  }

  /// True until a cross-platform URL is configured. The image still shows
  /// [playStoreUrl], which opens the Android listing only.
  static bool get needsReleaseReview => configuredUrl.trim().isEmpty;
}
